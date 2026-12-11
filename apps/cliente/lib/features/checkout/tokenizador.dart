import 'package:flutter/widgets.dart';

import 'tokenizador_movil.dart'
    if (dart.library.js_interop) 'tokenizador_web.dart'
    as impl;

/// Datos para que la pasarela genere el token de pago en el dispositivo.
class SolicitudToken {
  const SolicitudToken({
    required this.pasarela,
    required this.publicKey,
    required this.metodo,
    required this.montoCent,
    this.email,
    this.celular,
    this.otp,
  });

  final String pasarela;
  final String publicKey;

  /// `yape` o `tarjeta`.
  final String metodo;
  final int montoCent;
  final String? email;

  /// Yape (Mercado Pago): celular y código de aprobación.
  final String? celular;
  final String? otp;

  Map<String, dynamic> toJson() => {
    'pasarela': pasarela,
    'publicKey': publicKey,
    'metodo': metodo,
    'montoCent': montoCent,
    'email': ?email,
    'celular': ?celular,
    'otp': ?otp,
  };
}

class TokenPago {
  const TokenPago(this.token, this.metodoPagoId);
  final String token;
  final String? metodoPagoId;
}

class PagoCancelado implements Exception {
  const PagoCancelado();
}

/// Web: llama a `window.abbaTokenizar` (web/pagar.js).
/// Móvil: abre `pagar.html` en un webview y recibe el token por un canal JS.
Future<TokenPago> tokenizar(BuildContext context, SolicitudToken s) =>
    impl.tokenizar(context, s);
