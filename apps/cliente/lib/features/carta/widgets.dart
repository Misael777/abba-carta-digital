import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../carrito/carrito.dart';

/// Foto de un producto desde R2, con fondo crema mientras carga.
class FotoCarta extends StatelessWidget {
  const FotoCarta(this.clave, {super.key, this.radio = 16, this.icono});
  final String? clave;
  final double radio;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    final c = context.abba;
    final url = Entorno.foto(clave);
    final vacio = Container(
      color: c.superficie2,
      alignment: Alignment.center,
      child: Icon(icono ?? Icons.coffee_outlined, color: c.atenuado),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radio),
      child: url == null
          ? vacio
          : Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => vacio,
              frameBuilder: (_, child, frame, sync) =>
                  sync || frame != null ? child : vacio,
            ),
    );
  }
}

/// Fila de producto en listas (inicio, categoría, búsqueda).
class ProductoTile extends ConsumerWidget {
  const ProductoTile(this.p, {super.key});
  final Producto p;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.abba;
    final agotado = !p.disponible;
    return Semantics(
      button: true,
      label: '${p.nombre}, ${soles(p.precioCent)}${agotado ? ', agotado' : ''}',
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => context.push('/p/${p.id}'),
        child: Opacity(
          opacity: agotado ? .55 : 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 92, height: 92, child: FotoCarta(p.foto)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              p.nombre,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (p.tiene('nuevo')) ...[
                            const SizedBox(width: 6),
                            _Etiqueta('Nuevo', c.terracota),
                          ],
                          if (p.tiene('frio')) ...[
                            const SizedBox(width: 4),
                            Icon(Icons.ac_unit, size: 14, color: c.atenuado),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        p.descripcion,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.atenuado, fontSize: 13.5),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          AbbaPrecio(soles(p.precioCent), size: 17),
                          const Spacer(),
                          if (agotado)
                            Text(
                              'Agotado hoy',
                              style: TextStyle(
                                color: c.terracota,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            )
                          else
                            _BotonMas(p),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "+" rápido: agrega directo si no hay opciones obligatorias; si las hay, abre el detalle.
class _BotonMas extends ConsumerWidget {
  const _BotonMas(this.p);
  final Producto p;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.abba;
    return SizedBox(
      width: 40,
      height: 40,
      child: IconButton.filled(
        tooltip: 'Agregar ${p.nombre}',
        style: IconButton.styleFrom(
          backgroundColor: c.marca,
          foregroundColor: c.sobreMarca,
        ),
        icon: const Icon(Icons.add, size: 20),
        onPressed: () {
          final requiere = p.grupos.any(
            (g) => g.obligatorio && g.seleccionInicial.isEmpty,
          );
          if (requiere) {
            context.push('/p/${p.id}');
            return;
          }
          ref
              .read(carritoProvider.notifier)
              .agregar(
                LineaPedido(
                  producto: p,
                  cantidad: 1,
                  seleccion: p.seleccionInicial,
                ),
              );
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('${p.nombre} al carrito'),
                duration: const Duration(seconds: 2),
              ),
            );
        },
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.texto, this.color);
  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      texto,
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800),
    ),
  );
}

/// Barra flotante del carrito: cantidad y total; lleva al carrito.
class BarraCarrito extends ConsumerWidget {
  const BarraCarrito({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final carrito = ref.watch(carritoProvider);
    final t = ref.watch(totalesProvider);
    if (carrito.vacio) return const SizedBox.shrink();
    final c = context.abba;
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: FilledButton(
        onPressed: () => context.push('/carrito'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(58)),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: c.sobreMarca.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text('${carrito.cantidad}'),
            ),
            const SizedBox(width: 12),
            const Text('Ver mi pedido'),
            const Spacer(),
            Text(soles(t.subtotalCent)),
          ],
        ),
      ),
    );
  }
}

/// Selector de cantidad − n +.
class Cantidad extends StatelessWidget {
  const Cantidad({
    super.key,
    required this.valor,
    required this.alCambiar,
    this.minimo = 1,
  });
  final int valor;
  final int minimo;
  final ValueChanged<int> alCambiar;

  @override
  Widget build(BuildContext context) {
    final c = context.abba;
    return Container(
      decoration: BoxDecoration(
        color: c.superficie2,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Menos',
            onPressed: valor > minimo ? () => alCambiar(valor - 1) : null,
            icon: Icon(
              valor == 1 && minimo == 0 ? Icons.delete_outline : Icons.remove,
            ),
          ),
          Text(
            '$valor',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          IconButton(
            tooltip: 'Más',
            onPressed: valor < 20 ? () => alCambiar(valor + 1) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
