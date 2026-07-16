// lib/pantallas/configuracion/login_screen.dart
import 'package:flutter/material.dart';
import '../../servicios/api_service.dart';
import '../../tema/tema_app.dart';
import 'auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String _modo = 'login'; // login | registro
  bool _enviando = false;

  final _controladorEmail = TextEditingController();
  final _controladorNombre = TextEditingController();
  final _controladorPassword = TextEditingController();

  @override
  void dispose() {
    _controladorEmail.dispose();
    _controladorNombre.dispose();
    _controladorPassword.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final email = _controladorEmail.text.trim();
    final pass = _controladorPassword.text;

    if (email.isEmpty || pass.isEmpty) {
      _mostrarMensaje('Completa correo y contraseña');
      return;
    }
    if (_modo == 'registro' && pass.length < 8) {
      _mostrarMensaje('La contraseña debe tener al menos 8 caracteres');
      return;
    }

    setState(() => _enviando = true);
    try {
      if (_modo == 'registro') {
        await AuthService.crearCuenta(
          email: email,
          password: pass,
          nombre: _controladorNombre.text.trim().isEmpty ? null : _controladorNombre.text.trim(),
        );
        if (mounted) _mostrarMensaje('Cuenta creada, sesión iniciada');
      } else {
        await AuthService.iniciarSesion(email: email, password: pass);
        if (mounted) _mostrarMensaje('Sesión iniciada');
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      _mostrarMensaje(e.mensaje);
    } catch (_) {
      _mostrarMensaje('No se pudo conectar. Revisa tu internet.');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  void _mostrarMensaje(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(texto), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final esRegistro = _modo == 'registro';

    return Scaffold(
      appBar: AppBar(title: const Text('Cuenta')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Center(
              child: Column(
                children: [
                  Icon(Icons.edit_note, size: 42, color: ColoresApp.naranja),
                  SizedBox(height: 6),
                  Text('Cuaderno de Obra',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ColoresApp.tinta)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: _PestanaAuth(
                    texto: 'Iniciar sesión',
                    activa: !esRegistro,
                    onTap: () => setState(() => _modo = 'login'),
                  ),
                ),
                Expanded(
                  child: _PestanaAuth(
                    texto: 'Crear cuenta',
                    activa: esRegistro,
                    onTap: () => setState(() => _modo = 'registro'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _controladorEmail,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Correo',
                hintText: 'tucorreo@ejemplo.com',
              ),
            ),
            if (esRegistro) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _controladorNombre,
                decoration: const InputDecoration(
                  labelText: 'Nombre (opcional)',
                  hintText: 'Tu nombre',
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _controladorPassword,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Contraseña',
                hintText: esRegistro ? 'Mínimo 8 caracteres' : '••••••••',
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _enviando ? null : _enviar,
                child: _enviando
                    ? const SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(esRegistro ? 'Crear cuenta' : 'Iniciar sesión'),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Esto es opcional — la app funciona completa sin cuenta.\n'
              'Solo la necesitas para respaldar tus datos en la nube.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: ColoresApp.tintaSuave),
            ),
          ],
        ),
      ),
    );
  }
}

class _PestanaAuth extends StatelessWidget {
  final String texto;
  final bool activa;
  final VoidCallback onTap;

  const _PestanaAuth({required this.texto, required this.activa, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: activa ? ColoresApp.naranja : ColoresApp.linea,
              width: 2,
            ),
          ),
        ),
        child: Text(
          texto,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: activa ? ColoresApp.naranja : ColoresApp.tintaSuave,
          ),
        ),
      ),
    );
  }
}