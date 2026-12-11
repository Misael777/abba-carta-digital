import 'dart:async';
import 'dart:convert';

import 'package:abba_core/abba_core.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'tokenizador.dart';

/// Android / iOS: la pasarela corre en `pagar.html` dentro de un webview.
Future<TokenPago> tokenizar(BuildContext context, SolicitudToken s) async {
  final r = await Navigator.of(context).push<Map<String, dynamic>>(
    MaterialPageRoute(fullscreenDialog: true, builder: (_) => _PaginaPago(s)),
  );
  if (r == null) throw const PagoCancelado();
  if (r['ok'] != true) throw Exception(r['error'] ?? 'Pago no completado');
  return TokenPago(r['token'] as String, r['metodo_pago_id'] as String?);
}

class _PaginaPago extends StatefulWidget {
  const _PaginaPago(this.s);
  final SolicitudToken s;

  @override
  State<_PaginaPago> createState() => _PaginaPagoState();
}

class _PaginaPagoState extends State<_PaginaPago> {
  late final WebViewController _c;

  @override
  void initState() {
    super.initState();
    final datos = Uri.encodeComponent(jsonEncode(widget.s.toJson()));
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'AbbaPago',
        onMessageReceived: (m) {
          if (!mounted) return;
          Navigator.of(
            context,
          ).pop(jsonDecode(m.message) as Map<String, dynamic>);
        },
      )
      ..loadRequest(Uri.parse('${Entorno.appUrl}/pagar.html#$datos'));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pagar')),
    body: WebViewWidget(controller: _c),
  );
}
