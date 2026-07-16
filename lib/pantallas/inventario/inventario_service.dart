import '../../db/db_helper.dart';
import '../../db/modelos.dart';

class InventarioService {
  /// Materiales afiliados a la obra, con su stock calculado en vivo
  /// (nunca almacenado) y su stock_minimo propio de esa obra.
  static Future<List<MaterialConStock>> listarMaterialesDeObra(String obraId) async {
    final db = await DBHelper.database;
    final filas = await db.rawQuery('''
      SELECT m.*, mo.stock_minimo AS stock_minimo_obra,
        COALESCE((
          SELECT SUM(CASE WHEN mv.tipo = 'entrada' THEN mv.cantidad ELSE -mv.cantidad END)
          FROM movimientos mv
          WHERE mv.material_id = m.id AND mv.obra_id = ?
        ), 0) AS stock_actual
      FROM materiales_obra mo
      JOIN materiales m ON m.id = mo.material_id
      WHERE mo.obra_id = ? AND m.activo = 1
      ORDER BY m.nombre
    ''', [obraId, obraId]);

    return filas.map((f) {
      return MaterialConStock(
        base: MaterialModel.fromMap(f),
        stockMinimo: (f['stock_minimo_obra'] as num).toDouble(),
        stockActual: (f['stock_actual'] as num).toDouble(),
      );
    }).toList();
  }

  /// Inserta una entrada o salida. El stock nunca se guarda como número
  /// aparte — siempre se recalcula sumando este historial.
  static Future<void> registrarMovimiento({
    required String materialId,
    required String obraId,
    required String tipo, // 'entrada' | 'salida'
    required double cantidad,
    String motivo = 'consumo_obra',
    required String fecha,
  }) async {
    final db = await DBHelper.database;
    final mov = Movimiento(
      materialId: materialId,
      obraId: obraId,
      tipo: tipo,
      cantidad: cantidad,
      motivo: motivo,
      fecha: fecha,
    );
    await db.insert('movimientos', mov.toMap());
  }

  /// Cambia el umbral de alerta de stock bajo — es propio de cada obra,
  /// no del catálogo global (dos obras pueden querer avisos distintos
  /// para el mismo material).
  static Future<void> actualizarStockMinimo(
    String obraId,
    String materialId,
    double nuevoValor,
  ) async {
    final db = await DBHelper.database;
    await db.update(
      'materiales_obra',
      {'stock_minimo': nuevoValor},
      where: 'obra_id = ? AND material_id = ?',
      whereArgs: [obraId, materialId],
    );
  }

  /// Historial de movimientos de un material en una obra — para el
  /// detalle "ver historial" (mencionado en Funciones_Por_Pantalla.md).
  static Future<List<Movimiento>> listarHistorialMovimientos(
    String obraId,
    String materialId,
  ) async {
    final db = await DBHelper.database;
    final filas = await db.query(
      'movimientos',
      where: 'obra_id = ? AND material_id = ?',
      whereArgs: [obraId, materialId],
      orderBy: 'fecha DESC, creado_en DESC',
    );
    return filas.map((f) => Movimiento.fromMap(f)).toList();
  }
}
