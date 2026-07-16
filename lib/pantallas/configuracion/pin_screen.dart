// lib/pantallas/configuracion/pin_screen.dart
import 'package:flutter/material.dart';
import '../../tema/tema_app.dart';
import 'pin_service.dart';

enum ModoPantallaPin { configurar, verificar }

class PinScreen extends StatefulWidget {
  final ModoPantallaPin modo;

  const PinScreen({super.key, required this.modo});

  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  String _pinBorrador = '';
  String _primerIntento = '';
  bool _confirmando = false;
  bool _errorVerificacion = false;
  bool _biometriaDisponible = false;

  @override
  void initState() {
    super.initState();
    if (widget.modo == ModoPantallaPin.verificar) _revisarBiometria();
  }

  Future<void> _revisarBiometria() async {
    final disponible = await PinService.verificarBiometriaDisponible();
    if (mounted) setState(() => _biometriaDisponible = disponible);
  }

  Future<void> _intentarBiometria() async {
    final ok = await PinService.autenticarConBiometria();
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  void _tocarTecla(String digito) {
    if (_pinBorrador.length >= 4) return;
    setState(() {
      _errorVerificacion = false;
      _pinBorrador += digito;
    });
    if (_pinBorrador.length == 4) _procesarPinCompleto();
  }

  void _borrarTecla() {
    if (_pinBorrador.isEmpty) return;
    setState(() => _pinBorrador = _pinBorrador.substring(0, _pinBorrador.length - 1));
  }

  Future<void> _procesarPinCompleto() async {
    if (widget.modo == ModoPantallaPin.verificar) {
      final valido = await PinService.verificarPin(_pinBorrador);
      if (valido) {
        if (mounted) Navigator.of(context).pop(true);
      } else {
        setState(() {
          _errorVerificacion = true;
          _pinBorrador = '';
        });
      }
      return;
    }

    // Modo configurar: primero se pide el PIN, luego se confirma
    if (!_confirmando) {
      setState(() {
        _primerIntento = _pinBorrador;
        _pinBorrador = '';
        _confirmando = true;
      });
    } else {
      if (_pinBorrador == _primerIntento) {
        await PinService.configurarPin(_pinBorrador);
        if (mounted) Navigator.of(context).pop(true);
      } else {
        setState(() {
          _pinBorrador = '';
          _primerIntento = '';
          _confirmando = false;
          _errorVerificacion = true;
        });
      }
    }
  }

  String get _titulo {
    if (widget.modo == ModoPantallaPin.verificar) return 'Ingresa tu PIN';
    return _confirmando ? 'Confirma tu PIN' : 'Crea un PIN de 4 dígitos';
  }

  String get _subtitulo {
    if (widget.modo == ModoPantallaPin.verificar) {
      return _errorVerificacion ? 'PIN incorrecto, intenta de nuevo' : 'Se pide cada vez que abres la app';
    }
    if (_errorVerificacion) return 'Los PIN no coinciden, intenta de nuevo';
    return _confirmando ? 'Vuelve a escribirlo para confirmar' : 'Se pedirá cada vez que abras la app';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bloqueo de app')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            children: [
              const SizedBox(height: 20),
              Text(_titulo,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ColoresApp.tinta)),
              const SizedBox(height: 6),
              Text(
                _subtitulo,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: _errorVerificacion ? ColoresApp.sello : ColoresApp.tintaSuave,
                ),
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (i) {
                  final lleno = i < _pinBorrador.length;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: lleno ? ColoresApp.naranja : Colors.transparent,
                      border: Border.all(color: ColoresApp.linea, width: 1.5),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 32),
              Expanded(
                child: GridView.count(
                  crossAxisCount: 3,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.4,
                  children: [
                    for (final n in ['1', '2', '3', '4', '5', '6', '7', '8', '9'])
                      _TeclaPin(texto: n, onTap: () => _tocarTecla(n)),
                    if (widget.modo == ModoPantallaPin.verificar && _biometriaDisponible)
                      _TeclaPin(icono: Icons.fingerprint, onTap: _intentarBiometria)
                    else
                      const SizedBox.shrink(),
                    _TeclaPin(texto: '0', onTap: () => _tocarTecla('0')),
                    _TeclaPin(icono: Icons.backspace_outlined, onTap: _borrarTecla),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeclaPin extends StatelessWidget {
  final String? texto;
  final IconData? icono;
  final VoidCallback onTap;

  const _TeclaPin({this.texto, this.icono, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ColoresApp.papelAlto,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: ColoresApp.linea),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Center(
          child: texto != null
              ? Text(texto!, style: const TextStyle(fontSize: 20, color: ColoresApp.tinta))
              : Icon(icono, color: ColoresApp.tinta),
        ),
      ),
    );
  }
}