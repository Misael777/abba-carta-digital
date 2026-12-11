import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/carta/buscar_page.dart';
import '../features/carta/inicio_page.dart';
import '../features/carrito/carrito_page.dart';
import '../features/carta/producto_page.dart';
import '../features/checkout/pagar_page.dart';
import '../features/cuenta/cuenta_page.dart';
import '../features/cuenta/legal_page.dart';
import '../features/pedido/pedido_page.dart';

/// Mesa desde la que se está pidiendo (null = para llevar).
final mesaProvider = NotifierProvider<MesaNotifier, int?>(MesaNotifier.new);

class MesaNotifier extends Notifier<int?> {
  @override
  int? build() => null;
  void fijar(int? mesa) => state = mesa;
}

/// Rutas:
/// - `/`        inicio (para llevar)
/// - `/m/:mesa` inicio desde el QR de una mesa
/// - `/p/:id`   detalle de producto
/// - `/buscar`  buscador
/// - `/carrito`, `/pagar`, `/pedido/:id`  compra y seguimiento
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const InicioPage()),
      GoRoute(
        path: '/p/:id',
        builder: (_, s) => ProductoPage(productoId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/buscar', builder: (_, _) => const BuscarPage()),
      GoRoute(path: '/carrito', builder: (_, _) => const CarritoPage()),
      GoRoute(path: '/pagar', builder: (_, _) => const PagarPage()),
      GoRoute(path: '/cuenta', builder: (_, _) => const CuentaPage()),
      GoRoute(path: '/legal', builder: (_, _) => const LegalPage()),
      GoRoute(
        path: '/pedido/:id',
        builder: (_, s) => PedidoPage(pedidoId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/m/:mesa',
        redirect: (_, state) {
          final n = int.tryParse(state.pathParameters['mesa'] ?? '');
          ref.read(mesaProvider.notifier).fijar(n != null && n > 0 ? n : null);
          return '/';
        },
      ),
    ],
  );
});
