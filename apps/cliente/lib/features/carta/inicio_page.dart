import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/router.dart';

/// Inicio de la app. En el Sprint 1 se conecta a la carta real en Supabase.
class InicioPage extends ConsumerWidget {
  const InicioPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mesa = ref.watch(mesaProvider);
    final c = context.abba;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            const AbbaWordmark(size: 40),
            const SizedBox(height: 4),
            Text('Café con propósito', style: TextStyle(color: c.atenuado)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                const AbbaEstado(
                  texto: 'Abierto',
                  icono: Icons.circle,
                  destacado: true,
                ),
                AbbaEstado(
                  texto: mesa != null ? 'Mesa $mesa' : 'Para llevar',
                  icono: mesa != null
                      ? Icons.table_restaurant_outlined
                      : Icons.shopping_bag_outlined,
                ),
                const AbbaEstado(
                  texto: 'Listo en ~6 min',
                  icono: Icons.schedule,
                ),
              ],
            ),
            const SizedBox(height: 28),
            Text(
              '¿Qué se te antoja hoy?',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'La carta llega en el Sprint 1.',
              style: TextStyle(color: c.atenuado),
            ),
          ],
        ),
      ),
    );
  }
}
