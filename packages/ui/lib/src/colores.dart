import 'package:flutter/material.dart';

/// Paleta de Abba (oliva, terracota, café, crema), en claro y oscuro.
@immutable
class AbbaColores extends ThemeExtension<AbbaColores> {
  const AbbaColores({
    required this.fondo,
    required this.superficie,
    required this.superficie2,
    required this.texto,
    required this.atenuado,
    required this.linea,
    required this.marca,
    required this.sobreMarca,
    required this.marcaSuave,
    required this.marcaProfunda,
    required this.terracota,
    required this.calido,
    required this.ok,
  });

  final Color fondo;
  final Color superficie;
  final Color superficie2;
  final Color texto;
  final Color atenuado;
  final Color linea;
  final Color marca;
  final Color sobreMarca;
  final Color marcaSuave;
  final Color marcaProfunda;
  final Color terracota;
  final Color calido;
  final Color ok;

  static const claro = AbbaColores(
    fondo: Color(0xFFFCFAF3),
    superficie: Color(0xFFFFFFFF),
    superficie2: Color(0xFFF5F0E3),
    texto: Color(0xFF332D27),
    atenuado: Color(0xFF7A6F62),
    linea: Color(0xFFEAE3D3),
    marca: Color(0xFF434C1B),
    sobreMarca: Color(0xFFFCFAF3),
    marcaSuave: Color(0xFFECEEDB),
    marcaProfunda: Color(0xFF2D3319),
    terracota: Color(0xFFB8603A),
    calido: Color(0xFFD4805C),
    ok: Color(0xFF4F7A3A),
  );

  static const oscuro = AbbaColores(
    fondo: Color(0xFF15130E),
    superficie: Color(0xFF1F1C16),
    superficie2: Color(0xFF29251D),
    texto: Color(0xFFF3EEE3),
    atenuado: Color(0xFFA89E8E),
    linea: Color(0xFF3A342A),
    marca: Color(0xFFB9C774),
    sobreMarca: Color(0xFF1D210B),
    marcaSuave: Color(0xFF2E3318),
    marcaProfunda: Color(0xFFD6E09C),
    terracota: Color(0xFFE08A62),
    calido: Color(0xFFD4805C),
    ok: Color(0xFF9CC97F),
  );

  @override
  AbbaColores copyWith({
    Color? fondo,
    Color? superficie,
    Color? superficie2,
    Color? texto,
    Color? atenuado,
    Color? linea,
    Color? marca,
    Color? sobreMarca,
    Color? marcaSuave,
    Color? marcaProfunda,
    Color? terracota,
    Color? calido,
    Color? ok,
  }) => AbbaColores(
    fondo: fondo ?? this.fondo,
    superficie: superficie ?? this.superficie,
    superficie2: superficie2 ?? this.superficie2,
    texto: texto ?? this.texto,
    atenuado: atenuado ?? this.atenuado,
    linea: linea ?? this.linea,
    marca: marca ?? this.marca,
    sobreMarca: sobreMarca ?? this.sobreMarca,
    marcaSuave: marcaSuave ?? this.marcaSuave,
    marcaProfunda: marcaProfunda ?? this.marcaProfunda,
    terracota: terracota ?? this.terracota,
    calido: calido ?? this.calido,
    ok: ok ?? this.ok,
  );

  @override
  AbbaColores lerp(ThemeExtension<AbbaColores>? other, double t) {
    if (other is! AbbaColores) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AbbaColores(
      fondo: l(fondo, other.fondo),
      superficie: l(superficie, other.superficie),
      superficie2: l(superficie2, other.superficie2),
      texto: l(texto, other.texto),
      atenuado: l(atenuado, other.atenuado),
      linea: l(linea, other.linea),
      marca: l(marca, other.marca),
      sobreMarca: l(sobreMarca, other.sobreMarca),
      marcaSuave: l(marcaSuave, other.marcaSuave),
      marcaProfunda: l(marcaProfunda, other.marcaProfunda),
      terracota: l(terracota, other.terracota),
      calido: l(calido, other.calido),
      ok: l(ok, other.ok),
    );
  }
}

extension AbbaColoresX on BuildContext {
  AbbaColores get abba => Theme.of(this).extension<AbbaColores>()!;
}
