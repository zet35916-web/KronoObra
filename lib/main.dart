import 'package:flutter/material.dart';
import 'tema/tema_app.dart';
import 'db/modelos.dart';
import 'pantallas/obras/obras_screen.dart';
import 'pantallas/obras/obras_service.dart';
import 'pantallas/comunes/pantalla_proximamente.dart';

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
      home: const CascaronPrincipal(),
    );
  }
}

/// El cascarón de navegación (bottom bar de 5 pestañas, Obras al centro).
/// Cada pestaña se agrega aquí una sola vez — cuando alguien termine su
/// pantalla real, solo reemplaza el PantallaProximamente correspondiente.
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

  void _alSeleccionarObra(Obra obra) {
    setState(() {
      _obraActiva = obra;
      _indiceActual = 0; // al elegir obra, lleva directo al Resumen
    });
  }

  @override
  Widget build(BuildContext context) {
    final titulo = _obraActiva?.nombre ?? 'Sin obra seleccionada';

    final pantallas = <Widget>[
      const PantallaProximamente(nombrePantalla: 'Resumen'), // pendiente (compañero)
      const PantallaProximamente(nombrePantalla: 'Inventario'), // pendiente (compañero)
      ObrasScreen(onObraSeleccionada: _alSeleccionarObra),
      const PantallaProximamente(nombrePantalla: 'Libro de obra'), // pendiente (tú)
      const PantallaProximamente(nombrePantalla: 'Estimado'), // pendiente (compañero)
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
            onPressed: () {
              // pendiente: pantalla de Configuración (compañero)
            },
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