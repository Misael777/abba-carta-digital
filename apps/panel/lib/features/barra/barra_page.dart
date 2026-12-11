import 'dart:async';

import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/sesion.dart';

const _estadosCola = {'pagado', 'en_preparacion', 'listo'};

/// Pedidos del día en curso (pagados → listos), en tiempo real, con sus productos.
final colaProvider = StreamProvider<List<PedidoVivo>>((ref) async* {
  final local = ref.watch(localActivoProvider);
  if (local == null) {
    yield const [];
    return;
  }
  final db = ref.watch(supabaseProvider);
  final items = <String, List<Map<String, dynamic>>>{};
  final hoy = ahoraEnLima().toIso8601String().substring(0, 10);

  await for (final filas
      in db
          .from('pedidos')
          .stream(primaryKey: ['id'])
          .eq('local_id', local)
          .order('creado_en', ascending: false)
          .limit(150)) {
    final activos = filas
        .where((f) => _estadosCola.contains(f['estado']) && f['dia'] == hoy)
        .toList();
    final faltan = [
      for (final f in activos)
        if (!items.containsKey(f['id'])) f['id'] as String,
    ];
    if (faltan.isNotEmpty) {
      final nuevos = await db
          .from('pedido_items')
          .select('pedido_id, nombre, cantidad, unit_cent, opciones')
          .inFilter('pedido_id', faltan);
      for (final id in faltan) {
        items[id] = [];
      }
      for (final i in nuevos) {
        items[i['pedido_id'] as String]!.add(i);
      }
    }
    yield [
      for (final f in activos)
        PedidoVivo.fromMap({...f, 'pedido_items': items[f['id']]}),
    ];
  }
});

class BarraPage extends ConsumerStatefulWidget {
  const BarraPage({super.key});

  @override
  ConsumerState<BarraPage> createState() => _BarraPageState();
}

