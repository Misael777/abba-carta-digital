import 'dart:async';

import 'package:abba_core/abba_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/carta_repositorio.dart';
import '../data/pedidos_repositorio.dart';

final cartaRepositorioProvider = Provider<CartaRepositorio>((ref) {
  if (Entorno.modoDemo) return CartaDemo();
  return CartaSupabase(Supabase.instance.client, Entorno.localId);
});

final pedidosRepositorioProvider = Provider<PedidosRepositorio>((ref) {
  if (Entorno.modoDemo) return PedidosDemo();
  return PedidosSupabase(Supabase.instance.client, Entorno.localId);
});

/// Carta que se recarga sola cuando cambia algo en la base (agotados, precios).
final cartaProvider = StreamProvider<Carta>((ref) async* {
  final repo = ref.watch(cartaRepositorioProvider);
  yield await repo.carta();
  await for (final _ in repo.cambios().debounce(
    const Duration(milliseconds: 400),
  )) {
    yield await repo.carta();
  }
});

final localProvider = FutureProvider<InfoLocal>(
  (ref) => ref.watch(cartaRepositorioProvider).local(),
);

/// Categoría elegida en el inicio.
final categoriaProvider = NotifierProvider<CategoriaNotifier, String?>(
  CategoriaNotifier.new,
);

class CategoriaNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void elegir(String id) => state = id;
}

/// Filtros rápidos del inicio.
enum Filtro { popular, economico, nuevo, frio }

final filtrosProvider = NotifierProvider<FiltrosNotifier, Set<Filtro>>(
  FiltrosNotifier.new,
);

class FiltrosNotifier extends Notifier<Set<Filtro>> {
  @override
  Set<Filtro> build() => const {};
  void alternar(Filtro f) =>
      state = state.contains(f) ? ({...state}..remove(f)) : {...state, f};
  void limpiar() => state = const {};
}

bool cumpleFiltros(Producto p, Set<Filtro> filtros) => filtros.every(
  (f) => switch (f) {
    Filtro.popular => p.tiene('popular'),
    Filtro.economico => p.precioCent <= 1000,
    Filtro.nuevo => p.tiene('nuevo'),
    Filtro.frio => p.tiene('frio'),
  },
);

extension _Debounce<T> on Stream<T> {
  Stream<T> debounce(Duration d) {
    Timer? t;
    late StreamController<T> c;
    StreamSubscription<T>? sub;
    c = StreamController<T>(
      onListen: () {
        sub = listen(
          (e) {
            t?.cancel();
            t = Timer(d, () => c.add(e));
          },
          onError: c.addError,
          onDone: () {
            t?.cancel();
            c.close();
          },
        );
      },
      onCancel: () {
        t?.cancel();
        return sub?.cancel();
      },
    );
    return c.stream;
  }
}
