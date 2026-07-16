import 'package:flutter/material.dart';

/// Las categorías guardan el ícono como texto (ej. 'electrical_services')
/// porque SQLite no puede guardar un IconData directamente. Esta función
/// hace la traducción en un solo lugar, para que nadie tenga que repetir
/// el mapeo en cada pantalla.
IconData obtenerIconoCategoria(String? nombreIcono) {
  switch (nombreIcono) {
    case 'foundation':
      return Icons.foundation;
    case 'construction':
      return Icons.construction;
    case 'electrical_services':
      return Icons.electrical_services;
    case 'plumbing':
      return Icons.plumbing;
    case 'format_paint':
      return Icons.format_paint;
    case 'forest':
      return Icons.forest;
    case 'handyman':
      return Icons.handyman;
    default:
      return Icons.inventory_2_outlined;
  }
}
