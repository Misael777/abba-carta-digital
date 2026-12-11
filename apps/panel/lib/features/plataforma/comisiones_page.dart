import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/sesion.dart';

class _Mes {
  int cobrada = 0;
  int pendiente = 0;
  int devuelta = 0;
  int productos = 0;
}

final _comisionesProvider =
    FutureProvider<(Map<String, _Mes>, List<Map<String, dynamic>>)>((
      ref,
    ) async {
      final db = ref.watch(supabaseProvider);
      final desde = DateTime.now()
          .toUtc()
          .subtract(const Duration(days: 370))
          .toIso8601String();
      final filas = await db
          .from('comisiones')
          .select('monto_cent, productos, estado, creado_en, local_id')
          .gte('creado_en', desde)
          .order('creado_en', ascending: false)
          .limit(10000);
      final meses = <String, _Mes>{};
      for (final f in filas) {
        final mes = ahoraEnLima(
          DateTime.parse(f['creado_en'] as String).toUtc(),
        ).toIso8601String().substring(0, 7);
        final m = meses.putIfAbsent(mes, _Mes.new);
        final monto = (f['monto_cent'] as num).toInt();
        switch (f['estado']) {
          case 'cobrada':
            m.cobrada += monto;
            m.productos += (f['productos'] as num).toInt();
          case 'pendiente':
            m.pendiente += monto;
            m.productos += (f['productos'] as num).toInt();
          default:
            m.devuelta += monto;
        }
      }
      final liq = await db
          .from('liquidaciones')
          .select()
          .order('periodo', ascending: false)
          .limit(24);
      return (meses, liq);
    });

/// Solo para el rol plataforma (nosotros): lo que gana el producto.
class ComisionesPage extends ConsumerWidget {
  const ComisionesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.abba;
    return ref
        .watch(_comisionesProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => const Center(
            child: Text('No se pudieron cargar las comisiones.'),
          ),
          data: (d) {
            final (meses, liq) = d;
            final claves = meses.keys.toList()..sort((a, b) => b.compareTo(a));
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Comisiones',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(
                  'S/ 0.20 por producto vendido por la app. "Cobrada" = separada automáticamente en el pago; '
                  '"Pendiente" = se cobra en la liquidación mensual (Plan B).',
                  style: TextStyle(color: c.atenuado),
                ),
                const SizedBox(height: 12),
                if (claves.isEmpty)
                  Text(
                    'Aún no hay comisiones.',
                    style: TextStyle(color: c.atenuado),
                  ),
                for (final k in claves)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      title: Text(
                        k,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        '${meses[k]!.productos} productos · cobrada ${soles(meses[k]!.cobrada)} · '
                        'pendiente ${soles(meses[k]!.pendiente)} · devuelta ${soles(meses[k]!.devuelta)}',
                      ),
                      trailing: AbbaPrecio(
                        soles(meses[k]!.cobrada + meses[k]!.pendiente),
                        size: 20,
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                const Text(
                  'Liquidaciones (Plan B)',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                if (liq.isEmpty)
                  Text(
                    'Sin liquidaciones.',
                    style: TextStyle(color: c.atenuado),
                  ),
                for (final l in liq)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${l['periodo']}'.substring(0, 7)),
                    subtitle: Text('${l['productos']} productos'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(soles((l['monto_cent'] as num).toInt())),
                        const SizedBox(width: 8),
                        AbbaEstado(
                          texto: l['pagada'] == true ? 'Pagada' : 'Por cobrar',
                          destacado: l['pagada'] == true,
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        );
  }
}
