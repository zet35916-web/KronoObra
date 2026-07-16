import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Excepción propia, para poder mostrar el mensaje del backend
/// directamente en la UI sin parsear el error dos veces.
class ApiException implements Exception {
  final int statusCode;
  final String mensaje;
  ApiException(this.statusCode, this.mensaje);

  @override
  String toString() => mensaje;
}

class ApiService {
  static const String _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://apigeneral-ehtt.onrender.com',
  );

  static const _storage = FlutterSecureStorage();
  static const _claveToken = 'token_sesion';

  // ============================================================
  // Utilidades internas
  // ============================================================

  static Future<String?> _obtenerToken() => _storage.read(key: _claveToken);

  static Future<Map<String, String>> _headers({bool conToken = true}) async {
    final headers = {'Content-Type': 'application/json'};
    if (conToken) {
      final token = await _obtenerToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  /// Traduce cualquier respuesta no-2xx a ApiException con el mensaje
  /// que ya viene del backend ({ "error": "..." }), según el contrato.
  static Map<String, dynamic> _decodificarORevisar(http.Response resp) {
    final cuerpo = resp.body.isNotEmpty ? jsonDecode(resp.body) : {};
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return cuerpo as Map<String, dynamic>;
    }
    final mensaje = (cuerpo is Map && cuerpo['error'] != null)
        ? cuerpo['error'] as String
        : 'Error inesperado';
    throw ApiException(resp.statusCode, mensaje);
  }

  // ============================================================
  // Módulo de Autenticación (/auth/*)
  // ============================================================

  static Future<bool> haySesionIniciada() async => (await _obtenerToken()) != null;

  /// POST /auth/register
  static Future<Map<String, dynamic>> crearCuenta({
    required String email,
    required String password,
    String? nombre,
  }) async {
    final resp = await http.post(
      Uri.parse('$_baseUrl/auth/register'),
      headers: await _headers(conToken: false),
      body: jsonEncode({'email': email, 'password': password, 'nombre': nombre}),
    );
    final datos = _decodificarORevisar(resp);
    await _storage.write(key: _claveToken, value: datos['token']);
    return datos;
  }

  /// POST /auth/login
  static Future<Map<String, dynamic>> iniciarSesion({
    required String email,
    required String password,
  }) async {
    final resp = await http.post(
      Uri.parse('$_baseUrl/auth/login'),
      headers: await _headers(conToken: false),
      body: jsonEncode({'email': email, 'password': password}),
    );
    final datos = _decodificarORevisar(resp);
    await _storage.write(key: _claveToken, value: datos['token']);
    return datos;
  }

  /// POST /auth/refresh — pensado para llamarse en segundo plano,
  /// sin bloquear la UI ni molestar al usuario si falla (solo
  /// significa que se re-loguea la próxima vez que haga falta).
  static Future<void> refrescarSesionSiHayInternet() async {
    final token = await _obtenerToken();
    if (token == null) return;
    try {
      final resp = await http.post(
        Uri.parse('$_baseUrl/auth/refresh'),
        headers: await _headers(),
      );
      if (resp.statusCode == 200) {
        final datos = jsonDecode(resp.body);
        await _storage.write(key: _claveToken, value: datos['token']);
      }
    } catch (_) {
      // sin internet o backend caído: no hace nada, se reintenta después
    }
  }

  /// GET /auth/me
  static Future<Map<String, dynamic>> obtenerPerfil() async {
    final resp = await http.get(
      Uri.parse('$_baseUrl/auth/me'),
      headers: await _headers(),
    );
    return _decodificarORevisar(resp);
  }

  /// Cerrar sesión NO llama al backend (no existe /auth/logout,
  /// es decisión de diseño) — solo se borra el token local.
  static Future<void> cerrarSesion() async {
    await _storage.delete(key: _claveToken);
  }

  // ============================================================
  // Módulo de Respaldo (/sync/*)
  // ============================================================

  /// POST /sync/guardar
  static Future<DateTime> guardarRespaldo(Map<String, dynamic> contenido) async {
    final resp = await http.post(
      Uri.parse('$_baseUrl/sync/guardar'),
      headers: await _headers(),
      body: jsonEncode({'contenido': contenido}),
    );
    final datos = _decodificarORevisar(resp);
    return DateTime.parse(datos['guardado_en']);
  }

  /// GET /sync/actual
  static Future<Map<String, dynamic>> obtenerRespaldoActual() async {
    final resp = await http.get(
      Uri.parse('$_baseUrl/sync/actual'),
      headers: await _headers(),
    );
    final datos = _decodificarORevisar(resp);
    return datos['contenido'] as Map<String, dynamic>;
  }

  /// GET /sync/anterior — según el contrato, "restaurar" no es un
  /// endpoint propio: se lee esto y se reenvía con guardarRespaldo().
  static Future<Map<String, dynamic>> obtenerRespaldoAnterior() async {
    final resp = await http.get(
      Uri.parse('$_baseUrl/sync/anterior'),
      headers: await _headers(),
    );
    final datos = _decodificarORevisar(resp);
    return datos['contenido'] as Map<String, dynamic>;
  }

  static Future<void> deshacerUltimoGuardado() async {
    final anterior = await obtenerRespaldoAnterior();
    await guardarRespaldo(anterior);
  }

  static Future<bool> backendDisponible() async {
    try {
      final resp = await http.get(Uri.parse('$_baseUrl/health'));
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}