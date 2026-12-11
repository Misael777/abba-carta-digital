import 'dart:async';

import 'package:abba_core/abba_core.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Arranca la app con Sentry si hay `SENTRY_DSN`; si no, la arranca tal cual.
///
/// No se envían datos personales (`sendDefaultPii = false`): solo el error,
/// la pantalla y el dispositivo.
Future<void> conMonitoreo(FutureOr<void> Function() arrancar) async {
  if (Entorno.sentryDsn.isEmpty) {
    await arrancar();
    return;
  }
  await SentryFlutter.init((o) {
    o.dsn = Entorno.sentryDsn;
    o.environment = Entorno.ambiente;
    o.sendDefaultPii = false;
    o.tracesSampleRate = Entorno.esProduccion ? 0.1 : 1.0;
  }, appRunner: arrancar);
}
