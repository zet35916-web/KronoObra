import 'package:flutter/material.dart';
import '../../tema/tema_app.dart';

/// Se usa temporalmente en las pestañas que todavía no tienen pantalla
/// real (Estimado, Configuración) para poder correr y probar la app
/// completa sin esperar a que esas partes estén listas.
/// Cuando esa pantalla se construya de verdad, esta se reemplaza en
/// main.dart — no hay que tocar nada más.
class PantallaProximamente extends StatelessWidget {
  final String nombrePantalla;
  const PantallaProximamente({super.key, required this.nombrePantalla});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.construction, size: 48, color: ColoresApp.tintaSuave),
          const SizedBox(height: 12),
          Text(
            '$nombrePantalla — en construcción',
            style: const TextStyle(color: ColoresApp.tintaSuave, fontSize: 13),
          ),
        ],
      ),
    );
  }
}