class _BarraPageState extends ConsumerState<BarraPage> {
  final _audio = AudioPlayer();
  final _vistos = <String>{};
  bool _primeraCarga = true;
  bool _sonido = true;
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    // Refresca los "hace X min" cada 30 s.
    _reloj = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _audio.dispose();
    super.dispose();
  }

  Future<void> _cambiar(PedidoVivo p, EstadoPedido e) async {
    try {
      await ref
          .read(supabaseProvider)
          .rpc('cambiar_estado', params: {'p_pedido': p.id, 'p_estado': e.db});
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo actualizar el pedido. Revisa tu conexión.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(colaProvider, (_, s) {
      final lista = s.value;
      if (lista == null) return;
      final nuevos = lista
          .where(
            (p) => p.estado == EstadoPedido.pagado && !_vistos.contains(p.id),
          )
          .toList();
      _vistos.addAll(lista.map((p) => p.id));
      if (nuevos.isNotEmpty && !_primeraCarga && _sonido) {
        _audio.play(AssetSource('sonidos/pedido_nuevo.wav'));
      }
      _primeraCarga = false;
    });

    final cola = ref.watch(colaProvider);
    final c = context.abba;
    final ancho = MediaQuery.sizeOf(context).width >= 1000;

    return cola.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Se perdió la conexión con los pedidos.'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => ref.invalidate(colaProvider),
              child: const Text('Reconectar'),
            ),
          ],
        ),
      ),
      data: (pedidos) {
        final columnas = [
          (
            'Nuevos',
            EstadoPedido.pagado,
            'Preparar',
            EstadoPedido.enPreparacion,
          ),
          (
            'En preparación',
            EstadoPedido.enPreparacion,
            'Listo',
            EstadoPedido.listo,
          ),
          ('Listos', EstadoPedido.listo, 'Entregado', EstadoPedido.entregado),
        ];
        Widget columna(int i) {
          final (titulo, estado, accion, siguiente) = columnas[i];
          final lista = pedidos.where((p) => p.estado == estado).toList()
            // Para llevar con hora: primero los que se recogen antes.
            ..sort(
              (a, b) => (a.horaRecojo ?? a.creadoEn).compareTo(
                b.horaRecojo ?? b.creadoEn,
              ),
            );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  '$titulo (${lista.length})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Expanded(
                child: lista.isEmpty
                    ? Center(
                        child: Text(
                          'Nada por aquí',
                          style: TextStyle(color: c.atenuado),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                        itemCount: lista.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, j) => _TarjetaPedido(
                          pedido: lista[j],
                          accion: accion,
                          alAvanzar: () => _cambiar(lista[j], siguiente),
                          alDeshacer: estado == EstadoPedido.pagado
                              ? null
                              : () => _cambiar(
                                  lista[j],
                                  estado == EstadoPedido.listo
                                      ? EstadoPedido.enPreparacion
                                      : EstadoPedido.pagado,
                                ),
                        ),
                      ),
              ),
            ],
          );
        }

        final barraSuperior = Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: [
              Text(
                'Pedidos de hoy',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const Spacer(),
              IconButton(
                tooltip: _sonido ? 'Silenciar' : 'Activar sonido',
                icon: Icon(_sonido ? Icons.volume_up : Icons.volume_off),
                onPressed: () => setState(() => _sonido = !_sonido),
              ),
            ],
          ),
        );

        if (ancho) {
          return Column(
            children: [
              barraSuperior,
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) const VerticalDivider(width: 1),
                      Expanded(child: columna(i)),
                    ],
                  ],
                ),
              ),
            ],
          );
        }
        return DefaultTabController(
          length: 3,
          child: Column(
            children: [
              barraSuperior,
              TabBar(
                tabs: [
                  for (final (t, e, _, _) in columnas)
                    Tab(
                      text:
                          '$t (${pedidos.where((p) => p.estado == e).length})',
                    ),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [for (var i = 0; i < 3; i++) columna(i)],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TarjetaPedido extends StatelessWidget {
  const _TarjetaPedido({
    required this.pedido,
    required this.accion,
    required this.alAvanzar,
    this.alDeshacer,
  });
  final PedidoVivo pedido;
  final String accion;
  final VoidCallback alAvanzar;
  final VoidCallback? alDeshacer;

  @override
  Widget build(BuildContext context) {
    final c = context.abba;
    final p = pedido;
    final desde = p.pagadoEn ?? p.creadoEn;
    final min = DateTime.now().difference(desde).inMinutes;
    final tarde = min >= 12 && p.estado != EstadoPedido.listo;
    String hhmm(DateTime d) {
      final l = d.toLocal();
      return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AbbaPrecio(p.codigo, size: 22),
                const SizedBox(width: 10),
                AbbaEstado(
                  texto: p.modalidad == Modalidad.mesa
                      ? 'Mesa ${p.mesa}'
                      : p.horaRecojo != null
                      ? 'Llevar · ${hhmm(p.horaRecojo!)}'
                      : 'Para llevar',
                  icono: p.modalidad == Modalidad.mesa
                      ? Icons.table_restaurant_outlined
                      : Icons.shopping_bag_outlined,
                  destacado: true,
                ),
                const Spacer(),
                Text(
                  min < 1 ? 'ahora' : 'hace $min min',
                  style: TextStyle(
                    color: tarde ? c.terracota : c.atenuado,
                    fontWeight: tarde ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final i in p.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${i.cantidad}× ${i.nombre}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (i.opciones.isNotEmpty)
                        TextSpan(
                          text: '  ${i.opciones.join(' · ')}',
                          style: TextStyle(color: c.atenuado),
                        ),
                    ],
                  ),
                ),
              ),
            if (p.notas != null || p.sorbete) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.calido.withValues(alpha: .15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  [
                    if (p.notas != null) '“${p.notas}”',
                    if (p.sorbete) 'Con sorbete',
                  ].join(' · '),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                if (alDeshacer != null)
                  TextButton(
                    onPressed: alDeshacer,
                    child: const Text('Deshacer'),
                  ),
                const Spacer(),
                FilledButton(onPressed: alAvanzar, child: Text(accion)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
