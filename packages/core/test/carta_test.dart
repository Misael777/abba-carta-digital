import 'dart:convert';
import 'dart:io';

import 'package:abba_core/abba_core.dart';
import 'package:test/test.dart';

void main() {
  late Carta carta;
  late InfoLocal local;

  setUpAll(() {
    final j =
        jsonDecode(
              File(
                '../../apps/cliente/assets/demo/carta.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    carta = Carta.fromRows(
      categorias: [...j['categorias'] as List].cast(),
      productos: [...j['productos'] as List].cast(),
    );
    local = InfoLocal.fromMap(j['local'] as Map<String, dynamic>);
  });

  test('carga la carta de Abba en orden', () {
    expect(carta.categorias.map((c) => c.id), [
      'cafe',
      'frio',
      'matcha',
      'frappes',
      'sincafe',
      'brunch',
      'postres',
    ]);
    expect(carta.productos, hasLength(35));
    expect(carta.deCategoria('brunch'), hasLength(5));
  });

  test('opciones y extras del frappé', () {
    final z1 = carta.producto('z1')!;
    final sabor = z1.grupos.first;
    expect(sabor.obligatorio, isTrue);
    expect(sabor.opcion('nutella')!.extraCent, 200);
    expect(z1.seleccionInicial['sabor'], isEmpty);
  });

  test('búsqueda sin tildes ni mayúsculas', () {
    expect(carta.buscar('MATCHA').map((p) => p.id), ['m1', 'm2', 'm3']);
    expect(carta.buscar('chocolucuma').map((p) => p.id), ['p6']);
    expect(carta.buscar('pollo palta').map((p) => p.id), ['b4']);
    expect(carta.buscar('   '), isEmpty);
  });

  test('normalizar', () {
    expect(normalizar('Café Frío Ñ'), 'cafe frio n');
  });

  group('horario', () {
    // 2026-12-10 es jueves
    test('abierto un jueves a las 16:00', () {
      expect(local.atendiendo(DateTime(2026, 12, 10, 16)), isTrue);
      expect(local.cierreHoy(DateTime(2026, 12, 10, 16)), '21:30');
    });
    test('cerrado antes de abrir y después de cerrar', () {
      expect(local.atendiendo(DateTime(2026, 12, 10, 14, 59)), isFalse);
      expect(local.atendiendo(DateTime(2026, 12, 10, 21, 30)), isFalse);
    });
    test('cerrado el domingo', () {
      expect(local.atendiendo(DateTime(2026, 12, 13, 16)), isFalse);
      expect(local.cierreHoy(DateTime(2026, 12, 13, 16)), isNull);
    });
    test('hora de Lima es UTC-5', () {
      expect(
        ahoraEnLima(DateTime.utc(2026, 12, 11, 0, 30)),
        DateTime.utc(2026, 12, 10, 19, 30),
      );
    });
  });

  test('estados del pedido ida y vuelta con la base', () {
    for (final e in EstadoPedido.values) {
      expect(EstadoPedido.desde(e.db), e);
    }
    expect(EstadoPedido.listo.paso, 2);
    expect(EstadoPedido.cancelado.activo, isFalse);
  });
}
