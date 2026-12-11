import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';

class AbbaClienteApp extends ConsumerWidget {
  const AbbaClienteApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Abba en tu mesa',
      debugShowCheckedModeBanner: false,
      theme: AbbaTema.claro(),
      darkTheme: AbbaTema.oscuro(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
