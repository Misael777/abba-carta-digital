import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/widgets.dart';

import 'tokenizador.dart';

@JS('abbaTokenizar')
external JSPromise<JSObject> _abbaTokenizar(JSString opciones);

@JS('JSON.stringify')
external JSString _stringify(JSObject o);

Future<TokenPago> tokenizar(BuildContext context, SolicitudToken s) async {
  try {
    final r = await _abbaTokenizar(jsonEncode(s.toJson()).toJS).toDart;
    final m = jsonDecode(_stringify(r).toDart) as Map<String, dynamic>;
    return TokenPago(m['token'] as String, m['metodo_pago_id'] as String?);
  } catch (e) {
    if ('$e'.contains('cancelado')) throw const PagoCancelado();
    rethrow;
  }
}
