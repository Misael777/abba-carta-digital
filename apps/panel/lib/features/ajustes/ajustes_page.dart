import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/sesion.dart';

final _localProvider = FutureProvider<InfoLocal?>((ref) async {
  final id = ref.watch(localActivoProvider);
  if (id == null) return null;
  final m = await ref
      .watch(supabaseProvider)
      .from('locales')
      .select(
        'id, nombre, direccion, horario, abierto, minutos_base, empaque_cent',
      )
      .eq('id', id)
      .single();
  return InfoLocal.fromMap(m);
});

final _pasarelaProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final id = ref.watch(localActivoProvider);
  if (id == null) return null;
  final r = await ref
      .watch(supabaseProvider)
      .rpc('estado_pasarela', params: {'p_local': id});
  return r as Map<String, dynamic>?;
});

const _dias = [
  ('lun', 'Lunes'),
  ('mar', 'Martes'),
  ('mie', 'Miércoles'),
  ('jue', 'Jueves'),
  ('vie', 'Viernes'),
  ('sab', 'Sábado'),
  ('dom', 'Domingo'),
];

class AjustesPage extends ConsumerWidget {
  const AjustesPage({super.key});

  Future<void> _guardar(WidgetRef ref, Map<String, dynamic> cambios) async {
    await ref
        .read(supabaseProvider)
        .from('locales')
        .update(cambios)
        .eq('id', ref.read(localActivoProvider)!);
    ref.invalidate(_localProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.abba;
    final local = ref.watch(_localProvider);
    return local.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) =>
          const Center(child: Text('No se pudieron cargar los ajustes.')),
      data: (l) {
        if (l == null) return const Center(child: Text('Sin local asignado.'));
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Ajustes', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            Card(
              child: SwitchListTile(
                title: const Text('Recibir pedidos ahora'),
                subtitle: Text(
                  l.abierto
                      ? 'La app acepta pedidos dentro del horario.'
                      : 'Pausado: nadie puede pedir aunque estén en horario.',
                  style: TextStyle(color: c.atenuado),
                ),
                value: l.abierto,
                onChanged: (v) => _guardar(ref, {'abierto': v}),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Horario',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            Card(
              child: Column(
                children: [
                  for (final (k, nombre) in _dias)
                    _FilaHorario(
                      nombre: nombre,
                      rango: l.horario[k],
                      alCambiar: (r) => _guardar(ref, {
                        'horario': {...l.horario, k: r},
                      }),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Tiempos y empaque',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            Card(
              child: Column(
                children: [
                  ListTile(
                    title: const Text('Tiempo de preparación base'),
                    subtitle: Text('${l.minutosBase} min'),
                    trailing: _Mas(
                      onMenos: l.minutosBase > 1
                          ? () => _guardar(ref, {
                              'minutos_base': l.minutosBase - 1,
                            })
                          : null,
                      onMas: () =>
                          _guardar(ref, {'minutos_base': l.minutosBase + 1}),
                    ),
                  ),
                  ListTile(
                    title: const Text('Empaque para llevar'),
                    subtitle: Text(soles(l.empaqueCent)),
                    trailing: _Mas(
                      onMenos: l.empaqueCent >= 50
                          ? () => _guardar(ref, {
                              'empaque_cent': l.empaqueCent - 50,
                            })
                          : null,
                      onMas: () =>
                          _guardar(ref, {'empaque_cent': l.empaqueCent + 50}),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Cobros',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const _Pasarela(),
          ],
        );
      },
    );
  }
}

class _Mas extends StatelessWidget {
  const _Mas({required this.onMas, this.onMenos});
  final VoidCallback onMas;
  final VoidCallback? onMenos;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(onPressed: onMenos, icon: const Icon(Icons.remove)),
      IconButton(onPressed: onMas, icon: const Icon(Icons.add)),
    ],
  );
}

class _FilaHorario extends StatelessWidget {
  const _FilaHorario({
    required this.nombre,
    required this.rango,
    required this.alCambiar,
  });
  final String nombre;
  final List<String>? rango;
  final ValueChanged<List<String>?> alCambiar;

  Future<String?> _hora(BuildContext context, String actual) async {
    final p = actual.split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])),
    );
    if (t == null) return null;
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final abre = rango != null && rango!.length == 2;
    return ListTile(
      title: Text(nombre),
      subtitle: Text(abre ? '${rango![0]} – ${rango![1]}' : 'Cerrado'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (abre) ...[
            TextButton(
              onPressed: () async {
                final h = await _hora(context, rango![0]);
                if (h != null) alCambiar([h, rango![1]]);
              },
              child: const Text('Abre'),
            ),
            TextButton(
              onPressed: () async {
                final h = await _hora(context, rango![1]);
                if (h != null) alCambiar([rango![0], h]);
              },
              child: const Text('Cierra'),
            ),
          ],
          Switch(
            value: abre,
            onChanged: (v) => alCambiar(v ? ['15:00', '21:30'] : null),
          ),
        ],
      ),
    );
  }
}

class _Pasarela extends ConsumerStatefulWidget {
  const _Pasarela();

  @override
  ConsumerState<_Pasarela> createState() => _PasarelaState();
}

class _PasarelaState extends ConsumerState<_Pasarela> {
  final _sk = TextEditingController();
  final _pk = TextEditingController();
  String? _msg;

  @override
  void dispose() {
    _sk.dispose();
    _pk.dispose();
    super.dispose();
  }

  Future<void> _conectarMp() async {
    try {
      final r = await ref
          .read(supabaseProvider)
          .functions
          .invoke('mp-conectar');
      await launchUrl(
        Uri.parse((r.data as Map)['url'] as String),
        webOnlyWindowName: '_self',
      );
    } catch (_) {
      setState(() => _msg = 'No se pudo iniciar la conexión con Mercado Pago.');
    }
  }

  Future<void> _guardarCulqi() async {
    try {
      await ref
          .read(supabaseProvider)
          .functions
          .invoke(
            'culqi-conectar',
            body: {
              'llave_secreta': _sk.text.trim(),
              'llave_publica': _pk.text.trim(),
            },
          );
      _sk.clear();
      ref.invalidate(_pasarelaProvider);
      setState(() => _msg = 'Culqi conectado.');
    } on FunctionException catch (e) {
      setState(
        () => _msg = e.details is Map
            ? '${(e.details as Map)['error']}'
            : 'No se pudo guardar.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.abba;
    final estado = ref.watch(_pasarelaProvider).value;
    final conectada = estado?['conectada'] == true;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  conectada ? Icons.check_circle : Icons.error_outline,
                  color: conectada ? c.ok : c.terracota,
                ),
                const SizedBox(width: 8),
                Text(
                  conectada
                      ? 'Conectado a ${estado?['pasarela'] == 'culqi' ? 'Culqi' : 'Mercado Pago'}'
                      : 'Pagos sin configurar',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'El dinero de cada venta llega directo a la cuenta de Abba. Las llaves se guardan cifradas.',
              style: TextStyle(color: c.atenuado),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _conectarMp,
              icon: const Icon(Icons.link),
              label: const Text('Conectar Mercado Pago'),
            ),
            const SizedBox(height: 16),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Usar Culqi'),
              children: [
                TextField(
                  controller: _pk,
                  decoration: const InputDecoration(
                    labelText: 'Llave pública (pk_...)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _sk,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Llave secreta (sk_...)',
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _guardarCulqi,
                    child: const Text('Guardar Culqi'),
                  ),
                ),
              ],
            ),
            if (_msg != null) Text(_msg!, style: TextStyle(color: c.atenuado)),
          ],
        ),
      ),
    );
  }
}
