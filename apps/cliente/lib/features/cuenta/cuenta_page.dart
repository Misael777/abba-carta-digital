import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/providers.dart';
import '../carrito/carrito.dart';

final _misPedidosProvider = FutureProvider<List<PedidoVivo>>((ref) {
  // Se recarga al entrar o salir de una cuenta.
  ref.watch(_usuarioProvider.select((u) => u.value?.id));
  return ref.watch(pedidosRepositorioProvider).misPedidos();
});

/// Usuario actual, reactivo a inicios y cierres de sesión (vuelta del OAuth).
final _usuarioProvider = StreamProvider<User?>((ref) async* {
  if (Entorno.modoDemo) {
    yield null;
    return;
  }
  final auth = Supabase.instance.client.auth;
  yield auth.currentUser;
  await for (final e in auth.onAuthStateChange) {
    yield e.session?.user;
  }
});

/// A dónde vuelve el navegador tras el login con Google/Apple.
String get _redireccionOAuth => kIsWeb
    ? '${Uri.base.origin}/cuenta'
    : 'pe.abba.abbacliente://login-callback/';

/// Cuenta opcional: historial, "Pide de nuevo", vincular correo y borrar cuenta.
class CuentaPage extends ConsumerWidget {
  const CuentaPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.abba;
    final pedidos = ref.watch(_misPedidosProvider);
    final usuario = ref.watch(_usuarioProvider).value;
    final anonimo = usuario?.isAnonymous ?? true;

