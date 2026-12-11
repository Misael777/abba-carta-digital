import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/monitoreo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await conMonitoreo(_arrancar);
}

Future<void> _arrancar() async {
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
