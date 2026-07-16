import '../../db/modelos.dart';

/// Convierte datos estructurados de un asiento en el texto legible del
/// libro de obra. Es una función PURA (sin acceso a base de datos, sin
/// IA) — dado el mismo input, siempre da el mismo resultado. Se llama
/// en vivo mientras el asiento está abierto (vista previa) y una última
/// vez al cerrarlo (snapshot que queda fijo para siempre en `texto_generado`).
class GeneradorTexto {
  static const _etiquetaTipo = {
    'avance': 'Avance de obra',
    'retraso': 'Retraso / contratiempo',
    'accidente': 'Incidente registrado',
    'orden': 'Orden dada',
    'consulta_tecnica': 'Consulta técnica',
    'modificacion': 'Modificación registrada',
  };

  static String generar({
    required Asiento asiento,
    required List<MovimientoConMaterial> movimientos,
    required List<String> nombresPersonal,
  }) {
    final partes = <String>[];

    partes.add(_encabezado(asiento));

    if (asiento.cantidadEjecutada != null) {
      final cant = _formatearNumero(asiento.cantidadEjecutada!);
      final unidad = asiento.unidadEjecutada ?? '';
      partes.add('Se ejecutaron $cant $unidad'.trim());
    }

    if (movimientos.isNotEmpty) {
      final frases = movimientos.map(_fraseMaterial).toList();
      partes.add('Materiales: ${_listar(frases)}');
    }

    if (nombresPersonal.isNotEmpty) {
      partes.add('Personal presente: ${_listar(nombresPersonal)}');
    }

    if (asiento.descripcion != null && asiento.descripcion!.trim().isNotEmpty) {
      partes.add(asiento.descripcion!.trim());
    }

    return '${partes.join('. ')}.';
  }

  static String _encabezado(Asiento a) {
    final tipo = _etiquetaTipo[a.tipo] ?? a.tipo;
    final fechaHora = (a.hora != null && a.hora!.isNotEmpty) ? '${a.fecha} ${a.hora}' : a.fecha;
    final clima = (a.clima != null && a.clima!.isNotEmpty) ? ', clima: ${a.clima}' : '';
    return '$tipo en ${a.zona ?? "zona sin especificar"}, $fechaHora$clima';
  }

  static String _fraseMaterial(MovimientoConMaterial mc) {
    final cantidad = mc.movimiento.cantidad;
    final cant = _formatearNumero(cantidad);
    final unidad = mc.material.unidad ?? '';
    final nombre = mc.material.nombre;

    final verbo = switch (mc.movimiento.motivo) {
      'consumo_obra' => cantidad == 1 ? 'se utilizó' : 'se utilizaron',
      'reabastecimiento' => cantidad == 1 ? 'ingresó' : 'ingresaron',
      'hallazgo' => 'se recuperó',
      'ajuste_inventario' => 'se corrigió',
      'perdida' => 'se reportó pérdida de',
      _ => 'se registró',
    };

    return '$verbo $cant $unidad de $nombre'.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _listar(List<String> items) {
    if (items.length <= 1) return items.join();
    return '${items.sublist(0, items.length - 1).join(', ')} y ${items.last}';
  }

  static String _formatearNumero(double n) => n % 1 == 0 ? n.toStringAsFixed(0) : n.toString();
}
