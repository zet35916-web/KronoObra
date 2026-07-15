import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../../db/modelos.dart';
import '../../tema/tema_app.dart';
import 'obras_service.dart';

class ObrasScreen extends StatefulWidget {
  /// Se llama cada vez que el usuario elige una obra activa, para que
  /// el cascarón de navegación (main.dart) pueda refrescar las demás
  /// pestañas si hace falta.
  final void Function(Obra obra) onObraSeleccionada;

  const ObrasScreen({super.key, required this.onObraSeleccionada});

  @override
  State<ObrasScreen> createState() => _ObrasScreenState();
}

class _ObrasScreenState extends State<ObrasScreen> {
  List<Obra> _obras = [];
  String? _obraActivaId;
  bool _cargando = true;

  final _controladorNombre = TextEditingController();
  final _controladorUbicacion = TextEditingController();

  @override
  void initState() {
    super.initState();
    _cargarTodo();
  }

  Future<void> _cargarTodo() async {
    setState(() => _cargando = true);
    final obras = await ObrasService.listarObras();
    final activaId = await ObrasService.obtenerObraActivaId();
    setState(() {
      _obras = obras;
      _obraActivaId = activaId;
      _cargando = false;
    });
  }

  Future<void> _seleccionarObra(Obra obra) async {
    await ObrasService.establecerObraActiva(obra.id);
    setState(() => _obraActivaId = obra.id);
    widget.onObraSeleccionada(obra);
  }

  Future<void> _crearObra() async {
    final nombre = _controladorNombre.text.trim();
    if (nombre.isEmpty) {
      _mostrarMensaje('Ponle un nombre a la obra');
      return;
    }
    final nueva = await ObrasService.crearObra(
      nombre: nombre,
      ubicacion: _controladorUbicacion.text.trim().isEmpty
          ? null
          : _controladorUbicacion.text.trim(),
    );
    _controladorNombre.clear();
    _controladorUbicacion.clear();
    await _cargarTodo();
    await _seleccionarObra(nueva);
    if (mounted) _mostrarMensaje('Obra creada');
  }

  Future<void> _cambiarFoto(Obra obra) async {
    final picker = ImagePicker();
    final XFile? archivo = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 70, // comprime al elegir, evita fotos pesadas
      maxWidth: 1000,
    );
    if (archivo == null) return;

    final dir = await getApplicationDocumentsDirectory();
    final nombreArchivo = 'obra_${obra.id}${p.extension(archivo.path)}';
    final rutaFinal = p.join(dir.path, nombreArchivo);
    await File(archivo.path).copy(rutaFinal);

    await ObrasService.actualizarFotoObra(obra.id, rutaFinal);
    await _cargarTodo();
    if (mounted) _mostrarMensaje('Foto de portada actualizada');
  }

  void _mostrarMensaje(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(texto), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const Center(child: CircularProgressIndicator());

    return RefreshIndicator(
      onRefresh: _cargarTodo,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Text(
              '${_obras.length} obra${_obras.length == 1 ? '' : 's'} registrada${_obras.length == 1 ? '' : 's'}',
              style: const TextStyle(color: ColoresApp.tintaSuave, fontSize: 12),
            ),
          ),
          const SizedBox(height: 12),

          if (_obras.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(
                child: Text(
                  'Aún no tienes obras.\nCrea la primera abajo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: ColoresApp.tintaSuave),
                ),
              ),
            ),

          for (final obra in _obras) _TarjetaObra(
            obra: obra,
            activa: obra.id == _obraActivaId,
            onSeleccionar: () => _seleccionarObra(obra),
            onCambiarFoto: () => _cambiarFoto(obra),
          ),

          const SizedBox(height: 8),
          const Text('Nueva obra',
              style: TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.tintaSuave)),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  TextField(
                    controller: _controladorNombre,
                    decoration: const InputDecoration(
                      labelText: 'Nombre de la obra',
                      hintText: 'Ej: Casa Familia Pérez',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _controladorUbicacion,
                    decoration: const InputDecoration(
                      labelText: 'Ubicación (opcional)',
                      hintText: 'Ej: Sicuani',
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _crearObra,
                      child: const Text('Crear obra'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaObra extends StatelessWidget {
  final Obra obra;
  final bool activa;
  final VoidCallback onSeleccionar;
  final VoidCallback onCambiarFoto;

  const _TarjetaObra({
    required this.obra,
    required this.activa,
    required this.onSeleccionar,
    required this.onCambiarFoto,
  });

  @override
  Widget build(BuildContext context) {
    final conFoto = obra.fotoPath != null && File(obra.fotoPath!).existsSync();

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: activa ? ColoresApp.naranja : ColoresApp.linea,
          width: activa ? 1.5 : 1,
        ),
      ),
      child: Container(
        decoration: conFoto
            ? BoxDecoration(
                image: DecorationImage(
                  image: FileImage(File(obra.fotoPath!)),
                  fit: BoxFit.cover,
                  colorFilter: ColorFilter.mode(
                    Colors.black.withOpacity(0.35),
                    BlendMode.darken,
                  ),
                ),
              )
            : null,
        child: InkWell(
          onTap: onSeleccionar,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            obra.nombre,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: conFoto ? Colors.white : ColoresApp.tinta,
                            ),
                          ),
                          Text(
                            obra.ubicacion ?? 'sin ubicación',
                            style: TextStyle(
                              fontSize: 12,
                              color: conFoto ? Colors.white70 : ColoresApp.tintaSuave,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (activa)
                      Row(
                        children: [
                          Icon(Icons.check_circle,
                              size: 14,
                              color: conFoto ? Colors.white : ColoresApp.verdeOk),
                          const SizedBox(width: 4),
                          Text('activa',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: conFoto ? Colors.white : ColoresApp.verdeOk)),
                        ],
                      )
                    else
                      Text('elegir ›',
                          style: TextStyle(
                              fontSize: 12,
                              color: conFoto ? Colors.white70 : ColoresApp.tintaSuave)),
                  ],
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: onCambiarFoto,
                    icon: Icon(Icons.camera_alt,
                        size: 15, color: conFoto ? Colors.white : ColoresApp.tinta),
                    label: Text(
                      conFoto ? 'Cambiar foto' : 'Agregar foto',
                      style: TextStyle(
                          fontSize: 11, color: conFoto ? Colors.white : ColoresApp.tinta),
                    ),
                    style: TextButton.styleFrom(
                      backgroundColor: conFoto
                          ? Colors.black.withOpacity(0.3)
                          : ColoresApp.papel,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}