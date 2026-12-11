import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../carta/widgets.dart';
import 'carrito.dart';

class CarritoPage extends ConsumerWidget {
  const CarritoPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.abba;
    final carrito = ref.watch(carritoProvider);
    final t = ref.watch(totalesProvider);
    final mesa = ref.watch(mesaProvider);
    final local = ref.watch(localProvider).value;
    final n = ref.read(carritoProvider.notifier);

    if (carrito.vacio) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tu pedido')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.coffee_outlined, size: 48, color: c.atenuado),
              const SizedBox(height: 12),
              const Text('Tu pedido está vacío'),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => context.go('/'),
                child: const Text('Ver la carta'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tu pedido'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(22),
          child: Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                carrito.modalidad == Modalidad.mesa && mesa != null
                    ? 'Te lo llevamos a la mesa $mesa'
                    : 'Recoges en la barra · ${local?.nombre ?? 'Abba'}',
                style: TextStyle(color: c.atenuado),
              ),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          if (mesa != null)
            SegmentedButton<Modalidad>(
              segments: const [
                ButtonSegment(
                  value: Modalidad.mesa,
                  label: Text('En mi mesa'),
                  icon: Icon(Icons.table_restaurant_outlined),
                ),
                ButtonSegment(
                  value: Modalidad.llevar,
                  label: Text('Para llevar'),
                  icon: Icon(Icons.shopping_bag_outlined),
                ),
              ],
              selected: {carrito.modalidad},
              onSelectionChanged: (s) => n.modalidad(s.first),
            ),
          if (carrito.modalidad == Modalidad.llevar) ...[
            const SizedBox(height: 16),
            _HoraRecojo(local: local),
          ],
          const SizedBox(height: 8),
          for (var i = 0; i < carrito.lineas.length; i++)
            _Linea(
              linea: carrito.lineas[i],
              alCambiar: (v) {
                if (v == 0) {
                  final deshacer = n.quitar(i);
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          '${carrito.lineas[i].producto.nombre} quitado',
                        ),
                        action: SnackBarAction(
                          label: 'Deshacer',
                          onPressed: deshacer,
                        ),
                      ),
                    );
                } else {
                  n.cambiarCantidad(i, v);
                }
              },
            ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => context.go('/'),
            icon: const Icon(Icons.add),
            label: const Text('Agregar algo más'),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Necesito sorbete'),
            subtitle: const Text('Gracias por cuidar la creación 🌱'),
            value: carrito.sorbete,
            onChanged: n.sorbete,
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: carrito.notas,
            maxLength: 280,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Notas para la barra',
              hintText: 'Ej.: el latte bien caliente, por favor',
            ),
            onChanged: n.notas,
          ),
          const SizedBox(height: 8),
          _Fila('Subtotal', soles(t.subtotalCent)),
          if (t.empaqueCent > 0)
            _Fila('Empaque para llevar', soles(t.empaqueCent)),
          const Divider(height: 24),
          _Fila('Total', soles(t.totalCent), fuerte: true),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: () => context.push('/pagar'),
          child: Row(
            children: [
              const Text('Continuar al pago'),
              const Spacer(),
              Text(soles(t.totalCent)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Linea extends StatelessWidget {
  const _Linea({required this.linea, required this.alCambiar});
  final LineaPedido linea;
  final ValueChanged<int> alCambiar;

  @override
  Widget build(BuildContext context) {
    final c = context.abba;
    final opciones = [
      for (final g in linea.producto.grupos)
        for (final id in linea.seleccion[g.id] ?? const <String>{})
          if (g.opcion(id) case final o?)
            if (!o.porDefecto) o.nombre,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: FotoCarta(linea.producto.foto),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  linea.producto.nombre,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (opciones.isNotEmpty)
                  Text(
                    opciones.join(' · '),
                    style: TextStyle(color: c.atenuado, fontSize: 13),
                  ),
                const SizedBox(height: 4),
                Text(soles(linea.totalCent)),
              ],
            ),
          ),
          Cantidad(valor: linea.cantidad, minimo: 0, alCambiar: alCambiar),
        ],
      ),
    );
  }
}

class _HoraRecojo extends ConsumerWidget {
  const _HoraRecojo({required this.local});
  final InfoLocal? local;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sel = ref.watch(carritoProvider).horaRecojo;
    final minimo = local?.minutosBase ?? 6;
    // Lo antes posible + bloques de 15 min dentro del horario de hoy.
    final ahora = DateTime.now();
    final base = ahora.add(Duration(minutes: minimo + 9));
    final inicio = DateTime(
      base.year,
      base.month,
      base.day,
      base.hour,
      (base.minute ~/ 15 + 1) * 15,
    );
    final cierre = local?.cierreHoy(ahoraEnLima());
    final opciones = <DateTime>[];
    for (var i = 0; i < 6; i++) {
      final h = inicio.add(Duration(minutes: 15 * i));
      if (cierre != null) {
        final p = cierre.split(':');
        final lim = DateTime(
          h.year,
          h.month,
          h.day,
          int.parse(p[0]),
          int.parse(p[1]),
        );
        if (!h.isBefore(lim)) break;
      }
      opciones.add(h);
    }
    String hhmm(DateTime d) =>
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '¿Cuándo lo recoges?',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text('Lo antes posible (~$minimo min)'),
              selected: sel == null,
              onSelected: (_) =>
                  ref.read(carritoProvider.notifier).horaRecojo(null),
            ),
            for (final h in opciones)
              ChoiceChip(
                label: Text(hhmm(h)),
                selected: sel == h,
                onSelected: (_) =>
                    ref.read(carritoProvider.notifier).horaRecojo(h),
              ),
          ],
        ),
      ],
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.a, this.b, {this.fuerte = false});
  final String a;
  final String b;
  final bool fuerte;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Text(
          a,
          style: TextStyle(
            fontWeight: fuerte ? FontWeight.w800 : FontWeight.w500,
            fontSize: fuerte ? 18 : 15,
          ),
        ),
        const Spacer(),
        fuerte ? AbbaPrecio(b, size: 20) : Text(b),
      ],
    ),
  );
}
