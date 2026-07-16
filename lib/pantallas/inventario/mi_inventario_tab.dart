import 'package:flutter/material.dart';
import '../../db/modelos.dart';
import '../../tema/tema_app.dart';
import '../../utilidades/iconos.dart';
import 'inventario_service.dart';
import 'catalogo_service.dart';

class MiInventarioTab extends StatefulWidget {
  final String obraId;
  const MiInventarioTab({super.key, required this.obraId});

  @override
  State<MiInventarioTab> createState() => MiInventarioTabState();
}

class MiInventarioTabState extends State<MiInventarioTab> {
  List<MaterialConStock> _materiales = [];
  Map<String, Categoria> _categoriasPorId = {};
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    recargar();
  }

  Future<void> recargar() async {
    setState(() => _cargando = true);
    final materiales = await InventarioService.listarMaterialesDeObra(widget.obraId);
    final categorias = await CatalogoService.listarCategorias();
    if (!mounted) return;
    setState(() {
      _materiales = materiales;
      _categoriasPorId = {for (final c in categorias) c.id: c};
      _cargando = false;
    });
  }

  Future<void> _abrirMovimiento(MaterialConStock material, String tipo) async {
    final controladorCantidad = TextEditingController();
    String motivo = tipo == 'entrada' ? 'reabastecimiento' : 'consumo_obra';

    final opcionesMotivo = tipo == 'entrada'
        ? const {
            'reabastecimiento': 'Reabastecimiento',
            'hallazgo': 'Hallazgo (reapareció)',
            'ajuste_inventario': 'Ajuste de inventario',
          }
        : const {
            'consumo_obra': 'Consumo de obra',
            'perdida': 'Pérdida',
            'ajuste_inventario': 'Ajuste de inventario',
          };

    final confirmado = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ColoresApp.papelAlto,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) => Padding(
            padding: EdgeInsets.only(
              left: 18, right: 18, top: 18,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${tipo == 'entrada' ? 'Entrada' : 'Salida'} de ${material.nombre}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: controladorCantidad,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: 'Cantidad (${material.unidad ?? "u."})'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: motivo,
                  decoration: const InputDecoration(labelText: 'Motivo'),
                  items: opcionesMotivo.entries
                      .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                      .toList(),
                  onChanged: (v) => setModalState(() => motivo = v ?? motivo),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Guardar'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirmado != true) return;
    final cantidad = double.tryParse(controladorCantidad.text.replaceAll(',', '.'));
    if (cantidad == null || cantidad <= 0) {
      _mensaje('Ingresa una cantidad válida');
      return;
    }

    await InventarioService.registrarMovimiento(
      materialId: material.id,
      obraId: widget.obraId,
      tipo: tipo,
      cantidad: cantidad,
      motivo: motivo,
      fecha: DateTime.now().toIso8601String().substring(0, 10),
    );
    await recargar();
    _mensaje('Movimiento registrado');
  }

  void _mensaje(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const Center(child: CircularProgressIndicator());

    if (_materiales.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Aún no afilias materiales a esta obra.\nVe a "Catálogo global" para agregar.',
            textAlign: TextAlign.center,
            style: TextStyle(color: ColoresApp.tintaSuave),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: recargar,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        itemCount: _materiales.length,
        itemBuilder: (context, i) {
          final m = _materiales[i];
          final categoria = _categoriasPorId[m.categoriaId];
          final bajo = m.stockBajo;

          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34, height: 34,
                        decoration: BoxDecoration(
                          color: ColoresApp.papel,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(obtenerIconoCategoria(categoria?.icono),
                            size: 18, color: ColoresApp.tinta),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.nombre,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                            Text('S/ ${(m.precioUnitario ?? 0).toStringAsFixed(2)} / ${m.unidad ?? "u."}',
                                style: const TextStyle(fontSize: 11.5, color: ColoresApp.tintaSuave)),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            m.stockActual.toStringAsFixed(m.stockActual % 1 == 0 ? 0 : 1),
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: bajo ? ColoresApp.sello : ColoresApp.verdeOk,
                            ),
                          ),
                          Text(m.unidad ?? '',
                              style: const TextStyle(fontSize: 10, color: ColoresApp.tintaSuave)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _abrirMovimiento(m, 'entrada'),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Entrada', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _abrirMovimiento(m, 'salida'),
                          icon: const Icon(Icons.remove, size: 16),
                          label: const Text('Salida', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
