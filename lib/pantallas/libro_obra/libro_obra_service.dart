import '../../db/db_helper.dart';
import '../../db/modelos.dart';
import 'generador_texto.dart';

class LibroObraService {
  // ============================================================
  // 4.1 — Timeline
  // ============================================================

  /// Solo asientos CERRADOS — un borrador a medio llenar no debe
  /// aparecer en el timeline hasta que se guarde de verdad.
  static Future<List<Asiento>> listarAsientosDeObra(String obraId) async {
    final db = await DBHelper.database;
    final filas = await db.query(
      'libro_obra_entradas',
      where: 'obra_id = ? AND cerrado_en IS NOT NULL',
      whereArgs: [obraId],
      orderBy: 'numero_asiento DESC',
    );
    return filas.map((f) => Asiento.fromMap(f)).toList();
  }

  static Future<int> siguienteNumeroAsiento(String obraId) async {
    final db = await DBHelper.database;
    final resultado = await db.rawQuery(
      'SELECT COALESCE(MAX(numero_asiento), 0) + 1 AS siguiente '
      'FROM libro_obra_entradas WHERE obra_id = ?',
      [obraId],
    );
    return resultado.first['siguiente'] as int;
  }

  // ============================================================
  // Transversal — sugerencias por historial (zona, clima)
  // ============================================================

  /// Solo acepta 'zona' o 'clima' — es una whitelist chica, no un
  /// campo libre, para no exponer el nombre de columna a nada externo.
  static Future<List<String>> sugerenciasPorHistorial(
    String campo,
    String obraId, {
    int limite = 5,
  }) async {
    if (campo != 'zona' && campo != 'clima') {
      throw ArgumentError('Campo no soportado para sugerencias: $campo');
    }
    final db = await DBHelper.database;
    final filas = await db.rawQuery('''
      SELECT $campo AS valor, COUNT(*) as veces
      FROM libro_obra_entradas
      WHERE obra_id = ? AND $campo IS NOT NULL AND $campo != '' AND cerrado_en IS NOT NULL
      GROUP BY LOWER(TRIM($campo))
      ORDER BY veces DESC
      LIMIT ?
    ''', [obraId, limite]);
    return filas.map((f) => f['valor'] as String).toList();
  }

  // ============================================================
  // 4.2 — Personal para el formulario
  // ============================================================

  static Future<List<Personal>> listarPersonalDeObra(String obraId) async {
    final db = await DBHelper.database;
    final filas = await db.rawQuery('''
      SELECT p.* FROM personal_obra po
      JOIN personal p ON p.id = po.personal_id
      WHERE po.obra_id = ? AND p.activo = 1
      ORDER BY p.nombre
    ''', [obraId]);
    return filas.map((f) => Personal.fromMap(f)).toList();
  }

  static Future<Personal> agregarPersonalRapido(
    String obraId,
    String nombre, {
    String? rol,
  }) async {
    final db = await DBHelper.database;
    final personal = Personal(nombre: nombre, rol: rol);
    await db.insert('personal', personal.toMap());
    await db.insert('personal_obra', {'obra_id': obraId, 'personal_id': personal.id});
    return personal;
  }

  // ============================================================
  // 4.2 — Borrador editable (ventana de corrección)
  // ============================================================

  /// Se inserta apenas se abre el formulario, con cerrado_en = NULL.
  /// Antes de crear uno nuevo, cierra cualquier borrador que haya
  /// quedado abierto de la misma obra (disparador 2, ver documentación).
  static Future<Asiento> crearBorradorAsiento({
    required String obraId,
    required String tipo,
    required String fecha,
    String? hora,
    String? corrigeA,
  }) async {
    await cerrarBorradorAbiertoDeObra(obraId);

    final db = await DBHelper.database;
    final numero = await siguienteNumeroAsiento(obraId);
    final asiento = Asiento(
      numeroAsiento: numero,
      obraId: obraId,
      tipo: tipo,
      fecha: fecha,
      hora: hora,
      corrigeA: corrigeA,
    );
    await db.insert('libro_obra_entradas', asiento.toMap());
    return asiento;
  }

