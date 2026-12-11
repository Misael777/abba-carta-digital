import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/carta/inicio_page.dart';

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
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const InicioPage()),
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
