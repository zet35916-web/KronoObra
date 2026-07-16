// lib/pantallas/configuracion/auth_service.dart
import '../../servicios/api_service.dart';

/// Capa fina sobre ApiService — solo traduce los nombres al catálogo
/// de Funciones_Por_Pantalla.md y expone el correo de la sesión activa
/// (que ApiService no guarda localmente por su cuenta).
class AuthService {
  static Future<bool> hayTokenGuardado() => ApiService.haySesionIniciada();

  static Future<void> crearCuenta({
    required String email,
    required String password,
    String? nombre,
  }) {
    return ApiService.crearCuenta(email: email, password: password, nombre: nombre);
  }

  static Future<void> iniciarSesion({
    required String email,
    required String password,
  }) {
    return ApiService.iniciarSesion(email: email, password: password);
  }

  static Future<void> refrescarSesionSiHayInternet() =>
      ApiService.refrescarSesionSiHayInternet();

  /// NO llama al backend (no existe /auth/logout, decisión de diseño
  /// documentada) — solo borra el token local.
  static Future<void> cerrarSesion() => ApiService.cerrarSesion();

  /// Correo de la sesión activa, para "Sesión iniciada como...".
  /// Si falla (sin internet, token vencido), no rompe la UI: null.
  static Future<String?> obtenerCorreoSesion() async {
    try {
      final perfil = await ApiService.obtenerPerfil();
      return perfil['email'] as String?;
    } catch (_) {
      return null;
    }
  }
}