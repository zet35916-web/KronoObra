import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../../db/modelos.dart';
import '../../tema/tema_app.dart';
import '../inventario/inventario_service.dart';
import 'libro_obra_service.dart';
import 'generador_texto.dart';

class _FilaMaterial {
  String? materialId;
  String tipo; // entrada | salida
  double cantidad;
  String motivo;
  _FilaMaterial({this.materialId, this.tipo = 'salida', this.cantidad = 1, this.motivo = 'consumo_obra'});
}

class NuevoAsientoScreen extends StatefulWidget {
  final String obraId;
  /// Si viene, este formulario es una CORRECCIÓN de ese asiento — el
  /// borrador ya nace con corrige_a apuntando a él (lo crea el service).
  final String? corrigeAsientoId;

  const NuevoAsientoScreen({super.key, required this.obraId, this.corrigeAsientoId});

  @override
  State<NuevoAsientoScreen> createState() => _NuevoAsientoScreenState();
}

class _NuevoAsientoScreenState extends State<NuevoAsientoScreen> {
  static const _tipos = ['avance', 'retraso', 'accidente', 'orden', 'consulta_tecnica', 'modificacion'];

  Asiento? _borrador;
  bool _cargando = true;
  bool _guardadoOk = false; // para no borrar el borrador al salir si ya se guardó

  String _tipo = 'avance';
  String _zona = '';
  String _clima = '';
  TimeOfDay? _hora;
  double? _cantidadEjecutada;
  final _controladorUnidadEjecutada = TextEditingController();
  final _controladorDescripcion = TextEditingController();
  final _controladorZonaLibre = TextEditingController();
  final _controladorClimaLibre = TextEditingController();

  List<Personal> _personalObra = [];
  final Set<String> _personalSeleccionado = {};

  List<MaterialModel> _materialesObra = [];
  final List<_FilaMaterial> _filasMateriales = [];

  List<String> _zonasSugeridas = [];
  List<String> _climasSugeridos = [];
  bool _expandirZona = false;
  bool _expandirClima = false;

  final stt.SpeechToText _speech = stt.SpeechToText();

  @override
  void initState() {
    super.initState();
    _hora = TimeOfDay.now();
    _iniciar();
  }

  Future<void> _iniciar() async {
    final personal = await LibroObraService.listarPersonalDeObra(widget.obraId);
    final materiales = await InventarioService.listarMaterialesDeObra(widget.obraId);
    final zonas = await LibroObraService.sugerenciasPorHistorial('zona', widget.obraId);
    final climas = await LibroObraService.sugerenciasPorHistorial('clima', widget.obraId);

    final Asiento borrador;
    if (widget.corrigeAsientoId != null) {
      borrador = await LibroObraService.corregirAsiento(widget.corrigeAsientoId!);
    } else {
      borrador = await LibroObraService.crearBorradorAsiento(
        obraId: widget.obraId,
        tipo: _tipo,
        fecha: DateTime.now().toIso8601String().substring(0, 10),
        hora: _formatearHora(_hora!),
      );
    }

    if (!mounted) return;
    setState(() {
      _borrador = borrador;
      _tipo = borrador.tipo;
      _personalObra = personal;
      _materialesObra = materiales;
      _zonasSugeridas = zonas;
      _climasSugeridos = climas.isEmpty ? const ['Soleado', 'Nublado', 'Lluvia'] : climas;
      _cargando = false;
    });
  }

  String _formatearHora(TimeOfDay h) =>
      '${h.hour.toString().padLeft(2, '0')}:${h.minute.toString().padLeft(2, '0')}';

  Future<void> _guardarCampo(String columna, dynamic valor) async {
    if (_borrador == null) return;
    await LibroObraService.actualizarBorradorAsiento(_borrador!.id, {columna: valor});
  }

  Future<void> _guardarMateriales() async {
    if (_borrador == null) return;
    final filasValidas = _filasMateriales.where((f) => f.materialId != null && f.cantidad > 0);
    await LibroObraService.actualizarMaterialesDelBorrador(
      _borrador!.id,
      widget.obraId,
      _borrador!.fecha,
      filasValidas
          .map((f) => (materialId: f.materialId!, tipo: f.tipo, cantidad: f.cantidad, motivo: f.motivo))
          .toList(),
    );
  }

