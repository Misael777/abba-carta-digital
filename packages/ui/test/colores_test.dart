import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _contraste(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final (hi, lo) = la > lb ? (la, lb) : (lb, la);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('colores de marca de Abba', () {
    expect(AbbaColores.claro.marca, const Color(0xFF434C1B));
    expect(AbbaColores.claro.fondo, const Color(0xFFFCFAF3));
  });

  test('lerp entre claro y oscuro', () {
    final medio = AbbaColores.claro.lerp(AbbaColores.oscuro, 1);
    expect(medio.marca, AbbaColores.oscuro.marca);
  });

  for (final (nombre, c) in [
    ('claro', AbbaColores.claro),
    ('oscuro', AbbaColores.oscuro),
  ]) {
    test('contraste AA en tema $nombre', () {
      expect(_contraste(c.texto, c.fondo), greaterThanOrEqualTo(4.5));
      expect(_contraste(c.sobreMarca, c.marca), greaterThanOrEqualTo(4.5));
      expect(_contraste(c.atenuado, c.superficie), greaterThanOrEqualTo(4.5));
    });
  }
}
