import 'package:flutter/material.dart';
import '../../db/modelos.dart';
import '../../tema/tema_app.dart';
import 'libro_obra_service.dart';
import 'nuevo_asiento_screen.dart';
import 'detalle_asiento_screen.dart';

class LibroObraScreen extends StatefulWidget {
  final String? obraId;
  const LibroObraScreen({super.key, required this.obraId});

  @override
  State<LibroObraScreen> createState() => _LibroObraScreenState();
}

class _LibroObraScreenState extends State<LibroObraScreen> {
  List<Asiento> _asientos = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void didUpdateWidget(covariant LibroObraScreen old) {
    super.didUpdateWidget(old);
    if (old.obraId != widget.obraId) _cargar();
  }

  Future<void> _cargar() async {
    if (widget.obraId == null) {
      setState(() {
        _asientos = [];
        _cargando = false;
      });
      return;
    }
    setState(() => _cargando = true);
    final asientos = await LibroObraService.listarAsientosDeObra(widget.obraId!);
    if (!mounted) return;
    setState(() {
      _asientos = asientos;
      _cargando = false;
    });
  }

  Future<void> _abrirNuevoAsiento() async {
    final guardado = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => NuevoAsientoScreen(obraId: widget.obraId!)),
    );
    if (guardado == true) _cargar();
  }

  Future<void> _abrirDetalle(Asiento asiento) async {
    final corrigioSeGuardo = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => DetalleAsientoScreen(asientoId: asiento.id)),
    );
    if (corrigioSeGuardo == true) _cargar();
  }

  static const _badgeColores = {
    'avance': ColoresApp.verdeOk,
    'retraso': Color(0xFF9C5B12),
    'accidente': ColoresApp.sello,
    'orden': Color(0xFF33437A),
    'consulta_tecnica': Color(0xFF8A6A16),
    'modificacion': Color(0xFF5D3F87),
  };

  @override
  Widget build(BuildContext context) {
    if (widget.obraId == null) {
      return const Center(
        child: Text('Selecciona una obra primero.', style: TextStyle(color: ColoresApp.tintaSuave)),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _abrirNuevoAsiento,
        icon: const Icon(Icons.add),
        label: const Text('Nuevo asiento'),
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _cargar,
              child: _asientos.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(16),
                      children: const [
                        SizedBox(height: 60),
                        Center(
                          child: Text(
                            'Aún no hay asientos.\nToca "Nuevo asiento" para crear el primero.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: ColoresApp.tintaSuave),
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                      itemCount: _asientos.length,
                      itemBuilder: (context, i) {
                        final a = _asientos[i];
                        final color = _badgeColores[a.tipo] ?? ColoresApp.tintaSuave;
                        return Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _abrirDetalle(a),
                            child: Padding(
                              padding: const EdgeInsets.all(13),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          border: Border.all(color: ColoresApp.sello, width: 1.5),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'N° ${a.numeroAsiento}',
                                          style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: ColoresApp.sello,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: color.withOpacity(0.15),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          a.tipo.replaceAll('_', ' '),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: color,
                                          ),
                                        ),
                                      ),
                                      if (a.corrigeA != null) ...[
                                        const SizedBox(width: 6),
                                        const Icon(Icons.edit_note, size: 14, color: ColoresApp.tintaSuave),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${a.fecha}${a.hora != null ? " · ${a.hora}" : ""} — ${a.zona ?? ""}',
                                    style: const TextStyle(fontSize: 11, color: ColoresApp.tintaSuave),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    a.textoGenerado ?? '',
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13, height: 1.4),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
