import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import 'widgets.dart';

class InicioPage extends ConsumerWidget {
  const InicioPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final carta = ref.watch(cartaProvider);
    return Scaffold(
      body: carta.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _Error(
          mensaje: 'No pudimos cargar la carta.',
          reintentar: () => ref.invalidate(cartaProvider),
        ),
        data: (c) => _Contenido(carta: c),
      ),
      bottomNavigationBar: const BarraCarrito(),
    );
  }
}

class _Contenido extends ConsumerWidget {
  const _Contenido({required this.carta});
  final Carta carta;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.abba;
    final catSel =
        ref.watch(categoriaProvider) ??
        (carta.categorias.isEmpty ? null : carta.categorias.first.id);
    final filtros = ref.watch(filtrosProvider);
    final categoria = carta.categorias.where((x) => x.id == catSel).firstOrNull;
    final productos = filtros.isEmpty
        ? carta.deCategoria(catSel ?? '')
        : carta.productos.where((p) => cumpleFiltros(p, filtros)).toList();
    final populares = carta.productos
        .where((p) => p.tiene('popular') && p.disponible)
        .take(6)
        .toList();

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: _Cabecera()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: _Buscador(onTap: () => context.push('/buscar')),
            ),
          ),
          if (populares.isNotEmpty && filtros.isEmpty)
            SliverToBoxAdapter(child: _Populares(populares)),
          SliverPersistentHeader(
            pinned: true,
            delegate: _Pestanas(
              carta: carta,
              seleccion: catSel,
              filtros: filtros,
              fondo: c.fondo,
            ),
          ),
          if (filtros.isEmpty && categoria?.resumen != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                child: Text(
                  categoria!.resumen!,
                  style: TextStyle(color: c.atenuado),
                ),
              ),
            ),
          if (productos.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'No hay productos con esos filtros.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.atenuado),
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            sliver: SliverList.separated(
              itemCount: productos.length,
              itemBuilder: (_, i) => ProductoTile(productos[i]),
              separatorBuilder: (_, _) => Divider(color: c.linea, height: 1),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cabecera extends ConsumerWidget {
  const _Cabecera();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.abba;
    final mesa = ref.watch(mesaProvider);
    final local = ref.watch(localProvider).value;
    final ahora = ahoraEnLima();
    final atiende = local?.atendiendo(ahora) ?? true;
    final cierre = local?.cierreHoy(ahora);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const AbbaWordmark(size: 38),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'Café con propósito',
                  style: TextStyle(color: c.atenuado),
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Mi cuenta y pedidos',
                onPressed: () => context.push('/cuenta'),
                icon: const Icon(Icons.person_outline),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AbbaEstado(
                texto: atiende
                    ? (cierre != null ? 'Abierto · hasta $cierre' : 'Abierto')
                    : 'Cerrado ahora',
                icono: Icons.circle,
                destacado: atiende,
              ),
              AbbaEstado(
                texto: mesa != null ? 'Mesa $mesa' : 'Para llevar',
                icono: mesa != null
                    ? Icons.table_restaurant_outlined
                    : Icons.shopping_bag_outlined,
              ),
              AbbaEstado(
                texto: 'Listo en ~${local?.minutosBase ?? 6} min',
                icono: Icons.schedule,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Buscador extends StatelessWidget {
  const _Buscador({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.abba;
    return Semantics(
      button: true,
      label: 'Buscar en la carta',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: c.superficie2,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(Icons.search, color: c.atenuado),
              const SizedBox(width: 10),
              Text(
                'Busca latte, matcha, cheesecake…',
                style: TextStyle(color: c.atenuado),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Populares extends StatelessWidget {
  const _Populares(this.productos);
  final List<Producto> productos;

  @override
  Widget build(BuildContext context) {
    final c = context.abba;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
          child: Text(
            'Lo más pedido',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        SizedBox(
          height: 196,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: productos.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final p = productos[i];
              return SizedBox(
                width: 140,
                child: InkWell(
                  onTap: () => context.push('/p/${p.id}'),
                  borderRadius: BorderRadius.circular(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 120,
                        width: 140,
                        child: FotoCarta(p.foto),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        p.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        soles(p.precioCent),
                        style: TextStyle(color: c.atenuado),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Pestañas de categorías + filtros, fijas al hacer scroll.
class _Pestanas extends SliverPersistentHeaderDelegate {
  _Pestanas({
    required this.carta,
    required this.seleccion,
    required this.filtros,
    required this.fondo,
  });
  final Carta carta;
  final String? seleccion;
  final Set<Filtro> filtros;
  final Color fondo;

  static const _alto = 112.0;

  @override
  double get minExtent => _alto;
  @override
  double get maxExtent => _alto;

  @override
  bool shouldRebuild(_Pestanas o) =>
      o.seleccion != seleccion || o.filtros != filtros || o.carta != carta;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    return Consumer(
      builder: (context, ref, _) => Container(
        color: fondo,
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          children: [
            SizedBox(
              height: 44,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                children: [
                  for (final cat in carta.categorias)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(cat.nombre),
                        selected: filtros.isEmpty && cat.id == seleccion,
                        showCheckmark: false,
                        onSelected: (_) {
                          ref.read(filtrosProvider.notifier).limpiar();
                          ref.read(categoriaProvider.notifier).elegir(cat.id);
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                children: [
                  for (final (f, txt, ic) in const [
                    (
                      Filtro.popular,
                      'Popular',
                      Icons.local_fire_department_outlined,
                    ),
                    (Filtro.economico, 'Hasta S/ 10', Icons.savings_outlined),
                    (Filtro.nuevo, 'Nuevo', Icons.auto_awesome_outlined),
                    (Filtro.frio, 'Helado', Icons.ac_unit),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        avatar: Icon(ic, size: 16),
                        label: Text(txt),
                        selected: filtros.contains(f),
                        showCheckmark: false,
                        onSelected: (_) =>
                            ref.read(filtrosProvider.notifier).alternar(f),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Error extends StatelessWidget {
  const _Error({required this.mensaje, required this.reintentar});
  final String mensaje;
  final VoidCallback reintentar;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(mensaje),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: reintentar, child: const Text('Reintentar')),
      ],
    ),
  );
}
