import 'package:flutter/material.dart';
import '../../db/modelos.dart';
import '../../tema/tema_app.dart';
import '../../utilidades/iconos.dart';
import 'catalogo_service.dart';

class CatalogoGlobalTab extends StatefulWidget {
  final String obraId;
  final VoidCallback? alAfiliarMaterial;

  const CatalogoGlobalTab({super.key, required this.obraId, this.alAfiliarMaterial});

  @override
  State<CatalogoGlobalTab> createState() => _CatalogoGlobalTabState();
}

class _CatalogoGlobalTabState extends State<CatalogoGlobalTab> {
  final _controladorBusqueda = TextEditingController();
  List<MaterialModel> _materiales = [];
  Set<String> _idsAfiliados = {};
  Map<String, Categoria> _categoriasPorId = {};
  bool _cargando = true;

  final _controladorNombre = TextEditingController();
  final _controladorUnidad = TextEditingController();
  final _controladorPrecio = TextEditingController();
  String? _categoriaSeleccionadaNuevoMaterial;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    final materiales = await CatalogoService.listarCatalogo(
      filtroTexto: _controladorBusqueda.text,
    );
    final afiliados = await CatalogoService.idsMaterialesAfiliados(widget.obraId);
    final categorias = await CatalogoService.listarCategorias();
    if (!mounted) return;
    setState(() {
      _materiales = materiales;
      _idsAfiliados = afiliados;
      _categoriasPorId = {for (final c in categorias) c.id: c};
      _cargando = false;
    });
  }

  Future<void> _afiliar(MaterialModel m) async {
    await CatalogoService.afiliarMaterialAObra(widget.obraId, m.id);
    await _cargar();
    widget.alAfiliarMaterial?.call();
    _mensaje('Material añadido a la obra');
  }

  Future<void> _editarPrecio(MaterialModel m) async {
    final controlador = TextEditingController(text: (m.precioUnitario ?? 0).toString());
    final nuevoPrecio = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Precio de ${m.nombre}'),
        content: TextField(
          controller: controlador,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            prefixText: 'S/ ',
            helperText: 'Puede ser 0 si ya tienes esta herramienta/material',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () {
              final valor = double.tryParse(controlador.text.replaceAll(',', '.'));
              Navigator.pop(ctx, valor);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (nuevoPrecio == null || nuevoPrecio < 0) return;
    await CatalogoService.editarPrecioMaterial(m.id, nuevoPrecio);
    await _cargar();
    _mensaje('Precio actualizado — se refleja en el catálogo global y en todas las obras');
  }

  Future<void> _crearMaterial() async {
    final nombre = _controladorNombre.text.trim();
    if (nombre.isEmpty) {
      _mensaje('Ponle un nombre al material');
      return;
    }
    await CatalogoService.crearMaterial(
      nombre: nombre,
      unidad: _controladorUnidad.text.trim().isEmpty ? null : _controladorUnidad.text.trim(),
      precio: double.tryParse(_controladorPrecio.text.replaceAll(',', '.')),
      categoriaId: _categoriaSeleccionadaNuevoMaterial,
    );
    _controladorNombre.clear();
    _controladorUnidad.clear();
    _controladorPrecio.clear();
    setState(() => _categoriaSeleccionadaNuevoMaterial = null);
    await _cargar();
    _mensaje('Material creado en el catálogo');
  }

  void _mensaje(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        TextField(
          controller: _controladorBusqueda,
          decoration: const InputDecoration(
            hintText: 'Buscar en el catálogo global...',
            prefixIcon: Icon(Icons.search, size: 20),
          ),
          onChanged: (_) => _cargar(),
        ),
        const SizedBox(height: 10),

        if (_cargando)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 30),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_materiales.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text('Sin resultados para tu búsqueda.',
                  style: TextStyle(color: ColoresApp.tintaSuave)),
            ),
          )
        else
          ..._materiales.map((m) {
            final categoria = _categoriasPorId[m.categoriaId];
            final afiliado = _idsAfiliados.contains(m.id);
            return Card(
              child: ListTile(
                dense: true,
                leading: Container(
                  width: 30, height: 30,
                  decoration: BoxDecoration(
                    color: ColoresApp.papel,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(obtenerIconoCategoria(categoria?.icono),
                      size: 15, color: ColoresApp.tinta),
                ),
                title: Text(m.nombre, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                subtitle: Row(
                  children: [
                    Text('S/ ${(m.precioUnitario ?? 0).toStringAsFixed(2)}/${m.unidad ?? "u."}',
                        style: const TextStyle(fontSize: 11, color: ColoresApp.tintaSuave)),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => _editarPrecio(m),
                      child: const Text('editar',
                          style: TextStyle(fontSize: 11, color: ColoresApp.naranja,
                              decoration: TextDecoration.underline)),
                    ),
                  ],
                ),
                trailing: afiliado
                    ? const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle, size: 14, color: ColoresApp.verdeOk),
                          SizedBox(width: 4),
                          Text('en esta obra',
                              style: TextStyle(fontSize: 11, color: ColoresApp.verdeOk, fontWeight: FontWeight.w600)),
                        ],
                      )
                    : TextButton(
                        onPressed: () => _afiliar(m),
                        child: const Text('Añadir', style: TextStyle(fontSize: 12)),
                      ),
              ),
            );
          }),

        const SizedBox(height: 18),
        const Text('Crear material nuevo',
            style: TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.tintaSuave)),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                TextField(
                  controller: _controladorNombre,
                  decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej: Tubería PVC 4"'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _controladorUnidad,
                  decoration: const InputDecoration(labelText: 'Unidad', hintText: 'Ej: unidad, bolsa, kg'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _controladorPrecio,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Precio de referencia (S/)', hintText: '0.00'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _categoriaSeleccionadaNuevoMaterial,
                  decoration: const InputDecoration(labelText: 'Categoría'),
                  items: _categoriasPorId.values
                      .map((c) => DropdownMenuItem(value: c.id, child: Text(c.nombre)))
                      .toList(),
                  onChanged: (v) => setState(() => _categoriaSeleccionadaNuevoMaterial = v),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(onPressed: _crearMaterial, child: const Text('Crear material')),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
