import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/sesion.dart';

const _vendidos = ['pagado', 'en_preparacion', 'listo', 'entregado'];

class _Reporte {
  const _Reporte({
    required this.pedidos,
    required this.porDia,
    required this.top,
    required this.comisionMes,
  });
  final List<PedidoVivo> pedidos;
  final Map<String, (int ventas, int pedidos)> porDia;
  final List<(String, int)> top;
  final int comisionMes;
}

final _reporteProvider = FutureProvider<_Reporte>((ref) async {
  final local = ref.watch(localActivoProvider);
  final db = ref.watch(supabaseProvider);
  if (local == null) {
    return const _Reporte(pedidos: [], porDia: {}, top: [], comisionMes: 0);
  }
  final desde = ahoraEnLima()
      .subtract(const Duration(days: 30))
      .toIso8601String()
      .substring(0, 10);
  final filas = await db
      .from('pedidos')
      .select(
        'id, codigo, estado, modalidad, mesa, hora_recojo, total_cent, creado_en, dia, '
        'pedido_items(nombre, cantidad, unit_cent, opciones)',
      )
      .eq('local_id', local)
      .gte('dia', desde)
      .inFilter('estado', [..._vendidos, 'reembolsado'])
      .order('creado_en', ascending: false)
      .limit(1000);

  final porDia = <String, (int, int)>{};
  final conteo = <String, int>{};
  for (final f in filas) {
    if (!_vendidos.contains(f['estado'])) continue;
    final d = f['dia'] as String;
    final (v, n) = porDia[d] ?? (0, 0);
    porDia[d] = (v + (f['total_cent'] as num).toInt(), n + 1);
    for (final i in (f['pedido_items'] as List)) {
      final m = i as Map<String, dynamic>;
      conteo[m['nombre'] as String] =
          (conteo[m['nombre']] ?? 0) + (m['cantidad'] as num).toInt();
    }
  }
  final top = conteo.entries.map((e) => (e.key, e.value)).toList()
    ..sort((a, b) => b.$2.compareTo(a.$2));

  final mes = '${ahoraEnLima().toIso8601String().substring(0, 7)}-01';
  final com = await db
      .from('comisiones')
      .select('monto_cent')
      .eq('local_id', local)
      .gte('creado_en', mes)
      .neq('estado', 'devuelta');
  return _Reporte(
    pedidos: filas.map(PedidoVivo.fromMap).toList(),
    porDia: porDia,
    top: top.take(10).toList(),
    comisionMes: com.fold(0, (s, m) => s + (m['monto_cent'] as num).toInt()),
  );
});

class ReportesPage extends ConsumerWidget {
  const ReportesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.abba;
    return ref
        .watch(_reporteProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) =>
              const Center(child: Text('No se pudo cargar el reporte.')),
          data: (r) {
            final hoy = ahoraEnLima().toIso8601String().substring(0, 10);
            final (vHoy, nHoy) = r.porDia[hoy] ?? (0, 0);
            final v30 = r.porDia.values.fold(0, (s, x) => s + x.$1);
            final n30 = r.porDia.values.fold(0, (s, x) => s + x.$2);
            final dias = r.porDia.keys.toList()..sort();
            final maxDia = r.porDia.values.fold(
              1,
              (m, x) => x.$1 > m ? x.$1 : m,
            );

            return RefreshIndicator(
              onRefresh: () => ref.refresh(_reporteProvider.future),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      Text(
                        'Reportes',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Actualizar',
                        onPressed: () => ref.invalidate(_reporteProvider),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _Kpi('Ventas de hoy', soles(vHoy), '$nHoy pedidos'),
                      _Kpi('Últimos 30 días', soles(v30), '$n30 pedidos'),
                      _Kpi(
                        'Ticket promedio',
                        n30 == 0 ? '—' : soles(v30 ~/ n30),
                        'por pedido',
                      ),
                      _Kpi(
                        'Comisión del mes',
                        soles(r.comisionMes),
                        'S/ 0.20 por producto',
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Ventas por día',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  if (dias.isEmpty)
                    Text(
                      'Aún no hay ventas por la app.',
                      style: TextStyle(color: c.atenuado),
                    )
                  else
                    SizedBox(
                      height: 150,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final d in dias)
                            Expanded(
                              child: Tooltip(
                                message:
                                    '$d · ${soles(r.porDia[d]!.$1)} · ${r.porDia[d]!.$2} pedidos',
                                child: Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  height: 8 + 140 * r.porDia[d]!.$1 / maxDia,
                                  decoration: BoxDecoration(
                                    color: d == hoy ? c.terracota : c.marca,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(6),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 24),
                  const Text(
                    'Lo más vendido (30 días)',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  for (final (nombre, n) in r.top)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(nombre),
                      trailing: Text('$n'),
                    ),
                  const SizedBox(height: 24),
                  const Text(
                    'Pedidos recientes',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  for (final p in r.pedidos.take(40))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${p.codigo} · ${soles(p.totalCent)}'),
                      subtitle: Text(
                        '${p.modalidad == Modalidad.mesa ? 'Mesa ${p.mesa}' : 'Para llevar'} · '
                        '${p.productos} productos · ${p.estado.db.replaceAll('_', ' ')}',
                      ),
                      trailing: p.estado == EstadoPedido.reembolsado
                          ? null
                          : TextButton(
                              onPressed: () => _reembolsar(context, ref, p),
                              child: const Text('Reembolsar'),
                            ),
                    ),
                ],
              ),
            );
          },
        );
  }

  Future<void> _reembolsar(
    BuildContext context,
    WidgetRef ref,
    PedidoVivo p,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('¿Reembolsar ${p.codigo}?'),
        content: Text(
          'Se devolverán ${soles(p.totalCent)} al cliente. Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reembolsar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(supabaseProvider)
          .functions
          .invoke('reembolsar', body: {'pedido_id': p.id});
      ref.invalidate(_reporteProvider);
    } on FunctionException catch (e) {
      if (!context.mounted) return;
      final msg = e.details is Map ? (e.details as Map)['error'] : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$msg' == 'null' ? 'No se pudo reembolsar.' : '$msg'),
        ),
      );
    }
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi(this.titulo, this.valor, this.pie);
  final String titulo;
  final String valor;
  final String pie;

  @override
  Widget build(BuildContext context) {
    final c = context.abba;
    return SizedBox(
      width: 220,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: TextStyle(color: c.atenuado)),
              const SizedBox(height: 6),
              AbbaPrecio(valor, size: 26),
              Text(pie, style: TextStyle(color: c.atenuado, fontSize: 12.5)),
            ],
          ),
        ),
      ),
    );
  }
}
