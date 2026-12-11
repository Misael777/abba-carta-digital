import 'package:abba_core/abba_core.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Notificaciones push (ABBA-52): "¡Tu pedido está listo!".
///
/// Solo en Android e iOS y solo si las variables `FIREBASE_*` están puestas.
/// En la web el estado del pedido se ve en vivo dentro de la página.
abstract final class Push {
  static bool _iniciado = false;

  static bool get disponible {
    if (kIsWeb || Entorno.modoDemo) return false;
    if (Entorno.firebaseProjectId.isEmpty || Entorno.firebaseSenderId.isEmpty) {
      return false;
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.android =>
        Entorno.firebaseAppIdAndroid.isNotEmpty &&
            Entorno.firebaseApiKeyAndroid.isNotEmpty,
      TargetPlatform.iOS =>
        Entorno.firebaseAppIdIos.isNotEmpty &&
            Entorno.firebaseApiKeyIos.isNotEmpty,
      _ => false,
    };
  }

  static String get _plataforma =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

  static FirebaseOptions get _opciones =>
      defaultTargetPlatform == TargetPlatform.iOS
      ? const FirebaseOptions(
          apiKey: Entorno.firebaseApiKeyIos,
          appId: Entorno.firebaseAppIdIos,
          messagingSenderId: Entorno.firebaseSenderId,
          projectId: Entorno.firebaseProjectId,
          iosBundleId: Entorno.firebaseIosBundleId,
        )
      : const FirebaseOptions(
          apiKey: Entorno.firebaseApiKeyAndroid,
          appId: Entorno.firebaseAppIdAndroid,
          messagingSenderId: Entorno.firebaseSenderId,
          projectId: Entorno.firebaseProjectId,
        );

  /// Prepara Firebase y el toque en la notificación (no pide permiso).
  /// [abrirPedido] lleva al seguimiento del pedido de la notificación.
  static Future<void> iniciar(
    void Function(String pedidoId) abrirPedido,
  ) async {
    if (!disponible || _iniciado) return;
    try {
      await Firebase.initializeApp(options: _opciones);
      _iniciado = true;
      final fm = FirebaseMessaging.instance;

      void abrir(RemoteMessage m) {
        final id = m.data['pedido_id'];
        if (id is String && id.isNotEmpty) abrirPedido(id);
      }

      FirebaseMessaging.onMessageOpenedApp.listen(abrir);
      final inicial = await fm.getInitialMessage();
      if (inicial != null) abrir(inicial);

      // getToken/onTokenRefresh están marcados obsoletos en firebase_messaging 17
      // a favor de register()/onRegistered (Installation ID). La función
      // `notificar` envía por token de registro con FCM HTTP v1, así que
      // seguimos con el token hasta migrar ambos lados juntos.
      // ignore: deprecated_member_use
      fm.onTokenRefresh.listen(_guardar);
    } catch (e) {
      debugPrint('Push no disponible: $e');
    }
  }

  /// Pide permiso (en el momento en que tiene sentido: tras pedir) y
  /// registra el celular. Devuelve si los avisos quedaron activos.
  static Future<bool> activarAvisos() async {
    if (!_iniciado) return false;
    try {
      final fm = FirebaseMessaging.instance;
      final permiso = await fm.requestPermission();
      if (permiso.authorizationStatus == AuthorizationStatus.denied ||
          permiso.authorizationStatus == AuthorizationStatus.notDetermined) {
        return false;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        // En iOS el token de FCM necesita antes el de APNs.
        for (var i = 0; i < 5 && await fm.getAPNSToken() == null; i++) {
          await Future<void>.delayed(const Duration(seconds: 1));
        }
      }
      // ignore: deprecated_member_use
      final token = await fm.getToken();
      if (token == null) return false;
      await _guardar(token);
      return true;
    } catch (e) {
      debugPrint('No se pudieron activar los avisos: $e');
      return false;
    }
  }

  static Future<void> _guardar(String token) async {
    final db = Supabase.instance.client;
    if (db.auth.currentUser == null) return;
    await db.rpc(
      'registrar_dispositivo',
      params: {'p_token': token, 'p_plataforma': _plataforma},
    );
  }
}

/// Se activa una sola vez por sesión, al ver el primer pedido en curso.
final avisosPushProvider = FutureProvider<bool>((ref) => Push.activarAvisos());