    return Scaffold(
      appBar: AppBar(title: const Text('Mi cuenta')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    anonimo
                        ? 'Estás pidiendo como invitado'
                        : (usuario?.email ?? 'Cuenta'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    anonimo
                        ? 'Guarda tu correo para ver tus pedidos en cualquier celular.'
                        : 'Tus pedidos quedan guardados en tu cuenta.',
                    style: TextStyle(color: c.atenuado),
                  ),
                  if (anonimo && !Entorno.modoDemo) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.g_mobiledata, size: 28),
                      label: const Text('Continuar con Google'),
                      onPressed: () =>
                          _oauth(context, OAuthProvider.google, vincular: true),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.apple),
                      label: const Text('Continuar con Apple'),
                      onPressed: () =>
                          _oauth(context, OAuthProvider.apple, vincular: true),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.mail_outline),
                      label: const Text('Guardar mi correo'),
                      onPressed: () => _vincularCorreo(context),
                    ),
                    TextButton(
                      onPressed: () => _yaTengoCuenta(context),
                      child: const Text('¿Ya tienes cuenta? Inicia sesión'),
                    ),
                  ],
                  if (!anonimo && !Entorno.modoDemo) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => _cerrarSesion(context),
                      child: const Text('Cerrar sesión'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Tus pedidos',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          pedidos.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => const Text('No pudimos cargar tus pedidos.'),
            data: (lista) => lista.isEmpty
                ? Text(
                    'Aún no tienes pedidos.',
                    style: TextStyle(color: c.atenuado),
                  )
                : Column(
                    children: [
                      for (final p in lista)
                        Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            title: Text('${p.codigo} · ${soles(p.totalCent)}'),
                            subtitle: Text(
                              p.items
                                  .map((i) => '${i.cantidad}× ${i.nombre}')
                                  .join(', '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => context.push('/pedido/${p.id}'),
                            trailing: TextButton(
                              onPressed: () => _pedirDeNuevo(context, ref, p),
                              child: const Text('Pide de nuevo'),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 24),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.description_outlined),
            title: const Text('Términos, privacidad y Libro de Reclamaciones'),
            onTap: () => context.push('/legal'),
          ),
          if (!Entorno.modoDemo)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.delete_outline, color: c.terracota),
              title: Text(
                'Eliminar mi cuenta',
                style: TextStyle(color: c.terracota),
              ),
              onTap: () => _eliminar(context),
            ),
        ],
      ),
    );
  }

  /// Vuelve a armar el carrito con lo de un pedido anterior (si sigue en la carta).
  void _pedirDeNuevo(BuildContext context, WidgetRef ref, PedidoVivo p) {
    final carta = ref.read(cartaProvider).value;
    if (carta == null) return;
    final n = ref.read(carritoProvider.notifier);
    var agregados = 0;
    for (final i in p.items) {
      final prod = carta.productos
          .where((x) => x.uuid == i.productoId || x.id == i.productoId)
          .firstOrNull;
      if (prod == null || !prod.disponible) continue;
      final sel = {...prod.seleccionInicial, ...i.seleccion};
      if (validarSeleccion(prod, sel).isNotEmpty) continue;
      n.agregar(
        LineaPedido(producto: prod, cantidad: i.cantidad, seleccion: sel),
      );
      agregados++;
    }
    final faltan = p.items.length - agregados;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          faltan == 0
              ? 'Listo, armamos tu pedido de siempre.'
              : 'Agregamos $agregados. $faltan ya no están disponibles hoy.',
        ),
      ),
    );
    if (agregados > 0) context.push('/carrito');
  }

  /// Google o Apple. Con [vincular] la sesión de invitado se convierte en
  /// cuenta y conserva sus pedidos; si no, se entra a una cuenta existente.
  Future<void> _oauth(
    BuildContext context,
    OAuthProvider proveedor, {
    required bool vincular,
  }) async {
    final auth = Supabase.instance.client.auth;
    try {
      if (vincular) {
        await auth.linkIdentity(proveedor, redirectTo: _redireccionOAuth);
      } else {
        await auth.signInWithOAuth(proveedor, redirectTo: _redireccionOAuth);
      }
    } on AuthException catch (e) {
      if (!context.mounted) return;
      final yaExiste =
          e.code == 'identity_already_exists' ||
          e.message.toLowerCase().contains('already');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            yaExiste
                ? 'Esa cuenta ya existe: usa "¿Ya tienes cuenta? Inicia sesión".'
                : 'No se pudo iniciar sesión: ${e.message}',
          ),
        ),
      );
    }
  }

  Future<void> _yaTengoCuenta(BuildContext context) => showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Entra a tu cuenta para ver tus pedidos anteriores. '
              'Lo que pediste como invitado en este celular no se pasa a esa cuenta.',
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.g_mobiledata, size: 28),
              label: const Text('Entrar con Google'),
              onPressed: () {
                Navigator.pop(sheet);
                _oauth(context, OAuthProvider.google, vincular: false);
              },
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              icon: const Icon(Icons.apple),
              label: const Text('Entrar con Apple'),
              onPressed: () {
                Navigator.pop(sheet);
                _oauth(context, OAuthProvider.apple, vincular: false);
              },
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _cerrarSesion(BuildContext context) async {
    final auth = Supabase.instance.client.auth;
    await auth.signOut();
    // Se sigue pidiendo como invitado.
    await auth.signInAnonymously();
    if (context.mounted) context.go('/');
  }

  Future<void> _vincularCorreo(BuildContext context) async {
    final ctrl = TextEditingController();
    final email = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Guardar mi correo'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Correo'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctrl.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (email == null || !email.contains('@')) return;
    try {
      // Convierte la sesión de invitado en cuenta (Supabase envía un correo de confirmación).
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(email: email),
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Te enviamos un correo a $email para confirmar.'),
        ),
      );
    } on AuthException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _eliminar(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('¿Eliminar tu cuenta?'),
        content: const Text(
          'Se borrarán tus datos personales. Los comprobantes de tus compras se conservan '
          'sin tu nombre, como exige la ley.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final db = Supabase.instance.client;
    try {
      await db.functions.invoke('eliminar-cuenta');
      await db.auth.signOut();
      await db.auth.signInAnonymously();
      if (context.mounted) context.go('/');
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No pudimos eliminar la cuenta. Intenta de nuevo.'),
        ),
      );
    }
  }
}
