// lib/pantallas/estimado/estimado_screen.dart
import 'package:flutter/material.dart';
import '../../db/modelos.dart';
import '../../tema/tema_app.dart';
import 'estimado_service.dart';

class EstimadoScreen extends StatefulWidget {
  final String? obraId;

  const EstimadoScreen({super.key, required this.obraId});

  @override
  State<EstimadoScreen> createState() => _EstimadoScreenState();
}

class _EstimadoScreenState extends State<EstimadoScreen> {
  bool _cargando = true;

  List<PartidaConMaterial> _partidas = [];
  double _totalEstimado = 0;
  double _totalUsado = 0;

  // Estado del formulario "Agregar partida"
  MaterialModel? _materialElegido;
  String _filtroBusqueda = '';
  List<MaterialModel> _resultadosBusqueda = [];
  final _controladorCantidad = TextEditingController();

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  /// Igual que en Resumen: el cascarón reconstruye este widget con un
  /// nuevo obraId cuando cambia la obra activa, sin desmontarlo si
  /// Estimado sigue siendo la pestaña visible.
  @override
  void didUpdateWidget(covariant EstimadoScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.obraId != widget.obraId) {
      setState(() {
        _materialElegido = null;
        _controladorCantidad.clear();
      });
      _cargarDatos();
    }
  }

  @override
  void dispose() {
    _controladorCantidad.dispose();
    super.dispose();
  }

  Future<void> _cargarDatos() async {
    final obraId = widget.obraId;
    if (obraId == null) {
      setState(() {
        _cargando = false;
        _partidas = [];
        _totalEstimado = 0;
        _totalUsado = 0;
      });
      return;
    }

    setState(() => _cargando = true);
    final resultados = await Future.wait([
      EstimadoService.listarPartidas(obraId),
      EstimadoService.totalEstimado(obraId),
      EstimadoService.totalUsado(obraId),
    ]);

    if (!mounted) return;
    setState(() {
      _partidas = resultados[0] as List<PartidaConMaterial>;
      _totalEstimado = resultados[1] as double;
      _totalUsado = resultados[2] as double;
      _cargando = false;
    });

    await _buscarMateriales('');
  }

  Future<void> _buscarMateriales(String texto) async {
    final resultados = await EstimadoService.buscarMaterialesActivos(texto);
    if (!mounted) return;
    setState(() {
      _filtroBusqueda = texto;
      _resultadosBusqueda = resultados;
    });
  }

  void _elegirMaterial(MaterialModel material) {
    setState(() => _materialElegido = material);
  }

  void _cambiarMaterial() {
    setState(() {
      _materialElegido = null;
      _controladorCantidad.clear();
    });
  }

  Future<void> _crearPartida() async {
  final obraId = widget.obraId;
  if (obraId == null || _materialElegido == null) return;
  final cantidad = double.tryParse(_controladorCantidad.text);
  if (cantidad == null || cantidad <= 0) {
    _mostrarMensaje('Ingresa una cantidad válida');
    return;
  }

  final confirmado = await showDialog<bool>(
    context: context,
    builder: (_) => _DialogoConfirmarPartida(
      material: _materialElegido!,
      cantidad: cantidad,
    ),
  );
  if (confirmado != true) return;

  await EstimadoService.crearPartida(
    obraId: obraId,
    materialId: _materialElegido!.id,
    cantidadEstimada: cantidad,
  );

  _controladorCantidad.clear();
  setState(() => _materialElegido = null);
  await _cargarDatos();
  if (mounted) _mostrarMensaje('Partida añadida al estimado');
}

  void _mostrarMensaje(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(texto), duration: const Duration(seconds: 2)),
    );
  }

  String _soles(double v) => 'S/ ${v.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const Center(child: CircularProgressIndicator());

    if (widget.obraId == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Selecciona o crea una obra en la pestaña "Obras"\npara armar aquí su estimado.',
            textAlign: TextAlign.center,
            style: TextStyle(color: ColoresApp.tintaSuave),
          ),
        ),
      );
    }

    final diferencia = _totalEstimado - _totalUsado;
    final dentroDePresupuesto = diferencia >= 0;

    return RefreshIndicator(
      onRefresh: _cargarDatos,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Comparación',
              style: TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.tintaSuave)),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  _FilaEntre(etiqueta: 'Total estimado', valor: _soles(_totalEstimado)),
                  const SizedBox(height: 8),
                  _FilaEntre(etiqueta: 'Total usado', valor: _soles(_totalUsado)),
                  const SizedBox(height: 8),
                  _FilaEntre(
                    etiqueta: 'Diferencia',
                    valor: _soles(diferencia),
                    color: dentroDePresupuesto ? ColoresApp.verdeOk : ColoresApp.sello,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          const Text('Partidas (inmutables)',
              style: TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.tintaSuave)),
          const SizedBox(height: 8),
          if (_partidas.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text('Aún no creas el estimado de esta obra.',
                    style: TextStyle(color: ColoresApp.tintaSuave)),
              ),
            )
          else
            for (final pm in _partidas)
              Card(
                child: ListTile(
                  title: Text(
                    '${pm.material.nombre} — ${pm.partida.cantidadEstimada.toStringAsFixed(0)} ${pm.material.unidad ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'S/ ${pm.partida.precioUnitarioEstimado.toStringAsFixed(2)} / ${pm.material.unidad ?? 'u.'} (precio al crear)',
                    style: const TextStyle(fontSize: 12, color: ColoresApp.tintaSuave),
                  ),
                  trailing: Text(
                    _soles(pm.subtotal),
                    style: const TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.tinta),
                  ),
                ),
              ),

          const SizedBox(height: 20),
          const Text('Agregar partida',
              style: TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.tintaSuave)),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: _materialElegido == null
                  ? _BuscadorMaterial(
                      filtro: _filtroBusqueda,
                      resultados: _resultadosBusqueda,
                      onFiltroCambia: _buscarMateriales,
                      onElegir: _elegirMaterial,
                    )
                  : _FormularioCantidad(
                      material: _materialElegido!,
                      controlador: _controladorCantidad,
                      onCambiarMaterial: _cambiarMaterial,
                      onAgregar: _crearPartida,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilaEntre extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final Color? color;

  const _FilaEntre({required this.etiqueta, required this.valor, this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(etiqueta, style: const TextStyle(color: ColoresApp.tintaSuave)),
        Text(valor,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: color ?? ColoresApp.tinta,
            )),
      ],
    );
  }
}

