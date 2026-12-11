import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/push.dart';
import 'router.dart';

class AbbaClienteApp extends ConsumerStatefulWidget {
  const AbbaClienteApp({super.key});

  @override
  ConsumerState<AbbaClienteApp> createState() => _AbbaClienteAppState();
}

class _AbbaClienteAppState extends ConsumerState<AbbaClienteApp> {
  @override
  void initState() {
    super.initState();
    // Tocar "¡Tu pedido está listo!" abre el seguimiento de ese pedido.
    Push.iniciar((id) => ref.read(routerProvider).go('/pedido/$id'));
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Abba en tu mesa',
      debugShowCheckedModeBanner: false,
      theme: AbbaTema.claro(),
      darkTheme: AbbaTema.oscuro(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
