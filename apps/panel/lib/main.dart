import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Entorno.faltantes.isNotEmpty) {
    runApp(ConfigFaltanteApp(faltantes: Entorno.faltantes));
    return;
  }

  await Supabase.initialize(
    url: Entorno.supabaseUrl,
    publishableKey: Entorno.supabasePublishableKey,
  );

  runApp(const ProviderScope(child: AbbaPanelApp()));
}

class AbbaPanelApp extends StatelessWidget {
  const AbbaPanelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Abba · Panel',
      debugShowCheckedModeBanner: false,
      theme: AbbaTema.claro(),
      darkTheme: AbbaTema.oscuro(),
      home: const _Inicio(),
    );
  }
}

/// Pantalla temporal. Barra y admin se construyen en el Sprint 3.
class _Inicio extends StatelessWidget {
  const _Inicio();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AbbaWordmark(size: 48),
            const SizedBox(height: 8),
            Text(
              'Panel de barra y administración',
              style: TextStyle(color: context.abba.atenuado),
            ),
          ],
        ),
      ),
    );
  }
}
