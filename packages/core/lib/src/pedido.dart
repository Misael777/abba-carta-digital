import 'package:meta/meta.dart';

import 'carta.dart';

/// Modalidad del pedido.
enum Modalidad { mesa, llevar }

/// Problema de validación de una línea del carrito.
@immutable
class ErrorSeleccion {
  const ErrorSeleccion(this.grupoId, this.mensaje);
  final String grupoId;
  final String mensaje;

  @override
  String toString() => 'ErrorSeleccion($grupoId: $mensaje)';
}

/// Valida una selección de opciones contra los grupos del producto.
/// Devuelve la lista de errores (vacía = válida).
List<ErrorSeleccion> validarSeleccion(
  Producto p,
  Map<String, Set<String>> seleccion,
) {
  final errores = <ErrorSeleccion>[];
  final gruposIds = {for (final g in p.grupos) g.id};
  for (final id in seleccion.keys) {
    if (!gruposIds.contains(id)) {
      errores.add(ErrorSeleccion(id, 'Grupo desconocido'));
    }
  }
  for (final g in p.grupos) {
    final sel = seleccion[g.id] ?? const <String>{};
    if (g.obligatorio && sel.isEmpty) {
      errores.add(ErrorSeleccion(g.id, 'Elige ${g.titulo.toLowerCase()}'));
    }
    if (g.tipo == TipoGrupo.una && sel.length > 1) {
      errores.add(ErrorSeleccion(g.id, 'Solo una opción'));
    }
    for (final oid in sel) {
      final o = g.opcion(oid);
      if (o == null) {
        errores.add(ErrorSeleccion(g.id, 'Opción desconocida: $oid'));
      } else if (o.agotada) {
        errores.add(ErrorSeleccion(g.id, '${o.nombre} está agotado'));
      }
    }
  }
  return errores;
}

/// Precio unitario (producto + extras) en céntimos.
int precioUnitario(Producto p, Map<String, Set<String>> seleccion) {
  var total = p.precioCent;
  for (final g in p.grupos) {
    for (final oid in seleccion[g.id] ?? const <String>{}) {
      total += g.opcion(oid)?.extraCent ?? 0;
    }
  }
  return total;
}

/// Una línea del carrito.
@immutable
class LineaPedido {
  const LineaPedido({
    required this.producto,
    required this.cantidad,
    this.seleccion = const {},
  }) : assert(cantidad > 0);

  final Producto producto;
  final int cantidad;
  final Map<String, Set<String>> seleccion;

  int get unitCent => precioUnitario(producto, seleccion);
  int get totalCent => unitCent * cantidad;

  LineaPedido copiarCon({int? cantidad, Map<String, Set<String>>? seleccion}) =>
      LineaPedido(
        producto: producto,
        cantidad: cantidad ?? this.cantidad,
        seleccion: seleccion ?? this.seleccion,
      );
}

/// Totales de un pedido. Debe dar exactamente lo mismo que el servidor
/// (`supabase/functions/_shared/precios.ts`).
@immutable
class Totales {
  const Totales({
    required this.subtotalCent,
    required this.empaqueCent,
    required this.productosCant,
    required this.comisionCent,
  });

  final int subtotalCent;
  final int empaqueCent;

  /// Unidades de producto: base de la comisión (extras y empaque no cuentan).
  final int productosCant;

  /// Comisión de la plataforma: [productosCant] × comisión por producto.
  final int comisionCent;

  int get totalCent => subtotalCent + empaqueCent;
}

Totales calcularTotales(
  List<LineaPedido> lineas, {
  required Modalidad modalidad,
  required int empaqueCent,
  required int comisionPorProductoCent,
}) {
  var subtotal = 0;
  var cant = 0;
  for (final l in lineas) {
    subtotal += l.totalCent;
    cant += l.cantidad;
  }
  final empaque = modalidad == Modalidad.llevar && cant > 0 ? empaqueCent : 0;
  return Totales(
    subtotalCent: subtotal,
    empaqueCent: empaque,
    productosCant: cant,
    comisionCent: cant * comisionPorProductoCent,
  );
}
