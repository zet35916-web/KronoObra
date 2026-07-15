import 'package:flutter/material.dart';

/// Paleta idéntica a la del prototipo (papel + sello + naranja de obra).
/// Cualquier pantalla nueva debe usar estos colores, no valores sueltos.
class ColoresApp {
  static const papel = Color(0xFFEDEAE2);
  static const papelAlto = Color(0xFFF7F5F0);
  static const tinta = Color(0xFF23281F);
  static const tintaSuave = Color(0xFF5B5F52);
  static const linea = Color(0xFFC9C4B5);
  static const naranja = Color(0xFFD95F16);
  static const naranjaSuave = Color(0xFFF2C9AA);
  static const sello = Color(0xFF8C2F26);
  static const verdeOk = Color(0xFF3E6B4F);
}

class TemaApp {
  static ThemeData get tema {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: ColoresApp.papel,
      colorScheme: ColorScheme.fromSeed(
        seedColor: ColoresApp.naranja,
        primary: ColoresApp.naranja,
        secondary: ColoresApp.tinta,
        surface: ColoresApp.papelAlto,
        error: ColoresApp.sello,
      ),

      appBarTheme: const AppBarTheme(
        backgroundColor: ColoresApp.tinta,
        foregroundColor: ColoresApp.papelAlto,
        elevation: 0,
        centerTitle: false,
      ),

      cardTheme: CardThemeData(
        color: ColoresApp.papelAlto,
        elevation: 1,
        shadowColor: Colors.black.withOpacity(0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: ColoresApp.linea, width: 1),
        ),
        margin: const EdgeInsets.only(bottom: 10),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ColoresApp.papelAlto,
        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: ColoresApp.linea, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: ColoresApp.linea, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: ColoresApp.naranja, width: 2),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ColoresApp.naranja,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ColoresApp.tinta,
          side: const BorderSide(color: ColoresApp.linea),
          padding: const EdgeInsets.symmetric(vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: ColoresApp.papel,
        selectedColor: ColoresApp.naranja,
        labelStyle: const TextStyle(fontSize: 13, color: ColoresApp.tinta),
        secondaryLabelStyle: const TextStyle(fontSize: 13, color: Colors.white),
        side: const BorderSide(color: ColoresApp.linea),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),

      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: ColoresApp.papelAlto,
        selectedItemColor: ColoresApp.naranja,
        unselectedItemColor: ColoresApp.tintaSuave,
        type: BottomNavigationBarType.fixed,
        showUnselectedLabels: true,
      ),
    );
  }
}