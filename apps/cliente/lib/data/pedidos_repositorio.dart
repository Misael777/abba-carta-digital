import 'dart:async';

import 'package:abba_core/abba_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/carrito/carrito.dart';

/// Resultado de crear un pedido en el servidor.
class PedidoCreado {
  const PedidoCreado({
    required this.id,
    required this.codigo,
    required this.totalCent,
  });
  final String id;
  final String codigo;
  final int totalCent;
}

enum EstadoPago { pagado, pendiente, rechazado }

class ResultadoPago {
  const ResultadoPago(this.estado, [this.mensaje]);
  final EstadoPago estado;
  final String? mensaje;
}

/// Error de negocio para mostrar tal cual al cliente.
class ErrorPedido implements Exception {
  const ErrorPedido(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

abstract interface class PedidosRepositorio {
  Future<PedidoCreado> crear(
    EstadoCarrito carrito, {
    required String clave,
    int? mesa,
    String comprobante = 'boleta',
    String? ruc,
  });

  Future<ResultadoPago> pagar({
    required String pedidoId,
    required String token,
    required String metodo,
    String? metodoPagoId,
    String? email,
  });

  Stream<PedidoVivo> seguir(String pedidoId);
  Future<List<PedidoVivo>> misPedidos();
  Future<void> cancelar(String pedidoId);
}

/// Items del carrito en el formato de `crear_pedido`.
List<Map<String, dynamic>> itemsParaServidor(List<LineaPedido> lineas) => [
  for (final l in lineas)
    {
      'producto': l.producto.id,
      'cantidad': l.cantidad,
      'opciones': {
        for (final e in l.seleccion.entries)
          if (e.value.isNotEmpty) e.key: e.value.toList(),
      },
    },
];

class PedidosSupabase implements PedidosRepositorio {
  PedidosSupabase(this._db, this.localId);
  final SupabaseClient _db;
  final String localId;

  static const _select =
      'id, codigo, estado, modalidad, mesa, hora_recojo, notas, sorbete, total_cent, '
      'creado_en, pagado_en, listo_en, pedido_items(producto_id, nombre, cantidad, unit_cent, opciones)';

  @override
  Future<PedidoCreado> crear(
    EstadoCarrito c, {
    required String clave,
    int? mesa,
    String comprobante = 'boleta',
    String? ruc,
  }) async {
    try {
      final r = await _db.rpc(
        'crear_pedido',
        params: {
          'p_local': localId,
          'p_modalidad': c.modalidad.name,
          'p_items': itemsParaServidor(c.lineas),
          'p_clave': clave,
          'p_mesa': c.modalidad == Modalidad.mesa ? mesa : null,
          'p_hora_recojo': c.horaRecojo?.toUtc().toIso8601String(),
          'p_notas': c.notas,
          'p_sorbete': c.sorbete,
          'p_comprobante': comprobante,
          'p_ruc': ruc,
        },
      );
      final m = r as Map<String, dynamic>;
      return PedidoCreado(
        id: m['id'] as String,
        codigo: m['codigo'] as String,
        totalCent: (m['total_cent'] as num).toInt(),
      );
    } on PostgrestException catch (e) {
      throw ErrorPedido(e.message);
    }
  }

  @override
  Future<ResultadoPago> pagar({
    required String pedidoId,
    required String token,
    required String metodo,
    String? metodoPagoId,
    String? email,
  }) async {
    try {
      final r = await _db.functions.invoke(
        'crear-pago',
        body: {
          'pedido_id': pedidoId,
          'token': token,
          'metodo': metodo,
          'metodo_pago_id': ?metodoPagoId,
          'email': ?email,
        },
      );
      final estado = (r.data as Map)['estado'];
      return ResultadoPago(
        estado == 'pagado' ? EstadoPago.pagado : EstadoPago.pendiente,
      );
    } on FunctionException catch (e) {
      final d = e.details is Map ? e.details as Map : const {};
      if (e.status == 402) {
        return ResultadoPago(
          EstadoPago.rechazado,
          (d['mensaje'] ?? d['error']) as String? ?? 'El pago fue rechazado.',
        );
      }
      throw ErrorPedido(
        d['error'] as String? ?? 'No pudimos procesar el pago.',
      );
    }
  }

  @override
  Stream<PedidoVivo> seguir(String pedidoId) async* {
    // Primera carga con items; luego cambios de estado en tiempo real.
    final inicial = await _db
        .from('pedidos')
        .select(_select)
        .eq('id', pedidoId)
        .single();
    var actual = PedidoVivo.fromMap(inicial);
    yield actual;
    await for (final filas
        in _db.from('pedidos').stream(primaryKey: ['id']).eq('id', pedidoId)) {
      if (filas.isEmpty) continue;
      final e = EstadoPedido.desde(filas.first['estado'] as String);
      if (e != actual.estado) {
        actual = actual.conEstado(e);
        yield actual;
      }
    }
  }

  @override
  Future<List<PedidoVivo>> misPedidos() async {
    final filas = await _db
        .from('pedidos')
        .select(_select)
        .not('estado', 'in', '(creado,pago_pendiente,cancelado)')
        .order('creado_en', ascending: false)
        .limit(20);
    return filas.map(PedidoVivo.fromMap).toList();
  }

  @override
  Future<void> cancelar(String pedidoId) => _db.rpc(
    'cambiar_estado',
    params: {'p_pedido': pedidoId, 'p_estado': 'cancelado'},
  );
}

/// Pedidos simulados para el modo demo (sin servidor ni pagos reales).
class PedidosDemo implements PedidosRepositorio {
  final _pedidos = <String, PedidoVivo>{};
  final _ctrl = StreamController<PedidoVivo>.broadcast();
  var _n = 130;

  @override
  Future<PedidoCreado> crear(
    EstadoCarrito c, {
    required String clave,
    int? mesa,
    String comprobante = 'boleta',
    String? ruc,
  }) async {
    final ya = _pedidos[clave];
    if (ya != null) {
      return PedidoCreado(
        id: ya.id,
        codigo: ya.codigo,
        totalCent: ya.totalCent,
      );
    }
    final t = calcularTotales(
      c.lineas,
      modalidad: c.modalidad,
      empaqueCent: 100,
      comisionPorProductoCent: 20,
    );
    final p = PedidoVivo(
      id: clave,
      codigo: 'A-${_n++}',
      estado: EstadoPedido.pagoPendiente,
      modalidad: c.modalidad,
      mesa: c.modalidad == Modalidad.mesa ? mesa : null,
      horaRecojo: c.horaRecojo,
      totalCent: t.totalCent,
      creadoEn: DateTime.now(),
      items: [
        for (final l in c.lineas)
          ItemPedido(
            nombre: l.producto.nombre,
            cantidad: l.cantidad,
            unitCent: l.unitCent,
            productoId: l.producto.uuid ?? l.producto.id,
            seleccion: l.seleccion,
          ),
      ],
    );
    _pedidos[clave] = p;
    return PedidoCreado(id: p.id, codigo: p.codigo, totalCent: p.totalCent);
  }

  @override
  Future<ResultadoPago> pagar({
    required String pedidoId,
    required String token,
    required String metodo,
    String? metodoPagoId,
    String? email,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    _avanzar(pedidoId, EstadoPedido.pagado);
    Timer(
      const Duration(seconds: 4),
      () => _avanzar(pedidoId, EstadoPedido.enPreparacion),
    );
    Timer(
      const Duration(seconds: 12),
      () => _avanzar(pedidoId, EstadoPedido.listo),
    );
    return const ResultadoPago(EstadoPago.pagado);
  }

  void _avanzar(String id, EstadoPedido e) {
    final p = _pedidos[id];
    if (p == null) return;
    _pedidos[id] = p.conEstado(e);
    _ctrl.add(_pedidos[id]!);
  }

  @override
  Stream<PedidoVivo> seguir(String pedidoId) async* {
    final p = _pedidos[pedidoId];
    if (p != null) yield p;
    yield* _ctrl.stream.where((x) => x.id == pedidoId);
  }

  @override
  Future<List<PedidoVivo>> misPedidos() async => _pedidos.values
      .where((p) => p.estado != EstadoPedido.pagoPendiente)
      .toList()
      .reversed
      .toList();

  @override
  Future<void> cancelar(String pedidoId) async =>
      _avanzar(pedidoId, EstadoPedido.cancelado);
}
