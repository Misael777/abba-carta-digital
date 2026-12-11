import 'package:abba_cliente/app/router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('la mesa empieza vacía (para llevar)', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(mesaProvider), isNull);
  });

  test('fijar la mesa desde el QR', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(mesaProvider.notifier).fijar(4);
    expect(c.read(mesaProvider), 4);
  });
}
