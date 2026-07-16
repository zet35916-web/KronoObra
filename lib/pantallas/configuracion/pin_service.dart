// lib/pantallas/configuracion/pin_service.dart
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// 100% offline, independiente de tener sesión iniciada — protege
/// contra acceso casual al dispositivo desbloqueado, no sustituye
/// cifrado ni protección forense.
class PinService {
  static const _storage = FlutterSecureStorage();
  static const _claveHashPin = 'pin_hash';
  static const _claveBloqueoActivo = 'bloqueo_local_activo';

  static String _hashear(String pin) => sha256.convert(utf8.encode(pin)).toString();

  /// Guarda el HASH del PIN (nunca el PIN en texto plano) y activa
  /// el bloqueo.
  static Future<void> configurarPin(String pin) async {
    await _storage.write(key: _claveHashPin, value: _hashear(pin));
    await _storage.write(key: _claveBloqueoActivo, value: 'true');
  }

  /// Compara contra el hash guardado, al abrir la app.
  static Future<bool> verificarPin(String pin) async {
    final hashGuardado = await _storage.read(key: _claveHashPin);
    if (hashGuardado == null) return false;
    return hashGuardado == _hashear(pin);
  }

  /// Borra el PIN guardado y desactiva el bloqueo.
  static Future<void> desactivarBloqueoLocal() async {
    await _storage.delete(key: _claveHashPin);
    await _storage.delete(key: _claveBloqueoActivo);
  }

  static Future<bool> hayBloqueoActivo() async {
    final valor = await _storage.read(key: _claveBloqueoActivo);
    return valor == 'true';
  }

  /// Consulta local_auth si el dispositivo soporta huella/Face ID
  /// como alternativa al PIN.
  static Future<bool> verificarBiometriaDisponible() async {
    try {
      final auth = LocalAuthentication();
      return await auth.isDeviceSupported() && await auth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  /// Dispara el prompt biométrico nativo como alternativa al teclado,
  /// dentro de la pantalla de PIN.
  static Future<bool> autenticarConBiometria() async {
    try {
      final auth = LocalAuthentication();
      return await auth.authenticate(
        localizedReason: 'Desbloquea Cuaderno de Obra',
        options: const AuthenticationOptions(biometricOnly: true),
      );
    } catch (_) {
      return false;
    }
  }
}