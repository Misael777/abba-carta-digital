import 'package:meta/meta.dart';

import 'pedido.dart';

/// Estados del pedido (igual que `estado_ped_t` en la base).
enum EstadoPedido {
  creado,
  pagoPendiente,
  pagado,
  enPreparacion,
  listo,
  entregado,
  cancelado,
  reembolsado;

  static EstadoPedido desde(String s) => switch (s) {
    'creado' => creado,
    'pago_pendiente' => pagoPendiente,
    'pagado' => pagado,
    'en_preparacion' => enPreparacion,
    'listo' => listo,
    'entregado' => entregado,
    'cancelado' => cancelado,
    'reembolsado' => reembolsado,
    _ => throw ArgumentError('Estado desconocido: $s'),
  };

  String get db => switch (this) {
    pagoPendiente => 'pago_pendiente',
    enPreparacion => 'en_preparacion',
    _ => name,
  };

  /// Paso en la línea de tiempo del cliente (0 recibido, 1 preparando, 2 listo, 3 entregado).
  int get paso => switch (this) {
    creado || pagoPendiente || pagado => 0,
    enPreparacion => 1,
    listo => 2,
    entregado => 3,
    cancelado || reembolsado => -1,
  };

  bool get activo => paso >= 0 && this != entregado;
}

/// Línea de un pedido ya creado (copia congelada).
@immutable
class ItemPedido {
  const ItemPedido({
    required this.nombre,
    required this.cantidad,
    required this.unitCent,
    this.productoId,
    this.opciones = const [],
    this.seleccion = const {},
  });

  factory ItemPedido.fromMap(Map<String, dynamic> m) {
    final ops = [
      for (final o in (m['opciones'] as List? ?? const [])) o as Map,
    ];
    final sel = <String, Set<String>>{};
    for (final o in ops) {
      final g = o['grupo_codigo'] as String?;
      final c = o['opcion_codigo'] as String?;
      if (g != null && c != null) (sel[g] ??= {}).add(c);
    }
    return ItemPedido(
      nombre: m['nombre'] as String,
      cantidad: (m['cantidad'] as num).toInt(),
      unitCent: (m['unit_cent'] as num).toInt(),
      productoId: m['producto_id'] as String?,
      opciones: [for (final o in ops) o['opcion'] as String],
      seleccion: sel,
    );
  }

  final String nombre;
  final int cantidad;
  final int unitCent;

  /// Id (uuid) del producto en la base, para "Pide de nuevo".
  final String? productoId;

  /// Nombres de las opciones elegidas (para mostrar).
  final List<String> opciones;

  /// Códigos de las opciones por grupo (para volver a pedir igual).
  final Map<String, Set<String>> seleccion;
}

/// Pedido tal como lo ve el cliente o la barra.
@immutable
class PedidoVivo {
  const PedidoVivo({
    required this.id,
    required this.codigo,
    required this.estado,
    required this.modalidad,
    required this.totalCent,
    required this.creadoEn,
    this.mesa,
    this.horaRecojo,
    this.notas,
    this.sorbete = false,
    this.items = const [],
    this.pagadoEn,
    this.listoEn,
  });

  factory PedidoVivo.fromMap(Map<String, dynamic> m) => PedidoVivo(
    id: m['id'] as String,
    codigo: m['codigo'] as String,
    estado: EstadoPedido.desde(m['estado'] as String),
    modalidad: m['modalidad'] == 'mesa' ? Modalidad.mesa : Modalidad.llevar,
    totalCent: (m['total_cent'] as num).toInt(),
    creadoEn: DateTime.parse(m['creado_en'] as String),
    mesa: (m['mesa'] as num?)?.toInt(),
    horaRecojo: m['hora_recojo'] == null
        ? null
        : DateTime.parse(m['hora_recojo'] as String),
    notas: m['notas'] as String?,
    sorbete: m['sorbete'] as bool? ?? false,
    pagadoEn: m['pagado_en'] == null
        ? null
        : DateTime.parse(m['pagado_en'] as String),
    listoEn: m['listo_en'] == null
        ? null
        : DateTime.parse(m['listo_en'] as String),
    items: [
      for (final i in (m['pedido_items'] as List? ?? const []))
        ItemPedido.fromMap(i as Map<String, dynamic>),
    ],
  );

  final String id;
  final String codigo;
  final EstadoPedido estado;
  final Modalidad modalidad;
  final int totalCent;
  final DateTime creadoEn;
  final int? mesa;
  final DateTime? horaRecojo;
  final String? notas;
  final bool sorbete;
  final List<ItemPedido> items;
  final DateTime? pagadoEn;
  final DateTime? listoEn;

  int get productos => items.fold(0, (s, i) => s + i.cantidad);

  PedidoVivo conEstado(EstadoPedido e) => PedidoVivo(
    id: id,
    codigo: codigo,
    estado: e,
    modalidad: modalidad,
    totalCent: totalCent,
    creadoEn: creadoEn,
    mesa: mesa,
    horaRecojo: horaRecojo,
    notas: notas,
    sorbete: sorbete,
    items: items,
    pagadoEn: pagadoEn,
    listoEn: listoEn,
  );
}
