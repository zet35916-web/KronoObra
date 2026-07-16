// lib/main.dart
import 'package:flutter/material.dart';
import 'tema/tema_app.dart';
import 'db/modelos.dart';
import 'pantallas/obras/obras_screen.dart';
import 'pantallas/obras/obras_service.dart';
import 'pantallas/inventario/inventario_screen.dart';
import 'pantallas/libro_obra/libro_obra_screen.dart';
import 'pantallas/libro_obra/libro_obra_service.dart';
import 'pantallas/resumen/resumen_screen.dart';
import 'pantallas/estimado/estimado_screen.dart';
import 'pantallas/configuracion/configuracion_screen.dart';
import 'pantallas/configuracion/pin_screen.dart';
import 'pantallas/configuracion/pin_service.dart';

void main() {
  runApp(const CuadernoObraApp());
}

class CuadernoObraApp extends StatelessWidget {
  const CuadernoObraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cuaderno de Obra',
      debugShowCheckedModeBanner: false,
      theme: TemaApp.tema,
      home: const _GuardianDeBloqueo(),
    );
  }
}

class _GuardianDeBloqueo extends StatefulWidget {
  const _GuardianDeBloqueo();

  @override
  State<_GuardianDeBloqueo> createState() => _GuardianDeBloqueoState();
}

class _GuardianDeBloqueoState extends State<_GuardianDeBloqueo>
    with WidgetsBindingObserver {
  bool _cargando = true;
  bool _bloqueado = false;
  bool _pidiendoPinAhora = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _revisarBloqueoInicial();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _revisarBloqueoInicial() async {
    final activo = await PinService.hayBloqueoActivo();
    if (!mounted) return;
    setState(() {
      _bloqueado = activo;
      _cargando = false;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    // Solo nos interesa el regreso a primer plano.
    if (state != AppLifecycleState.resumed) return;
    if (_pidiendoPinAhora) return; // evita re-entrar mientras el PIN ya está en pantalla

    final activo = await PinService.hayBloqueoActivo();
    if (activo && mounted) {
      setState(() => _bloqueado = true);
    }
  }

  Future<void> _pedirPin() async {
    _pidiendoPinAhora = true;
    final resultado = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const PinScreen(modo: ModoPantallaPin.verificar),
        fullscreenDialog: true,
      ),
    );
    _pidiendoPinAhora = false;
    if (resultado == true && mounted) {
      setState(() => _bloqueado = false);
    }
    // Si el usuario cierra la pantalla sin verificar (back del sistema),
    // _bloqueado sigue true y el guardián vuelve a mostrar el PIN.
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_bloqueado) {
      // Dispara la pantalla de PIN después de este build, sin bloquear
      // el árbol de widgets mientras tanto.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_bloqueado && !_pidiendoPinAhora) _pedirPin();
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return const CascaronPrincipal();
  }
}

/// El cascarón de navegación (bottom bar de 5 pestañas, Obras al centro).
/// Todas las pantallas ya están conectadas — Configuración no vive
/// aquí como pestaña, se abre con push() desde el ícono del AppBar.
class CascaronPrincipal extends StatefulWidget {
  const CascaronPrincipal({super.key});

  @override
  State<CascaronPrincipal> createState() => _CascaronPrincipalState();
}

class _CascaronPrincipalState extends State<CascaronPrincipal> {
  int _indiceActual = 2; // arranca en "Obras" (posición central)
  Obra? _obraActiva;

  @override
  void initState() {
    super.initState();
    _cargarObraActiva();
  }

  Future<void> _cargarObraActiva() async {
    final obra = await ObrasService.obtenerObraActiva();
    setState(() => _obraActiva = obra);
  }

  void _alSeleccionarObra(Obra obra) async {
    // Disparador 3 (ver documentación de la ventana de corrección):
    // si había un asiento abierto de la obra que se abandona, se cierra.
    if (_obraActiva != null && _obraActiva!.id != obra.id) {
      await LibroObraService.cerrarBorradorAbiertoDeObra(_obraActiva!.id);
    }
    setState(() {
      _obraActiva = obra;
      _indiceActual = 0; // al elegir obra, lleva directo al Resumen
    });
  }

  @override
  Widget build(BuildContext context) {
    final titulo = _obraActiva?.nombre ?? 'Sin obra seleccionada';

    final pantallas = <Widget>[
      ResumenScreen(obraId: _obraActiva?.id),
      InventarioScreen(obraId: _obraActiva?.id),
      ObrasScreen(onObraSeleccionada: _alSeleccionarObra),
      LibroObraScreen(obraId: _obraActiva?.id),
      EstimadoScreen(obraId: _obraActiva?.id),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('LIBRO DE OBRA',
                style: TextStyle(fontSize: 11, letterSpacing: 1, color: Colors.white70)),
            Text(titulo, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Configuración',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ConfiguracionScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(child: pantallas[_indiceActual]),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _indiceActual,
        onTap: (i) => setState(() => _indiceActual = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.pie_chart_outline), label: 'Resumen'),
          BottomNavigationBarItem(icon: Icon(Icons.inventory_2_outlined), label: 'Inventario'),
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: 'Obras'),
          BottomNavigationBarItem(icon: Icon(Icons.edit_note_outlined), label: 'Libro'),
          BottomNavigationBarItem(icon: Icon(Icons.calculate_outlined), label: 'Estimado'),
        ],
      ),
    );
  }
}