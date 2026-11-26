import 'package:flutter/material.dart';

/// Paleta de colores extraída del wireframe "Prototipo móvil UniRide".
class UniColors {
  const UniColors._();

  /// Azul principal: fondos de las pantallas y cabeceras.
  static const Color azul = Color(0xFF2B70E4);

  /// Azul marino: bloque hero, título grande de las pantallas interiores.
  static const Color azulOscuro = Color(0xFF06327D);

  /// Amarillo mostaza: botones de acción, barra inferior y acentos.
  static const Color amarillo = Color(0xFFFFD034);

  /// Verde: acento de la tarjeta del rol conductor.
  static const Color verde = Color(0xFF209D5C);

  /// Verde oscuro: iconografía y textos sobre amarillo.
  static const Color verdeOscuro = Color(0xFF2B524A);

  static const Color blanco = Color(0xFFFFFFFF);
  static const Color texto = Color(0xFF10233A);
  static const Color textoSuave = Color(0xFF6B7C93);
  static const Color grisClaro = Color(0xFFF1F5FB);
  static const Color borde = Color(0xFFDDE5F0);
}

/// Estilos globales de UniRide.
class UniTheme {
  const UniTheme._();

  static ThemeData build() {
    final ThemeData base = ThemeData(useMaterial3: true);

    return base.copyWith(
      scaffoldBackgroundColor: UniColors.blanco,
      colorScheme: base.colorScheme.copyWith(
        primary: UniColors.azul,
        secondary: UniColors.amarillo,
        surface: UniColors.blanco,
        onPrimary: UniColors.blanco,
        onSurface: UniColors.texto,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: UniColors.azul,
        foregroundColor: UniColors.blanco,
        elevation: 0,
        // Evita que la barra cambie de color al desplazar la pantalla.
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: UniColors.texto,
        displayColor: UniColors.texto,
        // Roboto es la fuente del sistema en Android.
        fontFamily: 'Roboto',
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: UniColors.azulOscuro,
        contentTextStyle: const TextStyle(
          fontFamily: 'Roboto',
          color: UniColors.blanco,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: UniColors.blanco,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        hintStyle: const TextStyle(color: UniColors.textoSuave),
        labelStyle: const TextStyle(
          color: UniColors.textoSuave,
          fontWeight: FontWeight.w600,
        ),
        border: _borde(UniColors.borde),
        enabledBorder: _borde(UniColors.borde),
        focusedBorder: _borde(UniColors.azul, 2),
        errorBorder: _borde(const Color(0xFFE0524C)),
        focusedErrorBorder: _borde(const Color(0xFFE0524C), 2),
      ),
    );
  }

  static OutlineInputBorder _borde(Color color, [double grosor = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: color, width: grosor),
    );
  }
}