  /// UPDATE de un solo campo del borrador — se llama en cada cambio
  /// del formulario mientras el asiento sigue abierto. El `WHERE
  /// cerrado_en IS NULL` es una segunda barrera de seguridad: aunque
  /// alguien llame esto por error sobre un asiento ya cerrado, no pasa nada.
  static Future<void> actualizarBorradorAsiento(
    String asientoId,
    Map<String, dynamic> campos,
  ) async {
    final db = await DBHelper.database;
    await db.update(
      'libro_obra_entradas',
      campos,
      where: 'id = ? AND cerrado_en IS NULL',
      whereArgs: [asientoId],
    );
  }

  /// Reemplaza por completo los materiales asociados al borrador —
  /// se llama cada vez que el usuario agrega/quita/edita una fila en
  /// la lista de materiales del formulario (mientras sigue abierto,
  /// por eso es seguro borrar y volver a insertar).
  static Future<void> actualizarMaterialesDelBorrador(
    String asientoId,
    String obraId,
    String fecha,
    List<({String materialId, String tipo, double cantidad, String motivo})> materiales,
  ) async {
    final db = await DBHelper.database;
    await db.transaction((txn) async {
      final vinculosPrevios = await txn.query(
        'libro_obra_materiales',
        where: 'entrada_id = ?',
        whereArgs: [asientoId],
      );
      for (final v in vinculosPrevios) {
        await txn.delete('movimientos', where: 'id = ?', whereArgs: [v['movimiento_id']]);
      }
      await txn.delete('libro_obra_materiales', where: 'entrada_id = ?', whereArgs: [asientoId]);

      for (final m in materiales) {
        final mov = Movimiento(
          materialId: m.materialId,
          obraId: obraId,
          tipo: m.tipo,
          cantidad: m.cantidad,
          motivo: m.motivo,
          fecha: fecha,
        );
        await txn.insert('movimientos', mov.toMap());
        await txn.insert('libro_obra_materiales', {
          'entrada_id': asientoId,
          'movimiento_id': mov.id,
        });
      }
    });
  }

  static Future<void> actualizarPersonalDelBorrador(
    String asientoId,
    List<String> personalIds,
  ) async {
    final db = await DBHelper.database;
    await db.transaction((txn) async {
      await txn.delete('libro_obra_personal', where: 'entrada_id = ?', whereArgs: [asientoId]);
      for (final pid in personalIds) {
        await txn.insert('libro_obra_personal', {'entrada_id': asientoId, 'personal_id': pid});
      }
    });
  }

  // ============================================================
  // 4.3 — Detalle / Cierre / Corrección
  // ============================================================

  static Future<Asiento?> obtenerAsiento(String asientoId) async {
    final db = await DBHelper.database;
    final filas = await db.query('libro_obra_entradas', where: 'id = ?', whereArgs: [asientoId]);
    if (filas.isEmpty) return null;
    return Asiento.fromMap(filas.first);
  }

  static Future<List<MovimientoConMaterial>> listarMaterialesDeAsiento(String asientoId) async {
    final db = await DBHelper.database;
    final filas = await db.rawQuery('''
      SELECT mv.id, mv.material_id, mv.obra_id, mv.tipo, mv.cantidad, mv.motivo, mv.fecha,
             m.id AS m_id, m.nombre AS m_nombre, m.unidad AS m_unidad,
             m.precio_unitario AS m_precio, m.categoria_id AS m_categoria_id, m.activo AS m_activo
      FROM libro_obra_materiales lom
      JOIN movimientos mv ON mv.id = lom.movimiento_id
      JOIN materiales m ON m.id = mv.material_id
      WHERE lom.entrada_id = ?
    ''', [asientoId]);

    return filas.map((f) {
      final mov = Movimiento.fromMap(f);
      final mat = MaterialModel(
        id: f['m_id'] as String,
        nombre: f['m_nombre'] as String,
        unidad: f['m_unidad'] as String?,
        precioUnitario: (f['m_precio'] as num?)?.toDouble(),
        categoriaId: f['m_categoria_id'] as String?,
        activo: f['m_activo'] == 1,
      );
      return MovimientoConMaterial(mov, mat);
    }).toList();
  }

