import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'sesion.dart';

class _Seccion {
  const _Seccion(this.ruta, this.titulo, this.icono, {this.roles = Rol.values});
  final String ruta;
  final String titulo;
  final IconData icono;
  final List<Rol> roles;
}

const _secciones = [
  _Seccion(
    '/barra',
    'Pedidos',
    Icons.receipt_long_outlined,
    roles: [Rol.barra, Rol.admin, Rol.plataforma],
  ),
  _Seccion('/carta', 'Carta', Icons.restaurant_menu_outlined),
  _Seccion(
    '/mesas',
    'Mesas y QR',
    Icons.qr_code_2,
    roles: [Rol.admin, Rol.plataforma],
  ),
  _Seccion(
    '/reportes',
    'Reportes',
    Icons.bar_chart,
    roles: [Rol.admin, Rol.plataforma],
  ),
  _Seccion(
    '/ajustes',
    'Ajustes',
    Icons.settings_outlined,
    roles: [Rol.admin, Rol.plataforma],
  ),
  _Seccion(
    '/comisiones',
    'Comisiones',
    Icons.payments_outlined,
    roles: [Rol.plataforma],
  ),
];

/// Navegación lateral en pantallas anchas (PC, tablet) e inferior en celular.
class PanelShell extends ConsumerWidget {
  const PanelShell({super.key, required this.ruta, required this.child});
  final String ruta;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perfil = ref.watch(perfilProvider).value;
    final rol = perfil?.rol ?? Rol.barra;
    final visibles = _secciones.where((s) => s.roles.contains(rol)).toList();
    final i = visibles
        .indexWhere((s) => ruta.startsWith(s.ruta))
        .clamp(0, visibles.length - 1);
    final ancho = MediaQuery.sizeOf(context).width >= 760;

    final salir = IconButton(
      tooltip: 'Cerrar sesión',
      icon: const Icon(Icons.logout),
      onPressed: () => ref.read(supabaseProvider).auth.signOut(),
    );

    if (!ancho) {
      return Scaffold(
        appBar: AppBar(title: const AbbaWordmark(size: 26), actions: [salir]),
        body: child,
        bottomNavigationBar: NavigationBar(
          selectedIndex: i,
          onDestinationSelected: (n) => context.go(visibles[n].ruta),
          destinations: [
            for (final s in visibles)
              NavigationDestination(icon: Icon(s.icono), label: s.titulo),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: i,
            labelType: NavigationRailLabelType.all,
            onDestinationSelected: (n) => context.go(visibles[n].ruta),
            leading: const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: AbbaWordmark(size: 28),
            ),
            trailing: Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: salir,
                ),
              ),
            ),
            destinations: [
              for (final s in visibles)
                NavigationRailDestination(
                  icon: Icon(s.icono),
                  label: Text(s.titulo),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: child),
        ],
      ),
    );
  }
}
