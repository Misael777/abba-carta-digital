import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../app/sesion.dart';

/// Carta completa (incluye inactivos: el staff los ve por RLS).
final cartaAdminProvider = FutureProvider<(List<Categoria>, List<Producto>)>((
  ref,
) async {
  final local = ref.watch(localActivoProvider);
  if (local == null) return (const <Categoria>[], const <Producto>[]);
  final db = ref.watch(supabaseProvider);
  final cats =
      (await db.from('categorias').select().eq('local_id', local))
          .map(Categoria.fromMap)
          .toList()
        ..sort((a, b) => a.orden.compareTo(b.orden));
  final mapa = {for (final c in cats) c.uuid!: c.id};
  final prods =
      (await db
              .from('productos')
              .select('*, grupos_opcion(*, opciones(*))')
              .eq('local_id', local))
          .map((m) => Producto.fromMap(m, categorias: mapa))
          .toList()
        ..sort((a, b) => a.orden.compareTo(b.orden));
  return (cats, prods);
});

class CartaAdminPage extends ConsumerWidget {
  const CartaAdminPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(cartaAdminProvider);
    final admin = ref.watch(perfilProvider).value?.esAdmin ?? false;
    final c = context.abba;
    return datos.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Center(child: Text('No se pudo cargar la carta.')),
      data: (d) {
        final (cats, prods) = d;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Carta', style: Theme.of(context).textTheme.headlineSmall),
            Text(
              admin
                  ? 'Edita precios, fotos y disponibilidad. Los cambios se ven al instante en la app.'
                  : 'Marca lo que se acabó hoy. Se ve al instante en la app.',
              style: TextStyle(color: c.atenuado),
            ),
            for (final cat in cats) ...[
              const SizedBox(height: 20),
              Text(
                cat.nombre,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              for (final p in prods.where((p) => p.categoriaId == cat.id))
                _FilaProducto(p: p, admin: admin),
            ],
          ],
        );
      },
    );
  }
}

class _FilaProducto extends ConsumerWidget {
  const _FilaProducto({required this.p, required this.admin});
  final Producto p;
  final bool admin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.abba;
    final url = Entorno.foto(p.foto);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 48,
            height: 48,
            child: url == null
                ? ColoredBox(color: c.superficie2)
                : Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => ColoredBox(color: c.superficie2),
                  ),
          ),
        ),
        title: Text(
          p.nombre,
          style: TextStyle(
            decoration: p.activo ? null : TextDecoration.lineThrough,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          '${soles(p.precioCent)}${p.activo ? '' : ' · oculto'}${p.agotado ? ' · agotado hoy' : ''}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Tooltip(
              message: p.agotado ? 'Marcar disponible' : 'Marcar agotado',
              child: Switch(
                value: !p.agotado,
                onChanged: (disponible) async {
                  await ref
                      .read(supabaseProvider)
                      .rpc(
                        'marcar_agotado',
                        params: {
                          'p_producto': p.uuid,
                          'p_agotado': !disponible,
                        },
                      );
                  ref.invalidate(cartaAdminProvider);
                },
              ),
            ),
            if (admin)
              IconButton(
                tooltip: 'Editar',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => _EditarProducto(p: p),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _EditarProducto extends ConsumerStatefulWidget {
  const _EditarProducto({required this.p});
  final Producto p;

  @override
  ConsumerState<_EditarProducto> createState() => _EditarProductoState();
}

class _EditarProductoState extends ConsumerState<_EditarProducto> {
  late final _nombre = TextEditingController(text: widget.p.nombre);
  late final _desc = TextEditingController(text: widget.p.descripcion);
  late final _precio = TextEditingController(
    text: (widget.p.precioCent / 100).toStringAsFixed(2),
  );
  late bool _activo = widget.p.activo;
  late String? _foto = widget.p.foto;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    _desc.dispose();
    _precio.dispose();
    super.dispose();
  }

  Future<void> _subirFoto() async {
    final r = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    final f = r?.files.single;
    if (f == null || f.bytes == null) return;
    if (f.size > 2 * 1024 * 1024) {
      setState(() => _error = 'La foto debe pesar menos de 2 MB.');
      return;
    }
    final ext = (f.extension ?? '').toLowerCase();
    final tipo = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    setState(() => _guardando = true);
    try {
      final firma = await ref
          .read(supabaseProvider)
          .functions
          .invoke('r2-firmar-subida', body: {'tipo': tipo});
      final d = firma.data as Map<String, dynamic>;
      final put = await http.put(
        Uri.parse(d['url'] as String),
        headers: {'Content-Type': tipo},
        body: f.bytes,
      );
      if (put.statusCode >= 300) throw Exception('R2 ${put.statusCode}');
      setState(() => _foto = d['clave'] as String);
    } catch (_) {
      setState(() => _error = 'No se pudo subir la foto.');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _guardar() async {
    final precio = double.tryParse(_precio.text.replaceAll(',', '.'));
    if (_nombre.text.trim().isEmpty || precio == null || precio < 0) {
      setState(() => _error = 'Revisa el nombre y el precio.');
      return;
    }
    setState(() => _guardando = true);
    try {
      await ref
          .read(supabaseProvider)
          .from('productos')
          .update({
            'nombre': _nombre.text.trim(),
            'descripcion': _desc.text.trim(),
            'precio_cent': (precio * 100).round(),
            'activo': _activo,
            'foto': _foto,
          })
          .eq('id', widget.p.uuid!);
      ref.invalidate(cartaAdminProvider);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      setState(() => _error = 'No se pudo guardar.');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final url = Entorno.foto(_foto);
    return AlertDialog(
      title: const Text('Editar producto'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (url != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: Image.network(url, fit: BoxFit.cover),
                  ),
                ),
              TextButton.icon(
                onPressed: _guardando ? null : _subirFoto,
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Cambiar foto'),
              ),
              TextField(
                controller: _nombre,
                decoration: const InputDecoration(labelText: 'Nombre'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _desc,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Descripción'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _precio,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Precio',
                  prefixText: 'S/ ',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Visible en la carta'),
                value: _activo,
                onChanged: (v) => setState(() => _activo = v),
              ),
              if (_error != null)
                Text(_error!, style: TextStyle(color: context.abba.terracota)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: Text(_guardando ? 'Guardando…' : 'Guardar'),
        ),
      ],
    );
  }
}
