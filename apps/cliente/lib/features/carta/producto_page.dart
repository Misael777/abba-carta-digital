import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../carrito/carrito.dart';
import 'widgets.dart';

/// Detalle de producto con opciones, extras y cantidad.
class ProductoPage extends ConsumerStatefulWidget {
  const ProductoPage({super.key, required this.productoId});
  final String productoId;

  @override
  ConsumerState<ProductoPage> createState() => _ProductoPageState();
}

class _ProductoPageState extends ConsumerState<ProductoPage> {
  Map<String, Set<String>>? _sel;
  int _cant = 1;

  @override
  Widget build(BuildContext context) {
    final carta = ref.watch(cartaProvider).value;
    final p = carta?.producto(widget.productoId);
    if (carta == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (p == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(
          child: Text('Este producto ya no está en la carta.'),
        ),
      );
    }
    final sel = _sel ??= p.seleccionInicial;
    final errores = validarSeleccion(p, sel);
    final unit = precioUnitario(p, sel);
    final c = context.abba;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: IconButton.filledTonal(
                tooltip: 'Volver',
                onPressed: () => context.pop(),
                icon: const Icon(Icons.arrow_back),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: FotoCarta(p.foto, radio: 0),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            sliver: SliverList.list(
              children: [
                Text(
                  p.nombre,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                AbbaPrecio(soles(p.precioCent), size: 20),
                const SizedBox(height: 10),
                Text(
                  p.descripcion,
                  style: TextStyle(color: c.atenuado, height: 1.4),
                ),
                const SizedBox(height: 6),
                Text(
                  'Listo en ~${p.minutosPrep} min',
                  style: TextStyle(color: c.atenuado, fontSize: 13),
                ),
                if (!p.disponible) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Agotado por hoy',
                    style: TextStyle(
                      color: c.terracota,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
                for (final g in p.grupos) ...[
                  const SizedBox(height: 22),
                  _Grupo(
                    grupo: g,
                    seleccion: sel[g.id] ?? const {},
                    falta: errores.any((e) => e.grupoId == g.id),
                    alCambiar: (s) => setState(() => sel[g.id] = s),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          children: [
            Cantidad(valor: _cant, alCambiar: (v) => setState(() => _cant = v)),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                ),
                onPressed: !p.disponible || errores.isNotEmpty
                    ? null
                    : () {
                        ref
                            .read(carritoProvider.notifier)
                            .agregar(
                              LineaPedido(
                                producto: p,
                                cantidad: _cant,
                                seleccion: {
                                  for (final e in sel.entries)
                                    e.key: {...e.value},
                                },
                              ),
                            );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('$_cant× ${p.nombre} al carrito'),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                        context.pop();
                      },
                child: Text(
                  !p.disponible
                      ? 'Agotado'
                      : errores.isNotEmpty
                      ? errores.first.mensaje
                      : 'Agregar ${soles(unit * _cant)}',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Grupo extends StatelessWidget {
  const _Grupo({
    required this.grupo,
    required this.seleccion,
    required this.falta,
    required this.alCambiar,
  });
  final GrupoOpcion grupo;
  final Set<String> seleccion;
  final bool falta;
  final ValueChanged<Set<String>> alCambiar;

  @override
  Widget build(BuildContext context) {
    final c = context.abba;
    final una = grupo.tipo == TipoGrupo.una;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              grupo.titulo,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 8),
            if (grupo.obligatorio)
              Text(
                'Obligatorio',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: falta ? c.terracota : c.atenuado,
                ),
              )
            else if (!una)
              Text(
                'Opcional',
                style: TextStyle(fontSize: 12, color: c.atenuado),
              ),
          ],
        ),
        if (grupo.subtitulo != null)
          Text(
            grupo.subtitulo!,
            style: TextStyle(color: c.atenuado, fontSize: 13),
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in grupo.opciones)
              ChoiceChip(
                showCheckmark: !una,
                label: Text(
                  o.extraCent > 0
                      ? '${o.nombre}  ${extraCorto(o.extraCent)}'
                      : o.nombre,
                ),
                tooltip: o.subtitulo,
                selected: seleccion.contains(o.id),
                onSelected: o.agotada
                    ? null
                    : (on) {
                        if (una) {
                          alCambiar(
                            on ? {o.id} : (grupo.obligatorio ? seleccion : {}),
                          );
                        } else {
                          alCambiar(
                            on
                                ? {...seleccion, o.id}
                                : ({...seleccion}..remove(o.id)),
                          );
                        }
                      },
              ),
          ],
        ),
      ],
    );
  }
}
