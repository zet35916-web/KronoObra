import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'modelos.dart';

class DBHelper {
  static Database? _db;

  /// Punto único de acceso a la base — todas las pantallas la importan
  /// desde aquí, nunca abren su propia conexión.
  static Future<Database> get database async {
    if (_db != null) return _db!;
    final path = join(await getDatabasesPath(), 'cuaderno_obra.db');
    _db = await openDatabase(path, version: 1, onCreate: _crearTablas);
    return _db!;
  }

  static Future<void> _crearTablas(Database db, int version) async {
    // ---------- OBRAS ----------
    await db.execute('''
      CREATE TABLE obras (
        id TEXT PRIMARY KEY,
        nombre TEXT NOT NULL,
        ubicacion TEXT,
        fecha_inicio TEXT,
        estado TEXT DEFAULT 'activa',
        foto_path TEXT,
        creado_en TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // ---------- PERSONAL ----------
    await db.execute('''
      CREATE TABLE personal (
        id TEXT PRIMARY KEY,
        nombre TEXT NOT NULL,
        rol TEXT,
        activo INTEGER DEFAULT 1
      )
    ''');
    await db.execute('''
      CREATE TABLE personal_obra (
        obra_id TEXT NOT NULL,
        personal_id TEXT NOT NULL,
        PRIMARY KEY (obra_id, personal_id),
        FOREIGN KEY (obra_id) REFERENCES obras(id),
        FOREIGN KEY (personal_id) REFERENCES personal(id)
      )
    ''');

    // ---------- CATEGORÍAS (lista cerrada) ----------
    await db.execute('''
      CREATE TABLE categorias (
        id TEXT PRIMARY KEY,
        nombre TEXT NOT NULL UNIQUE,
        icono TEXT
      )
    ''');

    // ---------- MATERIALES (catálogo global) ----------
    await db.execute('''
      CREATE TABLE materiales (
        id TEXT PRIMARY KEY,
        nombre TEXT NOT NULL,
        unidad TEXT,
        precio_unitario REAL,
        categoria_id TEXT,
        activo INTEGER DEFAULT 1,
        FOREIGN KEY (categoria_id) REFERENCES categorias(id)
      )
    ''');
    await db.execute('''
      CREATE TABLE materiales_obra (
        obra_id TEXT NOT NULL,
        material_id TEXT NOT NULL,
        stock_minimo REAL DEFAULT 0,
        PRIMARY KEY (obra_id, material_id),
        FOREIGN KEY (obra_id) REFERENCES obras(id),
        FOREIGN KEY (material_id) REFERENCES materiales(id)
      )
    ''');

    // ---------- MOVIMIENTOS (histórico append-only) ----------
    await db.execute('''
      CREATE TABLE movimientos (
        id TEXT PRIMARY KEY,
        material_id TEXT NOT NULL,
        obra_id TEXT NOT NULL,
        tipo TEXT NOT NULL,
        cantidad REAL NOT NULL,
        motivo TEXT NOT NULL DEFAULT 'consumo_obra',
        fecha TEXT NOT NULL,
        creado_en TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (material_id) REFERENCES materiales(id),
        FOREIGN KEY (obra_id) REFERENCES obras(id)
      )
    ''');

    // ---------- LIBRO DE OBRA (histórico append-only, con ventana de corrección) ----------
    await db.execute('''
      CREATE TABLE libro_obra_entradas (
        id TEXT PRIMARY KEY,
        numero_asiento INTEGER NOT NULL,
        obra_id TEXT NOT NULL,
        tipo TEXT NOT NULL,
        fecha TEXT NOT NULL,
        hora TEXT,
        zona TEXT,
        clima TEXT,
        cantidad_ejecutada REAL,
        unidad_ejecutada TEXT,
        descripcion TEXT,
        texto_generado TEXT,
        corrige_a TEXT,
        cerrado_en TEXT,
        creado_en TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (obra_id) REFERENCES obras(id),
        FOREIGN KEY (corrige_a) REFERENCES libro_obra_entradas(id)
      )
    ''');
    await db.execute('''
      CREATE TABLE libro_obra_materiales (
        entrada_id TEXT NOT NULL,
        movimiento_id TEXT NOT NULL,
        PRIMARY KEY (entrada_id, movimiento_id),
        FOREIGN KEY (entrada_id) REFERENCES libro_obra_entradas(id),
        FOREIGN KEY (movimiento_id) REFERENCES movimientos(id)
      )
    ''');
    await db.execute('''
      CREATE TABLE libro_obra_personal (
        entrada_id TEXT NOT NULL,
        personal_id TEXT NOT NULL,
        PRIMARY KEY (entrada_id, personal_id),
        FOREIGN KEY (entrada_id) REFERENCES libro_obra_entradas(id),
        FOREIGN KEY (personal_id) REFERENCES personal(id)
      )
    ''');

    // ---------- PRESUPUESTO (estimado, inmutable) ----------
    await db.execute('''
      CREATE TABLE presupuesto_partidas (
        id TEXT PRIMARY KEY,
        obra_id TEXT NOT NULL,
        material_id TEXT NOT NULL,
        cantidad_estimada REAL NOT NULL,
        precio_unitario_estimado REAL NOT NULL,
        creado_en TEXT NOT NULL,
        FOREIGN KEY (obra_id) REFERENCES obras(id),
        FOREIGN KEY (material_id) REFERENCES materiales(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE respaldo_meta (
        id INTEGER PRIMARY KEY,
        ultimo_guardado_en TEXT,
        pendiente INTEGER DEFAULT 0
      )
    ''');

    await _seedCategorias(db);
    await _seedMaterialesBase(db);
  }

  /// Categorías fijas — se cargan una sola vez al crear la base.
  /// IDs explícitos (no autogenerados) para poder referenciarlos
  /// directamente desde _seedMaterialesBase sin depender de hashCode.
  /// Si el equipo decide agregar/quitar una categoría, se edita SOLO
  /// esta función (avisar al otro antes de tocarla, ver flujo de Git).
  static Future<void> _seedCategorias(Database db) async {
    const categoriasFijas = [
      {
        'id': 'cat_cemento_agregados',
        'nombre': 'Cemento y agregados',
        'icono': 'foundation',
      },
      {
        'id': 'cat_acero_fierro',
        'nombre': 'Acero y fierro',
        'icono': 'construction',
      },
      {
        'id': 'cat_electrico',
        'nombre': 'Eléctrico',
        'icono': 'electrical_services',
      },
      {'id': 'cat_sanitario', 'nombre': 'Sanitario', 'icono': 'plumbing'},
      {'id': 'cat_acabados', 'nombre': 'Acabados', 'icono': 'format_paint'},
      {'id': 'cat_madera', 'nombre': 'Madera', 'icono': 'forest'},
      {
        'id': 'cat_herramientas',
        'nombre': 'Herramientas y ferretería',
        'icono': 'handyman',
      },
    ];
    for (final c in categoriasFijas) {
      await db.insert('categorias', c);
    }
  }

  /// Catálogo inicial de materiales y herramientas — los más comunes en
  /// obra pequeña/autoconstrucción, para que el usuario no empiece con
  /// el catálogo global vacío. Precios de referencia (S/), editables
  /// por el usuario en cualquier momento desde "editar precio".
  /// No tienen stock propio hasta que se afilien a una obra
  /// (afiliarMaterialAObra), tal como define el modelo.
  static Future<void> _seedMaterialesBase(Database db) async {
    const materialesBase = [
      // --- Cemento y agregados ---
      {
        'nombre': 'Cemento',
        'unidad': 'bolsa',
        'precio': 28.0,
        'cat': 'cat_cemento_agregados',
      },
      {
        'nombre': 'Arena gruesa',
        'unidad': 'm3',
        'precio': 65.0,
        'cat': 'cat_cemento_agregados',
      },
      {
        'nombre': 'Arena fina',
        'unidad': 'm3',
        'precio': 60.0,
        'cat': 'cat_cemento_agregados',
      },
      {
        'nombre': 'Piedra chancada',
        'unidad': 'm3',
        'precio': 70.0,
        'cat': 'cat_cemento_agregados',
      },
      {
        'nombre': 'Ladrillo King Kong',
        'unidad': 'unidad',
        'precio': 0.9,
        'cat': 'cat_cemento_agregados',
      },
      {
        'nombre': 'Cal hidratada',
        'unidad': 'bolsa',
        'precio': 18.0,
        'cat': 'cat_cemento_agregados',
      },

      // --- Acero y fierro ---
      {
        'nombre': 'Fierro corrugado 1/2"',
        'unidad': 'unidad',
        'precio': 35.0,
        'cat': 'cat_acero_fierro',
      },
      {
        'nombre': 'Fierro corrugado 3/8"',
        'unidad': 'unidad',
        'precio': 22.0,
        'cat': 'cat_acero_fierro',
      },
      {
        'nombre': 'Alambre negro N°16',
        'unidad': 'kg',
        'precio': 6.5,
        'cat': 'cat_acero_fierro',
      },

      // --- Eléctrico ---
      {
        'nombre': 'Cable eléctrico 12 AWG',
        'unidad': 'metro',
        'precio': 2.5,
        'cat': 'cat_electrico',
      },
      {
        'nombre': 'Cable eléctrico 14 AWG',
        'unidad': 'metro',
        'precio': 2.1,
        'cat': 'cat_electrico',
      },
      {
        'nombre': 'Interruptor simple',
        'unidad': 'unidad',
        'precio': 9.0,
        'cat': 'cat_electrico',
      },
      {
        'nombre': 'Tomacorriente doble',
        'unidad': 'unidad',
        'precio': 11.0,
        'cat': 'cat_electrico',
      },

      // --- Sanitario ---
      {
        'nombre': 'Tubería PVC 4"',
        'unidad': 'unidad',
        'precio': 22.0,
        'cat': 'cat_sanitario',
      },
      {
        'nombre': 'Tubería PVC 1/2"',
        'unidad': 'unidad',
        'precio': 6.0,
        'cat': 'cat_sanitario',
      },

      // --- Acabados ---
      {
        'nombre': 'Pintura látex blanco',
        'unidad': 'galón',
        'precio': 55.0,
        'cat': 'cat_acabados',
      },
      {
        'nombre': 'Yeso',
        'unidad': 'bolsa',
        'precio': 15.0,
        'cat': 'cat_acabados',
      },

      // --- Madera ---
      {
        'nombre': 'Madera tornillo 2x3',
        'unidad': 'unidad',
        'precio': 18.0,
        'cat': 'cat_madera',
      },
      {
        'nombre': 'Triplay 4x8 18mm',
        'unidad': 'unidad',
        'precio': 95.0,
        'cat': 'cat_madera',
      },

      // --- Herramientas (las de mayor uso en obra pequeña) ---
      {
        'nombre': 'Taladro percutor',
        'unidad': 'unidad',
        'precio': 320.0,
        'cat': 'cat_herramientas',
      },
      {
        'nombre': 'Comba',
        'unidad': 'unidad',
        'precio': 45.0,
        'cat': 'cat_herramientas',
      },
      {
        'nombre': 'Carretilla',
        'unidad': 'unidad',
        'precio': 180.0,
        'cat': 'cat_herramientas',
      },
      {
        'nombre': 'Pala',
        'unidad': 'unidad',
        'precio': 35.0,
        'cat': 'cat_herramientas',
      },
      {
        'nombre': 'Pico',
        'unidad': 'unidad',
        'precio': 38.0,
        'cat': 'cat_herramientas',
      },
      {
        'nombre': 'Flexómetro 5m',
        'unidad': 'unidad',
        'precio': 15.0,
        'cat': 'cat_herramientas',
      },
      {
        'nombre': 'Nivel de mano',
        'unidad': 'unidad',
        'precio': 25.0,
        'cat': 'cat_herramientas',
      },
      {
        'nombre': 'Clavos 3"',
        'unidad': 'kg',
        'precio': 7.0,
        'cat': 'cat_herramientas',
      },
    ];

    for (final m in materialesBase) {
      await db.insert('materiales', {
        'id':
            'mat_${(m['nombre'] as String).toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}',
        'nombre': m['nombre'],
        'unidad': m['unidad'],
        'precio_unitario': m['precio'],
        'categoria_id': m['cat'],
        'activo': 1,
      });
    }
  }
}
