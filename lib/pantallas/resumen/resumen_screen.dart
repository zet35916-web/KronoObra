// lib/pantallas/resumen/resumen_screen.dart
import 'package:flutter/material.dart';
import '../../db/modelos.dart';
import '../../tema/tema_app.dart';
import 'resumen_service.dart';

class ResumenScreen extends StatefulWidget {
  final String? obraId;

  const ResumenScreen({super.key, required this.obraId});

  @override
  State<ResumenScreen> createState() => _ResumenScreenState();
}

class _ResumenScreenState extends State<ResumenScreen> {
  bool _cargando = true;

  List<MaterialConStock> _bajoStock = [];
  double _totalEstimado = 0;
  double _totalUsado = 0;
  List<Asiento> _ultimosAsientos = [];

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  /// El cascarón (main.dart) reconstruye este widget con un nuevo
  /// obraId cada vez que cambia la obra activa, sin desmontar la
  /// pantalla si sigue siendo la pestaña visible — por eso se recarga
  /// aquí y no solo en initState.
  @override
  void didUpdateWidget(covariant ResumenScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.obraId != widget.obraId) _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    final obraId = widget.obraId;
    if (obraId == null) {
      setState(() {
        _cargando = false;
        _bajoStock = [];
        _totalEstimado = 0;
        _totalUsado = 0;
        _ultimosAsientos = [];
      });
      return;
    }

    setState(() => _cargando = true);
    final resultados = await Future.wait([
      ResumenService.listarMaterialesBajoStock(obraId),
      ResumenService.totalEstimado(obraId),
      ResumenService.totalUsado(obraId),
      ResumenService.listarUltimosAsientos(obraId, limite: 5),
    ]);

    if (!mounted) return;
    setState(() {
      _bajoStock = resultados[0] as List<MaterialConStock>;
      _totalEstimado = resultados[1] as double;
      _totalUsado = resultados[2] as double;
      _ultimosAsientos = resultados[3] as List<Asiento>;
      _cargando = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const Center(child: CircularProgressIndicator());

    if (widget.obraId == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Selecciona o crea una obra en la pestaña "Obras"\npara ver aquí su resumen.',
            textAlign: TextAlign.center,
            style: TextStyle(color: ColoresApp.tintaSuave),
          ),
        ),
      );
    }

    final diferencia = _totalEstimado - _totalUsado;

    return RefreshIndicator(
      onRefresh: _cargarDatos,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SeccionEstimado(
            totalEstimado: _totalEstimado,
            totalUsado: _totalUsado,
            diferencia: diferencia,
          ),
          const SizedBox(height: 20),
          _SeccionStockBajo(materiales: _bajoStock),
          const SizedBox(height: 20),
          _SeccionUltimosAsientos(asientos: _ultimosAsientos),
        ],
      ),
    );
  }
}

// ============================================================
// Sección: Estimado vs. Usado
// ============================================================
class _SeccionEstimado extends StatelessWidget {
  final double totalEstimado;
  final double totalUsado;
  final double diferencia;

  const _SeccionEstimado({
    required this.totalEstimado,
    required this.totalUsado,
    required this.diferencia,
  });

  String _soles(double v) => 'S/ ${v.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final dentroDePresupuesto = diferencia >= 0;
    final colorDiferencia = dentroDePresupuesto ? ColoresApp.verdeOk : ColoresApp.sello;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Estimado de precio',
                style: TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.tintaSuave)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ColumnaCifra(
                    etiqueta: 'Estimado',
                    valor: _soles(totalEstimado),
                    color: ColoresApp.tinta,
                  ),
                ),
                Expanded(
                  child: _ColumnaCifra(
                    etiqueta: 'Usado',
                    valor: _soles(totalUsado),
                    color: ColoresApp.tinta,
                  ),
                ),
                Expanded(
                  child: _ColumnaCifra(
                    etiqueta: dentroDePresupuesto ? 'Disponible' : 'Excedido',
                    valor: _soles(diferencia.abs()),
                    color: colorDiferencia,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ColumnaCifra extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final Color color;

  const _ColumnaCifra({required this.etiqueta, required this.valor, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(etiqueta, style: const TextStyle(fontSize: 11, color: ColoresApp.tintaSuave)),
        const SizedBox(height: 2),
        Text(valor,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color)),
      ],
    );
  }
}

// ============================================================
// Sección: Materiales con stock bajo
// ============================================================
class _SeccionStockBajo extends StatelessWidget {
  final List<MaterialConStock> materiales;

  const _SeccionStockBajo({required this.materiales});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('Stock bajo',
                style: TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.tintaSuave)),
            const SizedBox(width: 6),
            if (materiales.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: ColoresApp.sello,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('${materiales.length}',
                    style: const TextStyle(color: Colors.white, fontSize: 11)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (materiales.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline, color: ColoresApp.verdeOk, size: 18),
                  SizedBox(width: 8),
                  Text('Todo el stock está en orden',
                      style: TextStyle(color: ColoresApp.tintaSuave)),
                ],
              ),
            ),
          )
        else
          for (final m in materiales)
            Card(
              child: ListTile(
                leading: const Icon(Icons.warning_amber_rounded, color: ColoresApp.sello),
                title: Text(m.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  'Mínimo: ${m.stockMinimo.toStringAsFixed(0)} ${m.unidad ?? ''}',
                  style: const TextStyle(color: ColoresApp.tintaSuave, fontSize: 12),
                ),
                trailing: Text(
                  '${m.stockActual.toStringAsFixed(0)} ${m.unidad ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.sello),
                ),
              ),
            ),
      ],
    );
  }
}

// ============================================================
// Sección: Últimos asientos del libro de obra
// ============================================================
class _SeccionUltimosAsientos extends StatelessWidget {
  final List<Asiento> asientos;

  const _SeccionUltimosAsientos({required this.asientos});

  static const _colorPorTipo = {
    'avance': ColoresApp.verdeOk,
    'retraso': ColoresApp.naranja,
    'accidente': ColoresApp.sello,
    'consulta_tecnica': ColoresApp.tintaSuave,
    'modificacion': ColoresApp.tintaSuave,
    'orden': ColoresApp.tintaSuave,
  };

  static const _etiquetaPorTipo = {
    'avance': 'Avance',
    'retraso': 'Retraso',
    'accidente': 'Accidente',
    'consulta_tecnica': 'Consulta técnica',
    'modificacion': 'Modificación',
    'orden': 'Orden',
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Últimos asientos',
            style: TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.tintaSuave)),
        const SizedBox(height: 8),
        if (asientos.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text('Aún no hay asientos en el libro de obra',
                  style: TextStyle(color: ColoresApp.tintaSuave)),
            ),
          )
        else
          for (final a in asientos)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: (_colorPorTipo[a.tipo] ?? ColoresApp.tintaSuave)
                                .withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _etiquetaPorTipo[a.tipo] ?? a.tipo,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _colorPorTipo[a.tipo] ?? ColoresApp.tintaSuave,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${a.fecha}${a.hora != null ? ' · ${a.hora}' : ''}',
                          style: const TextStyle(fontSize: 11, color: ColoresApp.tintaSuave),
                        ),
                      ],
                    ),
                    if ((a.textoGenerado ?? a.descripcion ?? '').isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        a.textoGenerado ?? a.descripcion ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: ColoresApp.tinta),
                      ),
                    ],
                  ],
                ),
              ),
            ),
      ],
    );
  }
}