  static Future<List<Personal>> listarPersonalDeAsiento(String asientoId) async {
    final db = await DBHelper.database;
    final filas = await db.rawQuery('''
      SELECT p.* FROM libro_obra_personal lop
      JOIN personal p ON p.id = lop.personal_id
      WHERE lop.entrada_id = ?
    ''', [asientoId]);
    return filas.map((f) => Personal.fromMap(f)).toList();
  }

  /// Calcula el texto_generado final y fija cerrado_en = ahora.
  /// A partir de este punto el asiento es inmutable — no-op si ya
  /// estaba cerrado o no existe (idempotente, seguro de llamar más de una vez).
  static Future<void> cerrarAsiento(String asientoId) async {
    final asiento = await obtenerAsiento(asientoId);
    if (asiento == null || !asiento.estaAbierto) return;

    final movimientos = await listarMaterialesDeAsiento(asientoId);
    final personal = await listarPersonalDeAsiento(asientoId);
    final texto = GeneradorTexto.generar(
      asiento: asiento,
      movimientos: movimientos,
      nombresPersonal: personal.map((p) => p.nombre).toList(),
    );

    final db = await DBHelper.database;
    await db.update(
      'libro_obra_entradas',
      {'texto_generado': texto, 'cerrado_en': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [asientoId],
    );
  }

  /// Disparadores 2 y 3 (abrir otro asiento / cambiar de obra): cierra
  /// cualquier borrador huérfano de la obra antes de continuar.
  static Future<void> cerrarBorradorAbiertoDeObra(String obraId) async {
    final db = await DBHelper.database;
    final filas = await db.query(
      'libro_obra_entradas',
      where: 'obra_id = ? AND cerrado_en IS NULL',
      whereArgs: [obraId],
    );
    for (final f in filas) {
      await cerrarAsiento(f['id'] as String);
    }
  }

  /// Solo para cuando el usuario CANCELA el formulario antes de guardar
  /// — borra el borrador entero (nunca un asiento ya cerrado, por
  /// seguridad se revisa `estaAbierto` primero). Evita que quede un
  /// asiento vacío/incompleto dando vueltas.
  static Future<void> eliminarBorrador(String asientoId) async {
    final asiento = await obtenerAsiento(asientoId);
    if (asiento == null || !asiento.estaAbierto) return;

    final db = await DBHelper.database;
    await db.transaction((txn) async {
      final vinculos = await txn.query(
        'libro_obra_materiales',
        where: 'entrada_id = ?',
        whereArgs: [asientoId],
      );
      for (final v in vinculos) {
        await txn.delete('movimientos', where: 'id = ?', whereArgs: [v['movimiento_id']]);
      }
      await txn.delete('libro_obra_materiales', where: 'entrada_id = ?', whereArgs: [asientoId]);
      await txn.delete('libro_obra_personal', where: 'entrada_id = ?', whereArgs: [asientoId]);
      await txn.delete('libro_obra_entradas', where: 'id = ?', whereArgs: [asientoId]);
    });
  }

  /// Crea un asiento nuevo (un borrador más) con `corrige_a` apuntando
  /// al original — el original JAMÁS se toca. El usuario lo llena
  /// igual que cualquier asiento nuevo desde la pantalla de formulario.
  static Future<Asiento> corregirAsiento(String asientoOriginalId) async {
    final original = await obtenerAsiento(asientoOriginalId);
    if (original == null) {
      throw StateError('El asiento a corregir no existe');
    }
    return crearBorradorAsiento(
      obraId: original.obraId,
      tipo: original.tipo,
      fecha: DateTime.now().toIso8601String().substring(0, 10),
      corrigeA: asientoOriginalId,
    );
  }
}