class _BuscadorMaterial extends StatelessWidget {
  final String filtro;
  final List<MaterialModel> resultados;
  final void Function(String) onFiltroCambia;
  final void Function(MaterialModel) onElegir;

  const _BuscadorMaterial({
    required this.filtro,
    required this.resultados,
    required this.onFiltroCambia,
    required this.onElegir,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          decoration: const InputDecoration(
            labelText: 'Buscar material',
            hintText: 'Ej: Cemento, Fierro...',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: onFiltroCambia,
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220),
          child: resultados.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('Sin resultados.', style: TextStyle(color: ColoresApp.tintaSuave)),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: resultados.length,
                  itemBuilder: (context, i) {
                    final m = resultados[i];
                    return ListTile(
                      dense: true,
                      title: Text(m.nombre),
                      trailing: Text(
                        'S/ ${(m.precioUnitario ?? 0).toStringAsFixed(2)}/${m.unidad ?? 'u.'}',
                        style: const TextStyle(fontSize: 12, color: ColoresApp.tintaSuave),
                      ),
                      onTap: () => onElegir(m),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _FormularioCantidad extends StatelessWidget {
  final MaterialModel material;
  final TextEditingController controlador;
  final VoidCallback onCambiarMaterial;
  final VoidCallback onAgregar;

  const _FormularioCantidad({
    required this.material,
    required this.controlador,
    required this.onCambiarMaterial,
    required this.onAgregar,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: ColoresApp.papel,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(color: ColoresApp.tinta, fontSize: 14),
                    children: [
                      TextSpan(
                        text: material.nombre,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text: '  S/ ${(material.precioUnitario ?? 0).toStringAsFixed(2)}/${material.unidad ?? 'u.'}',
                        style: const TextStyle(color: ColoresApp.tintaSuave, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
              TextButton(onPressed: onCambiarMaterial, child: const Text('Cambiar')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: controlador,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Cantidad estimada (${material.unidad ?? 'u.'})',
            hintText: '0',
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: onAgregar,
            child: const Text('Añadir partida'),
          ),
        ),
      ],
    );
  }
}

class _DialogoConfirmarPartida extends StatelessWidget {
  final MaterialModel material;
  final double cantidad;

  const _DialogoConfirmarPartida({required this.material, required this.cantidad});

  String _soles(double v) => 'S/ ${v.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final precioUnitario = material.precioUnitario ?? 0;
    final subtotal = cantidad * precioUnitario;
    final unidad = material.unidad ?? 'u.';

    return AlertDialog(
      title: const Text('Confirmar partida'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            material.nombre,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: ColoresApp.tinta,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Esta partida no se podrá editar ni borrar después.',
            style: TextStyle(fontSize: 12, color: ColoresApp.tintaSuave),
          ),
          const SizedBox(height: 20),

          // Cantidad en grande
          _FilaGrande(
            etiqueta: 'Cantidad',
            valor: '${cantidad.toStringAsFixed(0)} $unidad',
          ),
          const SizedBox(height: 14),
          // Precio unitario en grande
          _FilaGrande(
            etiqueta: 'Precio unitario',
            valor: '${_soles(precioUnitario)} / $unidad',
          ),
          const Divider(height: 28, color: ColoresApp.linea),
          // Subtotal, el más grande de todos
          Text(
            'Subtotal',
            style: const TextStyle(fontSize: 12, color: ColoresApp.tintaSuave),
          ),
          const SizedBox(height: 2),
          Text(
            _soles(subtotal),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: ColoresApp.naranja,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Confirmar'),
        ),
      ],
    );
  }
}

class _FilaGrande extends StatelessWidget {
  final String etiqueta;
  final String valor;

  const _FilaGrande({required this.etiqueta, required this.valor});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(etiqueta, style: const TextStyle(fontSize: 12, color: ColoresApp.tintaSuave)),
        const SizedBox(height: 2),
        Text(
          valor,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: ColoresApp.tinta,
          ),
        ),
      ],
    );
  }
}