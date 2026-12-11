import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/ajustes/ajustes_page.dart';
import '../features/barra/barra_page.dart';
import '../features/carta_admin/carta_admin_page.dart';
import '../features/login/login_page.dart';
import '../features/mesas/mesas_page.dart';
import '../features/plataforma/comisiones_page.dart';
import '../features/reportes/reportes_page.dart';
import 'sesion.dart';
import 'shell.dart';

class AbbaPanelApp extends ConsumerWidget {
  const AbbaPanelApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Abba · Panel',
      debugShowCheckedModeBanner: false,
      theme: AbbaTema.claro(),
      darkTheme: AbbaTema.oscuro(),
      routerConfig: ref.watch(_routerProvider),
    );
  }
}

final _routerProvider = Provider<GoRouter>((ref) {
  final refresco = ValueNotifier(0);
  ref.listen(perfilProvider, (_, _) => refresco.value++);
  ref.onDispose(refresco.dispose);

  return GoRouter(
    initialLocation: '/barra',
    refreshListenable: refresco,
    redirect: (_, s) {
      final perfil = ref.read(perfilProvider);
      if (perfil.isLoading) return null;
      final p = perfil.value;
      final enLogin = s.matchedLocation == '/login';
      if (p == null || !p.esStaff) return enLogin ? null : '/login';
      if (enLogin) return p.rol == Rol.plataforma ? '/comisiones' : '/barra';
      // La barra solo ve la cola de pedidos y la carta (para agotados).
      const soloAdmin = ['/mesas', '/reportes', '/ajustes'];
      if (p.rol == Rol.barra && soloAdmin.contains(s.matchedLocation)) {
        return '/barra';
      }
      if (s.matchedLocation == '/comisiones' && p.rol != Rol.plataforma) {
        return '/barra';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      ShellRoute(
        builder: (_, s, child) =>
            PanelShell(ruta: s.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/barra', builder: (_, _) => const BarraPage()),
          GoRoute(path: '/carta', builder: (_, _) => const CartaAdminPage()),
          GoRoute(path: '/mesas', builder: (_, _) => const MesasPage()),
          GoRoute(path: '/reportes', builder: (_, _) => const ReportesPage()),
          GoRoute(path: '/ajustes', builder: (_, _) => const AjustesPage()),
          GoRoute(
            path: '/comisiones',
            builder: (_, _) => const ComisionesPage(),
          ),
        ],
      ),
    ],
  );
});
