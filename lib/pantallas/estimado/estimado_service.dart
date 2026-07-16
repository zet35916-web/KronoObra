// lib/pantallas/estimado/estimado_service.dart
import '../../db/db_helper.dart';
import '../../db/modelos.dart';

/// Combina una partida con los datos de su material, para no repetir
/// consultas en la UI (nombre, unidad para mostrar en la lista).
class PartidaConMaterial {
  final PresupuestoPartida partida;
  final MaterialModel material;
  PartidaConMaterial(this.partida, this.material);

  double get subtotal => partida.cantidadEstimada * partida.precioUnitarioEstimado;
}

/// Todas las funciones que la pantalla Estimado necesita.
/// El estimado es INMUTABLE por diseño: solo existen crear() y listar(),
/// nunca editar() ni eliminar() — si algo estaba mal, se crea una
/// partida nueva.
class EstimadoService {
  /// Partidas del estimado de la obra, con su material ya resuelto,
  /// más antigua primero (orden de creación del presupuesto).
  static Future<List<PartidaConMaterial>> listarPartidas(String obraId) async {
    final db = await DBHelper.database;
    final filas = await db.rawQuery('''
      SELECT pp.*, m.nombre AS mat_nombre, m.unidad AS mat_unidad,
             m.precio_unitario AS mat_precio_unitario,
             m.categoria_id AS mat_categoria_id, m.activo AS mat_activo,
             m.id AS mat_id
      FROM presupuesto_partidas pp
      JOIN materiales m ON m.id = pp.material_id
      WHERE pp.obra_id = ?
      ORDER BY pp.creado_en ASC
    ''', [obraId]);

    return filas.map((f) {
      final partida = PresupuestoPartida.fromMap(f);
      final material = MaterialModel.fromMap({
        'id': f['mat_id'],
        'nombre': f['mat_nombre'],
        'unidad': f['mat_unidad'],
        'precio_unitario': f['mat_precio_unitario'],
        'categoria_id': f['mat_categoria_id'],
        'activo': f['mat_activo'],
      });
      return PartidaConMaterial(partida, material);
    }).toList();
  }

  /// Inserta una partida nueva; copia precio_unitario del catálogo a
  /// precio_unitario_estimado — es una FOTO del precio en ese momento,
  /// no un enlace vivo. Después de creada, nunca se edita ni se borra.
  static Future<PresupuestoPartida> crearPartida({
    required String obraId,
    required String materialId,
    required double cantidadEstimada,
  }) async {
    final db = await DBHelper.database;
    final filasMaterial = await db.query('materiales', where: 'id = ?', whereArgs: [materialId]);
    final material = MaterialModel.fromMap(filasMaterial.first);

    final partida = PresupuestoPartida(
      obraId: obraId,
      materialId: materialId,
      cantidadEstimada: cantidadEstimada,
      precioUnitarioEstimado: material.precioUnitario ?? 0,
      creadoEn: DateTime.now().toIso8601String(),
    );
    await db.insert('presupuesto_partidas', partida.toMap());
    return partida;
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

  /// Catálogo global activo, filtrable por nombre — para el buscador
  /// de "agregar partida" (el mismo patrón que usa Inventario, pero
  /// leído directo aquí para no depender de la carpeta de Inventario).
  static Future<List<MaterialModel>> buscarMaterialesActivos(String filtroTexto) async {
    final db = await DBHelper.database;
    final filas = await db.query(
      'materiales',
      where: 'activo = 1 AND nombre LIKE ?',
      whereArgs: ['%$filtroTexto%'],
      orderBy: 'nombre',
    );
    return filas.map((f) => MaterialModel.fromMap(f)).toList();
  }
}