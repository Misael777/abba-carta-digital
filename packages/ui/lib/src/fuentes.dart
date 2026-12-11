import 'package:flutter/material.dart';

/// Tipografías de Abba empaquetadas en `abba_ui` (sin descargas en tiempo de
/// ejecución: la carta se ve con su letra desde el primer cuadro y funciona
/// sin conexión). Licencias OFL en `packages/ui/fonts/`.
abstract final class AbbaFuentes {
  static const paquete = 'abba_ui';
  static const familiaTexto = 'DMSans';
  static const familiaTitulos = 'PlayfairDisplay';
  static const familiaMarca = 'Shrikhand';

  /// DM Sans: interfaz y cuerpo de texto.
  static TextStyle dmSans({
    TextStyle? textStyle,
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
  }) => _estilo(familiaTexto, textStyle, fontSize, fontWeight, color, height);

  /// Playfair Display: títulos y precios.
  static TextStyle playfair({
    TextStyle? textStyle,
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
  }) => _estilo(familiaTitulos, textStyle, fontSize, fontWeight, color, height);

  /// Shrikhand: solo el logotipo "Abba".
  static TextStyle shrikhand({
    double? fontSize,
    Color? color,
    double? height,
  }) => _estilo(familiaMarca, null, fontSize, null, color, height);

  /// Aplica DM Sans a todo un [TextTheme].
  static TextTheme textTheme(TextTheme base) =>
      base.apply(fontFamily: familiaTexto, package: paquete);

  static TextStyle _estilo(
    String familia,
    TextStyle? base,
    double? size,
    FontWeight? weight,
    Color? color,
    double? height,
  ) => (base ?? const TextStyle()).merge(
    TextStyle(
      fontFamily: familia,
      package: paquete,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
    ),
  );
}
