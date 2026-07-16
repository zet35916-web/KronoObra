// lib/pantallas/configuracion/configuracion_screen.dart
import 'package:flutter/material.dart';
import '../../servicios/api_service.dart';
import '../../tema/tema_app.dart';
import 'auth_service.dart';
import 'login_screen.dart';
import 'pin_screen.dart';
import 'pin_service.dart';
import 'respaldo_service.dart';

class ConfiguracionScreen extends StatefulWidget {
  const ConfiguracionScreen({super.key});

  @override
  State<ConfiguracionScreen> createState() => _ConfiguracionScreenState();
}

class _ConfiguracionScreenState extends State<ConfiguracionScreen> {
  bool _cargando = true;
  bool _sesionIniciada = false;
  String? _correoSesion;
  bool _bloqueoActivo = false;
  DateTime? _ultimoGuardadoEn;
  bool _procesandoRespaldo = false;

  @override
  void initState() {
    super.initState();
    _cargarTodo();
  }

  Future<void> _cargarTodo() async {
    setState(() => _cargando = true);
    final sesion = await AuthService.hayTokenGuardado();
    final correo = sesion ? await AuthService.obtenerCorreoSesion() : null;
    final bloqueo = await PinService.hayBloqueoActivo();
    final ultimoGuardado = await RespaldoService.obtenerUltimoGuardadoEn();

    setState(() {
      _sesionIniciada = sesion;
      _correoSesion = correo;
      _bloqueoActivo = bloqueo;
      _ultimoGuardadoEn = ultimoGuardado;
      _cargando = false;
    });
  }

  Future<void> _irALogin() async {
    final resultado = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const LoginScreen()));
    if (resultado == true) _cargarTodo();
  }

  Future<void> _cerrarSesion() async {
    await AuthService.cerrarSesion();
    _mostrarMensaje('Sesión cerrada');
    _cargarTodo();
  }

  Future<void> _accionRespaldo(String tipo) async {
    setState(() => _procesandoRespaldo = true);
    try {
      switch (tipo) {
        case 'guardar':
          await RespaldoService.guardarRespaldo();
          _mostrarMensaje('Respaldo guardado en el servidor');
          break;
        case 'restaurar':
          await RespaldoService.restaurarUltimoRespaldo();
          _mostrarMensaje('Datos restaurados desde el último respaldo');
          break;
        case 'deshacer':
          await RespaldoService.deshacerUltimoGuardado();
          _mostrarMensaje('Se restauró la versión anterior del respaldo');
          break;
      }
    } on ApiException catch (e) {
      _mostrarMensaje(e.mensaje);
    } catch (_) {
      _mostrarMensaje('No se pudo conectar. Revisa tu internet.');
    } finally {
      if (mounted) setState(() => _procesandoRespaldo = false);
      _cargarTodo();
    }
  }

  Future<void> _alternarBloqueo(bool activar) async {
    if (activar) {
      final resultado = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => const PinScreen(modo: ModoPantallaPin.configurar),
        ),
      );
      if (resultado == true) {
        _mostrarMensaje('PIN configurado — bloqueo de app activado');
        _cargarTodo();
      }
    } else {
      await PinService.desactivarBloqueoLocal();
      _mostrarMensaje('Bloqueo de app desactivado');
      _cargarTodo();
    }
  }

  void _mostrarMensaje(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(texto), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Configuración')),
      body: SafeArea(
        child: _cargando
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Cuenta (opcional)',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: ColoresApp.tintaSuave,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: _sesionIniciada
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Sesión iniciada como ${_correoSesion ?? '—'}',
                                  style: const TextStyle(
                                    color: ColoresApp.tinta,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton(
                                  onPressed: _cerrarSesion,
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16.0,
                                      horizontal: 24.0,
                                    ),
                                  ),
                                  child: const Text('Cerrar sesión'),
                                ),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'No has iniciado sesión. La app funciona igual sin '
                                  'cuenta — solo la necesitas si quieres respaldar en la nube.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: ColoresApp.tintaSuave,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                ElevatedButton(
                                  onPressed: _irALogin,
                                  child: const Text('Iniciar sesión'),
                                ),
                              ],
                            ),
                    ),
                  ),

                  const SizedBox(height: 20),
                  const Text(
                    'Respaldo',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: ColoresApp.tintaSuave,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: _sesionIniciada
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (_ultimoGuardadoEn != null)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Text(
                                      'Último guardado: ${_ultimoGuardadoEn!.toLocal()}'
                                          .split('.')
                                          .first,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: ColoresApp.tintaSuave,
                                      ),
                                    ),
                                  ),
                                OutlinedButton(
                                  onPressed: _procesandoRespaldo
                                      ? null
                                      : () => _accionRespaldo('guardar'),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16.0,
                                      horizontal: 24.0,
                                    ),
                                  ),
                                  child: const Text('Guardar respaldo ahora'),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton(
                                  onPressed: _procesandoRespaldo
                                      ? null
                                      : () => _accionRespaldo('restaurar'),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16.0,
                                      horizontal: 24.0,
                                    ),
                                  ),
                                  child: const Text(
                                    'Restaurar último respaldo',
                                  ),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton(
                                  onPressed: _procesandoRespaldo
                                      ? null
                                      : () => _accionRespaldo('deshacer'),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16.0,
                                      horizontal: 24.0,
                                    ),
                                  ),
                                  child: const Text('Deshacer último guardado'),
                                ),
                                if (_procesandoRespaldo) ...[
                                  const SizedBox(height: 10),
                                  const Center(
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                ],
                              ],
                            )
                          : const Text(
                              'Inicia sesión para habilitar el respaldo en la nube.',
                              style: TextStyle(
                                fontSize: 12,
                                color: ColoresApp.tintaSuave,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 20),
                  const Text(
                    'Seguridad',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: ColoresApp.tintaSuave,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: const [
                                Text(
                                  'Bloqueo de app',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'PIN/biometría del sistema, no depende de la sesión',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: ColoresApp.tintaSuave,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _bloqueoActivo,
                            onChanged: _alternarBloqueo,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
