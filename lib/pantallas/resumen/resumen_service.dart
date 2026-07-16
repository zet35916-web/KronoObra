// lib/pantallas/resumen/resumen_service.dart
import '../../db/db_helper.dart';
import '../../db/modelos.dart';

/// Todas las funciones que la pantalla Resumen (Dashboard) necesita.
/// Resumen es de solo lectura: nunca inserta ni modifica datos, solo
/// combina lo que ya existe en Inventario, Libro de obra y Estimado.
class ResumenService {
  /// Materiales afiliados a la obra cuyo stock calculado quedó por
  /// debajo (o igual) de su stock mínimo propio de esa obra.
  static Future<List<MaterialConStock>> listarMaterialesBajoStock(String obraId) async {
    final db = await DBHelper.database;
    final filas = await db.rawQuery('''
      SELECT m.*, mo.stock_minimo AS stock_minimo,
  (SELECT COALESCE(SUM(CASE WHEN tipo='entrada' THEN cantidad ELSE -cantidad END), 0)
   FROM movimientos WHERE material_id = m.id AND obra_id = mo.obra_id) AS stock_actual
FROM materiales_obra mo
JOIN materiales m ON m.id = mo.material_id
WHERE mo.obra_id = ? AND m.activo = 1
GROUP BY m.id
HAVING stock_actual <= stock_minimo
ORDER BY stock_actual ASC
    ''', [obraId]);

    return filas.map((f) {
      final base = MaterialModel.fromMap(f);
      return MaterialConStock(
        base: base,
        stockMinimo: (f['stock_minimo'] as num).toDouble(),
        stockActual: (f['stock_actual'] as num).toDouble(),
      );
    }).toList();
  }

  /// Total presupuestado de la obra (fijo, snapshot de precios al crear
  /// cada partida): SUM(cantidad_estimada * precio_unitario_estimado)
  static Future<double> totalEstimado(String obraId) async {
    final db = await DBHelper.database;
    final r = await db.rawQuery('''
      SELECT COALESCE(SUM(cantidad_estimada * precio_unitario_estimado), 0) AS total
      FROM presupuesto_partidas WHERE obra_id = ?
    ''', [obraId]);
    return (r.first['total'] as num).toDouble();
  }

  /// Total realmente consumido: solo salidas de material, valoradas al
  /// precio que quedó fijado en el estimado (no al precio actual del
  /// catálogo, que puede haber cambiado desde entonces).
  static Future<double> totalUsado(String obraId) async {
    final db = await DBHelper.database;
    final r = await db.rawQuery('''
      SELECT COALESCE(SUM(pp.precio_unitario_estimado * mo.cantidad), 0) AS total
      FROM presupuesto_partidas pp
      JOIN movimientos mo ON mo.material_id = pp.material_id AND mo.obra_id = pp.obra_id
      WHERE pp.obra_id = ? AND mo.tipo = 'salida'
    ''', [obraId]);
    return (r.first['total'] as num).toDouble();
  }

  /// Últimos N asientos del libro de obra de la obra activa,
  /// más reciente primero (por fecha, hora y orden de creación).
  static Future<List<Asiento>> listarUltimosAsientos(String obraId, {int limite = 5}) async {
    final db = await DBHelper.database;
    final filas = await db.query(
      'libro_obra_entradas',
      where: 'obra_id = ?',
      whereArgs: [obraId],
      orderBy: 'fecha DESC, hora DESC, creado_en DESC',
      limit: limite,
    );
    return filas.map((f) => Asiento.fromMap(f)).toList();
  }
}