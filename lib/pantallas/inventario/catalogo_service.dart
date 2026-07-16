import '../../db/db_helper.dart';
import '../../db/modelos.dart';

class CatalogoService {
  /// Catálogo global activo, filtrable por texto y/o categoría.
  static Future<List<MaterialModel>> listarCatalogo({
    String filtroTexto = '',
    String? categoriaId,
  }) async {
    final db = await DBHelper.database;
    final condiciones = <String>['activo = 1'];
    final args = <dynamic>[];

    if (filtroTexto.trim().isNotEmpty) {
      condiciones.add('LOWER(nombre) LIKE ?');
      args.add('%${filtroTexto.trim().toLowerCase()}%');
    }
    if (categoriaId != null) {
      condiciones.add('categoria_id = ?');
      args.add(categoriaId);
    }

    final filas = await db.query(
      'materiales',
      where: condiciones.join(' AND '),
      whereArgs: args,
      orderBy: 'nombre',
    );
    return filas.map((f) => MaterialModel.fromMap(f)).toList();
  }

  /// Lista fija de categorías (cargada una sola vez al crear la base).
  static Future<List<Categoria>> listarCategorias() async {
    final db = await DBHelper.database;
    final filas = await db.query('categorias', orderBy: 'nombre');
    return filas.map((f) => Categoria.fromMap(f)).toList();
  }

  /// IDs de materiales ya afiliados a una obra — para marcar
  /// "✓ en esta obra" en vez del botón "Añadir" en el catálogo.
  static Future<Set<String>> idsMaterialesAfiliados(String obraId) async {
    final db = await DBHelper.database;
    final filas = await db.query(
      'materiales_obra',
      columns: ['material_id'],
      where: 'obra_id = ?',
      whereArgs: [obraId],
    );
    return filas.map((f) => f['material_id'] as String).toSet();
  }

  static Future<MaterialModel> crearMaterial({
    required String nombre,
    String? unidad,
    double? precio,
    String? categoriaId,
  }) async {
    final db = await DBHelper.database;
    final material = MaterialModel(
      nombre: nombre,
      unidad: unidad,
      precioUnitario: precio,
      categoriaId: categoriaId,
    );
    await db.insert('materiales', material.toMap());
    return material;
  }

  /// El precio es ÚNICO por material en todo el sistema — editarlo
  /// aquí se refleja en todas las obras que usan ese material.
  static Future<void> editarPrecioMaterial(String materialId, double nuevoPrecio) async {
    final db = await DBHelper.database;
    await db.update(
      'materiales',
      {'precio_unitario': nuevoPrecio},
      where: 'id = ?',
      whereArgs: [materialId],
    );
  }

  /// Soft-delete — nunca DELETE físico, para no dejar huérfanos los
  /// movimientos y partidas de presupuesto que ya referencian este material.
  static Future<void> inactivarMaterial(String materialId) async {
    final db = await DBHelper.database;
    await db.update(
      'materiales',
      {'activo': 0},
      where: 'id = ?',
      whereArgs: [materialId],
    );
  }

  static Future<void> afiliarMaterialAObra(
    String obraId,
    String materialId, {
    double stockMinimo = 0,
  }) async {
    final db = await DBHelper.database;
    await db.insert('materiales_obra', {
      'obra_id': obraId,
      'material_id': materialId,
      'stock_minimo': stockMinimo,
    });
  }
}
