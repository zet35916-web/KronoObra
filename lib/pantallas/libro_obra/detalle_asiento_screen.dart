import 'package:flutter/material.dart';
import '../../db/modelos.dart';
import '../../tema/tema_app.dart';
import 'libro_obra_service.dart';
import 'nuevo_asiento_screen.dart';

class DetalleAsientoScreen extends StatefulWidget {
  final String asientoId;
  const DetalleAsientoScreen({super.key, required this.asientoId});

  @override
  State<DetalleAsientoScreen> createState() => _DetalleAsientoScreenState();
}

class _DetalleAsientoScreenState extends State<DetalleAsientoScreen> {
  Asiento? _asiento;
  List<MovimientoConMaterial> _materiales = [];
  List<Personal> _personal = [];
  bool _cargando = true;

  static const _etiquetaMotivo = {
    'consumo_obra': 'Consumo de obra',
    'reabastecimiento': 'Reabastecimiento',
    'hallazgo': 'Hallazgo',
    'ajuste_inventario': 'Ajuste de inventario',
    'perdida': 'Pérdida',
  };

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    final asiento = await LibroObraService.obtenerAsiento(widget.asientoId);
    final materiales = await LibroObraService.listarMaterialesDeAsiento(widget.asientoId);
    final personal = await LibroObraService.listarPersonalDeAsiento(widget.asientoId);
    if (!mounted) return;
    setState(() {
      _asiento = asiento;
      _materiales = materiales;
      _personal = personal;
      _cargando = false;
    });
  }

  Future<void> _corregir() async {
    final resultado = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => NuevoAsientoScreen(obraId: _asiento!.obraId, corrigeAsientoId: _asiento!.id),
      ),
    );
    if (resultado == true && mounted) {
      Navigator.pop(context, true); // avisa al timeline que refresque
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_asiento != null ? 'Asiento N° ${_asiento!.numeroAsiento}' : 'Detalle')),
      body: _cargando || _asiento == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: ColoresApp.papel,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(_asiento!.tipo.replaceAll('_', ' '),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                    const Spacer(),
                    Text('${_asiento!.fecha}${_asiento!.hora != null ? " · ${_asiento!.hora}" : ""}',
                        style: const TextStyle(fontSize: 12, color: ColoresApp.tintaSuave)),
                  ],
                ),

                if (_asiento!.corrigeA != null)
                  Container(
                    margin: const EdgeInsets.only(top: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: ColoresApp.naranjaSuave.withOpacity(0.35),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text('Este asiento es una corrección de otro anterior.',
                        style: TextStyle(fontSize: 12.5)),
                  ),

                const SizedBox(height: 16),
                _grillaDatos(),

                const SizedBox(height: 20),
                const Text('Participantes', style: TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.tintaSuave)),
                const SizedBox(height: 8),
                _personal.isEmpty
                    ? const Text('Sin personal registrado.', style: TextStyle(color: ColoresApp.tintaSuave, fontSize: 13))
                    : Wrap(
                        spacing: 6, runSpacing: 6,
                        children: _personal.map((p) => Chip(
                          label: Text('${p.nombre}${p.rol != null && p.rol!.isNotEmpty ? " · ${p.rol}" : ""}'),
                        )).toList(),
                      ),

                const SizedBox(height: 20),
                const Text('Materiales del asiento', style: TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.tintaSuave)),
                const SizedBox(height: 8),
                _materiales.isEmpty
                    ? const Text('Sin materiales asociados.', style: TextStyle(color: ColoresApp.tintaSuave, fontSize: 13))
                    : _tablaMateriales(),

                const SizedBox(height: 20),
                const Text('Asunto / descripción', style: TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.tintaSuave)),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      (_asiento!.descripcion?.trim().isNotEmpty ?? false)
                          ? _asiento!.descripcion!
                          : 'Sin descripción adicional.',
                      style: const TextStyle(fontSize: 13.5),
                    ),
                  ),
                ),

                const SizedBox(height: 20),
                const Text('Texto del asiento', style: TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.tintaSuave)),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ColoresApp.papelAlto,
                    border: const Border(left: BorderSide(color: ColoresApp.naranja, width: 3)),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(_asiento!.textoGenerado ?? '', style: const TextStyle(fontSize: 13, height: 1.5)),
                ),

                const SizedBox(height: 20),
                const Text(
                  'Asiento cerrado — no editable. Para corregirlo, se crea un asiento nuevo referenciado.',
                  style: TextStyle(fontSize: 11.5, color: ColoresApp.tintaSuave),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _corregir,
                  icon: const Icon(Icons.edit_note, size: 18),
                  label: const Text('Corregir este asiento'),
                ),
                const SizedBox(height: 30),
              ],
            ),
    );
  }

  Widget _grillaDatos() {
    final campos = <(String, String)>[
      ('Zona', _asiento!.zona ?? '—'),
      ('Clima', _asiento!.clima ?? '—'),
      if (_asiento!.cantidadEjecutada != null)
        ('Metrado', '${_asiento!.cantidadEjecutada} ${_asiento!.unidadEjecutada ?? ''}'),
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ColoresApp.papel,
        border: Border.all(color: ColoresApp.linea),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Wrap(
        spacing: 24, runSpacing: 12,
        children: campos.map((c) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.$1, style: const TextStyle(fontSize: 10.5, color: ColoresApp.tintaSuave)),
            Text(c.$2, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          ],
        )).toList(),
      ),
    );
  }

  Widget _tablaMateriales() {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Table(
        columnWidths: const {
          0: FlexColumnWidth(2.2),
          1: FlexColumnWidth(1.3),
          2: FlexColumnWidth(1),
          3: FlexColumnWidth(1.6),
        },
        children: [
          const TableRow(
            decoration: BoxDecoration(color: ColoresApp.tinta),
            children: [
              _CeldaTabla('Material', esEncabezado: true),
              _CeldaTabla('Mov.', esEncabezado: true),
              _CeldaTabla('Cant.', esEncabezado: true),
              _CeldaTabla('Motivo', esEncabezado: true),
            ],
          ),
          for (final mc in _materiales)
            TableRow(
              children: [
                _CeldaTabla(mc.material.nombre),
                _CeldaTabla(
                  mc.movimiento.tipo == 'entrada' ? '↑ entrada' : '↓ salida',
                  color: mc.movimiento.tipo == 'entrada' ? ColoresApp.verdeOk : ColoresApp.sello,
                ),
                _CeldaTabla('${mc.movimiento.cantidad} ${mc.material.unidad ?? ""}'),
                _CeldaTabla(_etiquetaMotivo[mc.movimiento.motivo] ?? mc.movimiento.motivo),
              ],
            ),
        ],
      ),
    );
  }
}

class _CeldaTabla extends StatelessWidget {
  final String texto;
  final bool esEncabezado;
  final Color? color;
  const _CeldaTabla(this.texto, {this.esEncabezado = false, this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: esEncabezado ? 10.5 : 12.5,
          fontWeight: esEncabezado ? FontWeight.w700 : FontWeight.w600,
          color: esEncabezado ? Colors.white : (color ?? ColoresApp.tinta),
        ),
      ),
    );
  }
}
