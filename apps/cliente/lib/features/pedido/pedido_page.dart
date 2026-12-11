import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../data/push.dart';

final _pedidoProvider = StreamProvider.family<PedidoVivo, String>(
  (ref, id) => ref.watch(pedidosRepositorioProvider).seguir(id),
);

/// Seguimiento del pedido en tiempo real.
class PedidoPage extends ConsumerWidget {
  const PedidoPage({super.key, required this.pedidoId});
  final String pedidoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.abba;
    final async = ref.watch(_pedidoProvider(pedidoId));
    final local = ref.watch(localProvider).value;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Tu pedido'),
        actions: [
          TextButton(
            onPressed: () => context.go('/'),
            child: const Text('Volver a la carta'),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('No encontramos este pedido.')),
        data: (p) {
          final mesa = p.modalidad == Modalidad.mesa;
          final paso = p.estado.paso;
          if (p.estado == EstadoPedido.pagado ||
              p.estado == EstadoPedido.enPreparacion) {
            // Tras pagar es cuando tiene sentido pedir permiso de avisos.
            ref.watch(avisosPushProvider);
          }
          final titulo = switch (p.estado) {
            EstadoPedido.pagoPendiente ||
            EstadoPedido.creado => 'Esperando confirmación del pago…',
            EstadoPedido.pagado => '¡Pedido recibido!',
            EstadoPedido.enPreparacion => 'Preparando tu pedido ☕',
            EstadoPedido.listo =>
              mesa ? '¡Va en camino a tu mesa!' : '¡Listo para recoger!',
            EstadoPedido.entregado => '¡Que lo disfrutes!',
            EstadoPedido.cancelado => 'Pedido cancelado',
            EstadoPedido.reembolsado => 'Pedido reembolsado',
          };
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Center(
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: c.marcaSuave,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    paso < 0
                        ? Icons.close
                        : (paso >= 2 ? Icons.check : Icons.coffee),
                    size: 40,
                    color: c.marcaProfunda,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                titulo,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                mesa
                    ? 'Llega a tu mesa ${p.mesa} en ~${local?.minutosBase ?? 6} min'
                    : 'Recoges en la barra con tu código',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.atenuado),
              ),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      Text('Tu código', style: TextStyle(color: c.atenuado)),
                      AbbaPrecio(p.codigo, size: 40),
                      Text(
                        mesa
                            ? 'Para la mesa ${p.mesa}'
                            : 'Muéstralo en la barra',
                        style: TextStyle(color: c.atenuado),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (paso >= 0)
                _LineaTiempo(
                  paso: paso,
                  pasos: [
                    'Recibido',
                    'En preparación',
                    mesa ? 'En camino a tu mesa' : 'Listo para recoger',
                  ],
                ),
              const SizedBox(height: 20),
              for (final i in p.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Text(
                        '${i.cantidad}× ',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Expanded(child: Text(i.nombre)),
                      Text(soles(i.unitCent * i.cantidad)),
                    ],
                  ),
                ),
              const Divider(height: 24),
              Row(
                children: [
                  const Text(
                    'Total pagado',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  AbbaPrecio(soles(p.totalCent)),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LineaTiempo extends StatelessWidget {
  const _LineaTiempo({required this.paso, required this.pasos});
  final int paso;
  final List<String> pasos;

  @override
  Widget build(BuildContext context) {
    final c = context.abba;
    return Column(
      children: [
        for (var i = 0; i < pasos.length; i++)
          Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 28,
                height: 28,
                margin: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= paso ? c.marca : c.superficie2,
                ),
                child: i <= paso
                    ? Icon(Icons.check, size: 16, color: c.sobreMarca)
                    : null,
              ),
              const SizedBox(width: 12),
              Text(
                pasos[i],
                style: TextStyle(
                  fontWeight: i == paso ? FontWeight.w800 : FontWeight.w500,
                  color: i <= paso ? c.texto : c.atenuado,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
