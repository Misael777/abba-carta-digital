import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'colores.dart';

/// Tema de Abba: DM Sans para la interfaz, Playfair Display para títulos y precios.
abstract final class AbbaTema {
  static ThemeData claro() => _construir(AbbaColores.claro, Brightness.light);
  static ThemeData oscuro() => _construir(AbbaColores.oscuro, Brightness.dark);

  /// Estilo de títulos y precios (Playfair Display).
  static TextStyle display(
    BuildContext context, {
    double size = 24,
    FontWeight weight = FontWeight.w700,
  }) => GoogleFonts.playfairDisplay(
    fontSize: size,
    fontWeight: weight,
    color: context.abba.texto,
  );

  static ThemeData _construir(AbbaColores c, Brightness brillo) {
    final esquema = ColorScheme(
      brightness: brillo,
      primary: c.marca,
      onPrimary: c.sobreMarca,
      primaryContainer: c.marcaSuave,
      onPrimaryContainer: c.marcaProfunda,
      secondary: c.terracota,
      onSecondary: Colors.white,
      surface: c.superficie,
      onSurface: c.texto,
      surfaceContainerHighest: c.superficie2,
      onSurfaceVariant: c.atenuado,
      outline: c.linea,
      error: const Color(0xFFB3261E),
      onError: Colors.white,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: esquema,
      brightness: brillo,
    );
    final texto = GoogleFonts.dmSansTextTheme(
      base.textTheme,
    ).apply(bodyColor: c.texto, displayColor: c.texto);
    final titulos = texto.copyWith(
      displayLarge: GoogleFonts.playfairDisplay(
        textStyle: texto.displayLarge,
        fontWeight: FontWeight.w800,
      ),
      displayMedium: GoogleFonts.playfairDisplay(
        textStyle: texto.displayMedium,
        fontWeight: FontWeight.w800,
      ),
      displaySmall: GoogleFonts.playfairDisplay(
        textStyle: texto.displaySmall,
        fontWeight: FontWeight.w700,
      ),
      headlineLarge: GoogleFonts.playfairDisplay(
        textStyle: texto.headlineLarge,
        fontWeight: FontWeight.w700,
      ),
      headlineMedium: GoogleFonts.playfairDisplay(
        textStyle: texto.headlineMedium,
        fontWeight: FontWeight.w700,
      ),
      headlineSmall: GoogleFonts.playfairDisplay(
        textStyle: texto.headlineSmall,
        fontWeight: FontWeight.w700,
      ),
    );

    final radio = BorderRadius.circular(20);
    return base.copyWith(
      scaffoldBackgroundColor: c.fondo,
      textTheme: titulos,
      extensions: [c],
      appBarTheme: AppBarTheme(
        backgroundColor: c.fondo,
        foregroundColor: c.texto,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.playfairDisplay(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: c.texto,
        ),
      ),
      cardTheme: CardThemeData(
        color: c.superficie,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: radio,
          side: BorderSide(color: c.linea),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.marca,
          foregroundColor: c.sobreMarca,
          minimumSize: const Size(48, 52),
          textStyle: GoogleFonts.dmSans(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(borderRadius: radio),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.texto,
          minimumSize: const Size(48, 48),
          side: BorderSide(color: c.linea),
          shape: RoundedRectangleBorder(borderRadius: radio),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.superficie,
        selectedColor: c.marcaSuave,
        side: BorderSide(color: c.linea),
        labelStyle: GoogleFonts.dmSans(
          fontWeight: FontWeight.w600,
          color: c.texto,
        ),
        shape: const StadiumBorder(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.superficie2,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        hintStyle: TextStyle(color: c.atenuado),
      ),
      dividerTheme: DividerThemeData(color: c.linea, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.marcaProfunda,
        contentTextStyle: GoogleFonts.dmSans(
          color: c.fondo,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}
