import 'package:abba_cliente/app/router.dart';
import 'package:abba_cliente/data/pedidos_repositorio.dart';
import 'package:abba_cliente/features/carrito/carrito.dart';
import 'package:abba_core/abba_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const leche = GrupoOpcion(
  id: 'leche',
  titulo: 'Leche',
  tipo: TipoGrupo.una,
  opciones: [
    Opcion(id: 'entera', nombre: 'Entera', porDefecto: true),
    Opcion(id: 'deslac', nombre: 'Deslactosada'),
  ],
);
const latte = Producto(
  id: 'c4',
  categoriaId: 'cafe',
  nombre: 'Latte',
  precioCent: 1000,
  grupos: [leche],
);

LineaPedido linea(int n, [String l = 'entera']) => LineaPedido(
  producto: latte,
  cantidad: n,
  seleccion: {
    'leche': {l},
  },
);

void main() {
  late ProviderContainer c;
  setUp(() => c = ProviderContainer());
  tearDown(() => c.dispose());

  test('sin mesa el pedido es para llevar; con QR es en mesa', () {
    expect(c.read(carritoProvider).modalidad, Modalidad.llevar);
    final c2 = ProviderContainer();
    addTearDown(c2.dispose);
    c2.read(mesaProvider.notifier).fijar(4);
    expect(c2.read(carritoProvider).modalidad, Modalidad.mesa);
  });

  test('misma selección se suma; distinta crea otra línea', () {
    final n = c.read(carritoProvider.notifier);
    n.agregar(linea(1));
    n.agregar(linea(2));
    n.agregar(linea(1, 'deslac'));
    final s = c.read(carritoProvider);
    expect(s.lineas, hasLength(2));
    expect(s.lineas.first.cantidad, 3);
    expect(s.cantidad, 4);
  });

  test('quitar y deshacer', () {
    final n = c.read(carritoProvider.notifier);
    n.agregar(linea(1));
    n.agregar(linea(1, 'deslac'));
    final deshacer = n.quitar(0);
    expect(c.read(carritoProvider).lineas, hasLength(1));
    deshacer();
    expect(c.read(carritoProvider).lineas.first.seleccion['leche'], {'entera'});
  });

  test('cantidad máxima 20 y 0 quita la línea', () {
    final n = c.read(carritoProvider.notifier);
    n.agregar(linea(15));
    n.agregar(linea(15));
    expect(c.read(carritoProvider).lineas.first.cantidad, 20);
    n.cambiarCantidad(0, 0);
    expect(c.read(carritoProvider).vacio, isTrue);
  });

  test('notas limitadas a 280 caracteres', () {
    c.read(carritoProvider.notifier).notas('x' * 400);
    expect(c.read(carritoProvider).notas.length, 280);
  });

  test('items para el servidor omiten grupos vacíos', () {
    final items = itemsParaServidor([
      const LineaPedido(
        producto: latte,
        cantidad: 2,
        seleccion: {
          'leche': {'deslac'},
          'size': {},
        },
      ),
    ]);
    expect(items, [
      {
        'producto': 'c4',
        'cantidad': 2,
        'opciones': {
          'leche': ['deslac'],
        },
      },
    ]);
  });

  test('pedido demo: crear (idempotente), pagar y avanzar', () async {
    final repo = PedidosDemo();
    const carrito = EstadoCarrito(
      lineas: [LineaPedido(producto: latte, cantidad: 2)],
    );
    final a = await repo.crear(carrito, clave: 'k1', mesa: 4);
    final b = await repo.crear(carrito, clave: 'k1', mesa: 4);
    expect(a.id, b.id);
    expect(a.totalCent, 2000);
    final estados = <EstadoPedido>[];
    final sub = repo.seguir(a.id).listen((p) => estados.add(p.estado));
    final r = await repo.pagar(pedidoId: a.id, token: 'demo', metodo: 'yape');
    expect(r.estado, EstadoPago.pagado);
    await Future<void>.delayed(Duration.zero);
    expect(estados, contains(EstadoPedido.pagado));
    await sub.cancel();
  });
}
