// lib/pantallas/configuracion/respaldo_service.dart
import 'package:sqflite/sqflite.dart';
import '../../db/db_helper.dart';
import '../../servicios/api_service.dart';

/// Modelo simplificado: un JSON completo por guardado, solo "actual" +
/// "una versión anterior" — sin sincronización fina por registro
/// (Documentacion_Consolidada_Sistema.md, sección 2).
class RespaldoService {
  static const _tablasRespaldadas = [
    'obras',
    'personal',
    'personal_obra',
    'categorias',
    'materiales',
    'materiales_obra',
    'movimientos',
    'libro_obra_entradas',
    'libro_obra_materiales',
    'libro_obra_personal',
    'presupuesto_partidas',
  ];

  /// Serializa las tablas relevantes a JSON y las envía al backend.
  static Future<DateTime> guardarRespaldo() async {
    final db = await DBHelper.database;
    final contenido = <String, dynamic>{};
    for (final tabla in _tablasRespaldadas) {
      contenido[tabla] = await db.query(tabla);
    }
    final guardadoEn = await ApiService.guardarRespaldo(contenido);
    await _actualizarMeta(guardadoEn);
    return guardadoEn;
  }

  /// Trae el respaldo actual del servidor y reconstruye la base local
  /// con ese resultado (reemplaza el contenido de cada tabla).
  static Future<void> restaurarUltimoRespaldo() async {
    final contenido = await ApiService.obtenerRespaldoActual();
    await _reconstruirBaseLocal(contenido);
  }

  /// Según el contrato no hay endpoint propio de "deshacer": se lee
  /// /sync/anterior y se reenvía con guardarRespaldo() (ya resuelto en
  /// ApiService.deshacerUltimoGuardado()). Luego se refleja ese mismo
  /// estado en la base local, para que "deshacer" también se note aquí.
  static Future<void> deshacerUltimoGuardado() async {
    await ApiService.deshacerUltimoGuardado();
    await restaurarUltimoRespaldo();
  }

  static Future<void> _reconstruirBaseLocal(Map<String, dynamic> contenido) async {
    final db = await DBHelper.database;
    await db.transaction((txn) async {
      for (final tabla in _tablasRespaldadas) {
        await txn.delete(tabla);
        final filas = (contenido[tabla] as List?) ?? [];
        for (final fila in filas) {
          await txn.insert(tabla, Map<String, dynamic>.from(fila as Map));
        }
      }
    });
  }

  static Future<void> _actualizarMeta(DateTime guardadoEn) async {
    final db = await DBHelper.database;
    await db.insert(
      'respaldo_meta',
      {
        'id': 1,
        'ultimo_guardado_en': guardadoEn.toIso8601String(),
        'pendiente': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Última fecha de guardado conocida localmente, o null si nunca se
  /// ha respaldado desde este dispositivo.
  static Future<DateTime?> obtenerUltimoGuardadoEn() async {
    final db = await DBHelper.database;
    final filas = await db.query('respaldo_meta', where: 'id = 1');
    if (filas.isEmpty || filas.first['ultimo_guardado_en'] == null) return null;
    return DateTime.parse(filas.first['ultimo_guardado_en'] as String);
  }
}