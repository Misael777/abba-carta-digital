import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/monitoreo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await conMonitoreo(_arrancar);
}

Future<void> _arrancar() async {
  // URLs limpias en la web: pide.abba.pe/m/4 (sin #).
  usePathUrlStrategy();

  if (Entorno.faltantes.isNotEmpty) {
    runApp(ConfigFaltanteApp(faltantes: Entorno.faltantes));
    return;
  }

  if (Entorno.modoDemo) {
    runApp(const ProviderScope(child: AbbaClienteApp()));
    return;
  }

  await Supabase.initialize(
    url: Entorno.supabaseUrl,
    publishableKey: Entorno.supabasePublishableKey,
  );

  // El cliente pide sin registrarse: sesión anónima.
  final auth = Supabase.instance.client.auth;
  if (auth.currentSession == null) {
    await auth.signInAnonymously();
  }

  runApp(const ProviderScope(child: AbbaClienteApp()));
}
