import 'package:abba_core/abba_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/router.dart';

/// Estado del carrito y de las preferencias del pedido.
@immutable
class EstadoCarrito {
  const EstadoCarrito({
    this.lineas = const [],
    this.modalidad = Modalidad.mesa,
    this.notas = '',
    this.sorbete = false,
    this.horaRecojo,
  });

  final List<LineaPedido> lineas;
  final Modalidad modalidad;
  final String notas;
  final bool sorbete;

  /// Hora de recojo para llevar (null = lo antes posible).
  final DateTime? horaRecojo;

  int get cantidad => lineas.fold(0, (s, l) => s + l.cantidad);
  bool get vacio => lineas.isEmpty;

  EstadoCarrito copiarCon({
    List<LineaPedido>? lineas,
    Modalidad? modalidad,
    String? notas,
    bool? sorbete,
    DateTime? Function()? horaRecojo,
  }) => EstadoCarrito(
    lineas: lineas ?? this.lineas,
    modalidad: modalidad ?? this.modalidad,
    notas: notas ?? this.notas,
    sorbete: sorbete ?? this.sorbete,
    horaRecojo: horaRecojo != null ? horaRecojo() : this.horaRecojo,
  );
}

final carritoProvider = NotifierProvider<CarritoNotifier, EstadoCarrito>(
  CarritoNotifier.new,
);

class CarritoNotifier extends Notifier<EstadoCarrito> {
  @override
  EstadoCarrito build() {
    // Sin mesa (no vino del QR) → para llevar.
    final mesa = ref.read(mesaProvider);
    return EstadoCarrito(
      modalidad: mesa == null ? Modalidad.llevar : Modalidad.mesa,
    );
  }

  /// Agrega una línea; si ya existe el mismo producto con la misma selección, suma.
  void agregar(LineaPedido nueva) {
    final i = state.lineas.indexWhere(
      (l) =>
          l.producto.id == nueva.producto.id &&
          _mismaSeleccion(l.seleccion, nueva.seleccion),
    );
    if (i >= 0) {
      final l = state.lineas[i];
      cambiarCantidad(i, (l.cantidad + nueva.cantidad).clamp(1, 20));
    } else {
      state = state.copiarCon(lineas: [...state.lineas, nueva]);
    }
  }

  void cambiarCantidad(int i, int cantidad) {
    final ls = [...state.lineas];
    if (cantidad <= 0) {
      ls.removeAt(i);
    } else {
      ls[i] = ls[i].copiarCon(cantidad: cantidad.clamp(1, 20));
    }
    state = state.copiarCon(lineas: ls);
  }

  /// Quita la línea y devuelve una función para deshacer.
  void Function() quitar(int i) {
    final l = state.lineas[i];
    final ls = [...state.lineas]..removeAt(i);
    state = state.copiarCon(lineas: ls);
    return () {
      final r = [...state.lineas]..insert(i.clamp(0, state.lineas.length), l);
      state = state.copiarCon(lineas: r);
    };
  }

  void modalidad(Modalidad m) => state = state.copiarCon(modalidad: m);
  void notas(String n) =>
      state = state.copiarCon(notas: n.length > 280 ? n.substring(0, 280) : n);
  void sorbete(bool v) => state = state.copiarCon(sorbete: v);
  void horaRecojo(DateTime? h) => state = state.copiarCon(horaRecojo: () => h);
  void vaciar() => state = state.copiarCon(lineas: const [], notas: '');

  static bool _mismaSeleccion(
    Map<String, Set<String>> a,
    Map<String, Set<String>> b,
  ) {
    final claves = {...a.keys, ...b.keys};
    for (final k in claves) {
      if (!setEquals(a[k] ?? const {}, b[k] ?? const {})) return false;
    }
    return true;
  }
}

/// Totales del carrito para mostrar (el servidor recalcula al crear el pedido).
final totalesProvider = Provider<Totales>((ref) {
  final c = ref.watch(carritoProvider);
  return calcularTotales(
    c.lineas,
    modalidad: c.modalidad,
    empaqueCent: ref.watch(localProvider).value?.empaqueCent ?? 100,
    comisionPorProductoCent: 0,
  );
});