  Future<void> _guardarPersonal() async {
    if (_borrador == null) return;
    await LibroObraService.actualizarPersonalDelBorrador(_borrador!.id, _personalSeleccionado.toList());
  }

  // ---------- Dictado por voz ----------
  Future<void> _dictar(void Function(String texto) alReconocer) async {
    final disponible = await _speech.initialize(
      onError: (e) => _mensaje('No se pudo escuchar, intenta de nuevo'),
    );
    if (!disponible) {
      _mensaje('Dictado no disponible en este dispositivo');
      return;
    }
    _mensaje('Escuchando...');
    await _speech.listen(
      localeId: 'es_PE',
      onResult: (resultado) {
        if (resultado.finalResult) {
          alReconocer(resultado.recognizedWords);
        }
      },
    );
  }

  void _mensaje(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(texto), duration: const Duration(seconds: 2)),
    );
  }

  // ---------- Vista previa (sin ir a la base de datos) ----------
  String _generarVistaPrevia() {
    if (_borrador == null) return '';
    final asientoPreview = Asiento(
      id: _borrador!.id,
      numeroAsiento: _borrador!.numeroAsiento,
      obraId: widget.obraId,
      tipo: _tipo,
      fecha: _borrador!.fecha,
      hora: _hora != null ? _formatearHora(_hora!) : null,
      zona: _zona,
      clima: _clima,
      cantidadEjecutada: _cantidadEjecutada,
      unidadEjecutada: _controladorUnidadEjecutada.text,
      descripcion: _controladorDescripcion.text,
    );

    final movsPreview = _filasMateriales.where((f) => f.materialId != null).map((f) {
      final mat = _materialesObra.firstWhere((m) => m.id == f.materialId);
      return MovimientoConMaterial(
        Movimiento(materialId: f.materialId!, obraId: widget.obraId, tipo: f.tipo, cantidad: f.cantidad, motivo: f.motivo, fecha: _borrador!.fecha),
        mat,
      );
    }).toList();

    final nombresPersonal = _personalObra
        .where((p) => _personalSeleccionado.contains(p.id))
        .map((p) => p.nombre)
        .toList();

    return GeneradorTexto.generar(asiento: asientoPreview, movimientos: movsPreview, nombresPersonal: nombresPersonal);
  }

  // ---------- Guardar / Cancelar ----------
  Future<void> _guardarYCerrar() async {
    if (_zona.trim().isEmpty) {
      _mensaje('Elige o escribe una zona');
      return;
    }
    await _guardarMateriales();
    await _guardarPersonal();
    await LibroObraService.cerrarAsiento(_borrador!.id);
    _guardadoOk = true;
    if (mounted) Navigator.pop(context, true);
  }

  Future<bool> _confirmarSalir() async {
    if (_guardadoOk || _borrador == null) return true;
    final descartar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Descartar asiento?'),
        content: const Text('Lo que llevas escrito no se guardará.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Seguir editando')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Descartar')),
        ],
      ),
    );
    if (descartar == true) {
      await LibroObraService.eliminarBorrador(_borrador!.id);
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmarSalir() && mounted) Navigator.pop(context, false);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.corrigeAsientoId != null ? 'Corregir asiento' : 'Nuevo asiento'),
        ),
        body: _cargando
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (widget.corrigeAsientoId != null)
                    Container(
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: ColoresApp.naranjaSuave.withOpacity(0.4),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Este asiento corrige uno anterior. El original no se modifica.',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),

                  const Text('Tipo', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: ColoresApp.tintaSuave)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6, runSpacing: 6,
                    children: _tipos.map((t) => ChoiceChip(
                      label: Text(t.replaceAll('_', ' ')),
                      selected: _tipo == t,
                      onSelected: (_) {
                        setState(() => _tipo = t);
                        _guardarCampo('tipo', t);
                      },
                    )).toList(),
                  ),

                  const SizedBox(height: 16),
                  _campoConHistorial(
                    titulo: 'Zona',
                    valorActual: _zona,
                    sugeridos: _zonasSugeridas,
                    expandido: _expandirZona,
                    alExpandir: () => setState(() => _expandirZona = !_expandirZona),
                    controladorLibre: _controladorZonaLibre,
                    alElegir: (v) {
                      setState(() => _zona = v);
                      _guardarCampo('zona', v);
                    },
                    campo: 'zona',
                  ),

                  const SizedBox(height: 14),
                  _campoConHistorial(
                    titulo: 'Clima',
                    valorActual: _clima,
                    sugeridos: _climasSugeridos,
                    expandido: _expandirClima,
                    alExpandir: () => setState(() => _expandirClima = !_expandirClima),
                    controladorLibre: _controladorClimaLibre,
                    alElegir: (v) {
                      setState(() => _clima = v);
                      _guardarCampo('clima', v);
                    },
                    campo: 'clima',
                  ),

                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Text('Hora', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: ColoresApp.tintaSuave)),
                      const Spacer(),
                      TextButton.icon(
                        icon: const Icon(Icons.access_time, size: 16),
                        label: Text(_hora != null ? _formatearHora(_hora!) : '--:--'),
                        onPressed: () async {
                          final elegida = await showTimePicker(context: context, initialTime: _hora ?? TimeOfDay.now());
                          if (elegida != null) {
                            setState(() => _hora = elegida);
                            _guardarCampo('hora', _formatearHora(elegida));
                          }
                        },
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),
                  const Text('Personal presente', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: ColoresApp.tintaSuave)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6, runSpacing: 6,
                    children: [
                      ..._personalObra.map((p) => FilterChip(
                        label: Text(p.nombre),
                        selected: _personalSeleccionado.contains(p.id),
                        onSelected: (sel) {
                          setState(() {
                            sel ? _personalSeleccionado.add(p.id) : _personalSeleccionado.remove(p.id);
                          });
                          _guardarPersonal();
                        },
                      )),
                      ActionChip(
                        avatar: const Icon(Icons.add, size: 16),
                        label: const Text('nuevo'),
                        onPressed: _agregarPersonalRapido,
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),
                  const Text('Materiales usados', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: ColoresApp.tintaSuave)),
                  const SizedBox(height: 8),
                  ..._filasMateriales.asMap().entries.map((e) => _filaMaterial(e.key, e.value)),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _filasMateriales.add(_FilaMaterial())),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Agregar material'),
                  ),

                  const SizedBox(height: 16),
                  const Text('Metrado (opcional)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: ColoresApp.tintaSuave)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(hintText: 'Cantidad'),
                          onChanged: (v) {
                            _cantidadEjecutada = double.tryParse(v.replaceAll(',', '.'));
                            _guardarCampo('cantidad_ejecutada', _cantidadEjecutada);
                            setState(() {});
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _controladorUnidadEjecutada,
                          decoration: const InputDecoration(hintText: 'Unidad (m2, m3...)'),
                          onChanged: (v) {
                            _guardarCampo('unidad_ejecutada', v);
                            setState(() {});
                          },
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),
                  const Text('Descripción', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: ColoresApp.tintaSuave)),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controladorDescripcion,
                          maxLines: 3,
                          decoration: const InputDecoration(hintText: '¿Qué pasó hoy?'),
                          onChanged: (v) {
                            _guardarCampo('descripcion', v);
                            setState(() {});
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: () => _dictar((texto) {
                          _controladorDescripcion.text =
                              '${_controladorDescripcion.text} $texto'.trim();
                          _guardarCampo('descripcion', _controladorDescripcion.text);
                          setState(() {});
                        }),
                        icon: const Icon(Icons.mic),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),
                  const Text('Vista previa', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: ColoresApp.tintaSuave)),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ColoresApp.papelAlto,
                      border: const Border(left: BorderSide(color: ColoresApp.naranja, width: 3)),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(_generarVistaPrevia(), style: const TextStyle(fontSize: 13, height: 1.5)),
                  ),

                  const SizedBox(height: 20),
                  ElevatedButton(onPressed: _guardarYCerrar, child: const Text('Guardar asiento')),
                  const SizedBox(height: 60),
                ],
              ),
      ),
    );
  }

  Future<void> _agregarPersonalRapido() async {
    final controlador = TextEditingController();
    final nombre = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nuevo trabajador'),
        content: TextField(controller: controlador, decoration: const InputDecoration(labelText: 'Nombre')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, controlador.text.trim()), child: const Text('Agregar')),
        ],
      ),
    );
    if (nombre == null || nombre.isEmpty) return;
    final personal = await LibroObraService.agregarPersonalRapido(widget.obraId, nombre);
    setState(() {
      _personalObra.add(personal);
      _personalSeleccionado.add(personal.id);
    });
    await _guardarPersonal();
  }

  Widget _filaMaterial(int indice, _FilaMaterial fila) {
    final opcionesMotivo = fila.tipo == 'entrada'
        ? const {'reabastecimiento': 'Reabastec.', 'hallazgo': 'Hallazgo', 'ajuste_inventario': 'Ajuste'}
        : const {'consumo_obra': 'Consumo', 'perdida': 'Pérdida', 'ajuste_inventario': 'Ajuste'};

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    initialValue: fila.materialId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Material', isDense: true),
                    items: _materialesObra
                        .map((m) => DropdownMenuItem(value: m.id, child: Text(m.nombre, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (v) {
                      setState(() => fila.materialId = v);
                      _guardarMateriales();
                    },
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18, color: ColoresApp.sello),
                  onPressed: () {
                    setState(() => _filasMateriales.removeAt(indice));
                    _guardarMateriales();
                  },
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'entrada', label: Text('Entrada', style: TextStyle(fontSize: 11))),
                      ButtonSegment(value: 'salida', label: Text('Salida', style: TextStyle(fontSize: 11))),
                    ],
                    selected: {fila.tipo},
                    onSelectionChanged: (s) {
                      setState(() {
                        fila.tipo = s.first;
                        fila.motivo = s.first == 'entrada' ? 'reabastecimiento' : 'consumo_obra';
                      });
                      _guardarMateriales();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: fila.cantidad.toString(),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Cantidad', isDense: true),
                    onChanged: (v) {
                      fila.cantidad = double.tryParse(v.replaceAll(',', '.')) ?? 0;
                      _guardarMateriales();
                      setState(() {});
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: fila.motivo,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Motivo', isDense: true),
                    items: opcionesMotivo.entries
                        .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, style: const TextStyle(fontSize: 12))))
                        .toList(),
                    onChanged: (v) {
                      setState(() => fila.motivo = v ?? fila.motivo);
                      _guardarMateriales();
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _campoConHistorial({
    required String titulo,
    required String valorActual,
    required List<String> sugeridos,
    required bool expandido,
    required VoidCallback alExpandir,
    required TextEditingController controladorLibre,
    required void Function(String) alElegir,
    required String campo,
  }) {
    final top3 = sugeridos.take(3).toList();
    final resto = sugeridos.skip(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: ColoresApp.tintaSuave)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6, runSpacing: 6,
          children: [
            ...top3.map((v) => ChoiceChip(
              label: Text(v),
              selected: valorActual == v,
              onSelected: (_) => alElegir(v),
            )),
            if (resto.isNotEmpty)
              ActionChip(
                label: Text(expandido ? 'ocultar' : 'ver ${resto.length} más'),
                onPressed: alExpandir,
              ),
          ],
        ),
        if (expandido && resto.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6, runSpacing: 6,
            children: resto.map((v) => ChoiceChip(
              label: Text(v),
              selected: valorActual == v,
              onSelected: (_) => alElegir(v),
            )).toList(),
          ),
        ],
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: controladorLibre,
                decoration: InputDecoration(hintText: 'Escribir otro/a $titulo...', isDense: true),
                onChanged: alElegir,
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filled(
              iconSize: 18,
              onPressed: () => _dictar((texto) {
                controladorLibre.text = texto;
                alElegir(texto);
              }),
              icon: const Icon(Icons.mic),
            ),
          ],
        ),
      ],
    );
  }
}
