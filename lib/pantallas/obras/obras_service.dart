import 'package:shared_preferences/shared_preferences.dart';
import '../../db/db_helper.dart';
import '../../db/modelos.dart';

/// Todas las funciones que la pantalla Obras necesita.
/// Nadie fuera de esta carpeta debería llamar a DBHelper.database
/// directamente para temas de obras — se pasa siempre por aquí.
class ObrasService {
  /// Todas las obras registradas, más recientes primero.
  static Future<List<Obra>> listarObras() async {
    final db = await DBHelper.database;
    final filas = await db.query('obras', orderBy: 'creado_en DESC');
    return filas.map((f) => Obra.fromMap(f)).toList();
  }

  static Future<Obra> crearObra({
    required String nombre,
    String? ubicacion,
  }) async {
    final db = await DBHelper.database;
    final obra = Obra(nombre: nombre, ubicacion: ubicacion);
    await db.insert('obras', obra.toMap());
    return obra;
  }

  /// Da de alta varios trabajadores y los afilia a la obra en un solo paso
  /// (usado en el formulario opcional de "precargar cuadrilla" al crear obra).
  static Future<void> precargarCuadrilla(
    String obraId,
    List<({String nombre, String? rol})> trabajadores,
  ) async {
    final db = await DBHelper.database;
    final batch = db.batch();
    for (final t in trabajadores) {
      if (t.nombre.trim().isEmpty) continue;
      final personal = Personal(nombre: t.nombre.trim(), rol: t.rol);
      batch.insert('personal', personal.toMap());
      batch.insert('personal_obra', {
        'obra_id': obraId,
        'personal_id': personal.id,
      });
    }
    await batch.commit(noResult: true);
  }

  /// Guarda solo la RUTA del archivo (ya comprimido y guardado en el
  /// almacenamiento local por image_picker/path_provider antes de
  /// llamar esto) — nunca la imagen en sí en la base de datos.
  static Future<void> actualizarFotoObra(String obraId, String rutaArchivo) async {
    final db = await DBHelper.database;
    await db.update(
      'obras',
      {'foto_path': rutaArchivo},
      where: 'id = ?',
      whereArgs: [obraId],
    );
  }

  // ============================================================
  // Obra activa — NO vive en SQLite (no es un "dato de obra",
  // es una preferencia de la app), se guarda con shared_preferences
  // para recordarla entre aperturas.
  // ============================================================
  static const _claveObraActiva = 'obra_activa_id';

  static Future<void> establecerObraActiva(String obraId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveObraActiva, obraId);
  }

  static Future<String?> obtenerObraActivaId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_claveObraActiva);
  }

  /// Conveniencia: trae directamente el objeto Obra activo, o null
  /// si todavía no se ha elegido ninguna (primera vez que se abre la app).
  static Future<Obra?> obtenerObraActiva() async {
    final id = await obtenerObraActivaId();
    if (id == null) return null;
    final db = await DBHelper.database;
    final filas = await db.query('obras', where: 'id = ?', whereArgs: [id]);
    if (filas.isEmpty) return null;
    return Obra.fromMap(filas.first);
  }
}