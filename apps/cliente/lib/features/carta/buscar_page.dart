import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'widgets.dart';

class BuscarPage extends ConsumerStatefulWidget {
  const BuscarPage({super.key});

  @override
  ConsumerState<BuscarPage> createState() => _BuscarPageState();
}

class _BuscarPageState extends ConsumerState<BuscarPage> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final carta = ref.watch(cartaProvider).value;
    final res = carta?.buscar(_q) ?? const [];
    final c = context.abba;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Busca latte, matcha, cheesecake…',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (v) => setState(() => _q = v),
        ),
        actions: const [SizedBox(width: 16)],
      ),
      body: _q.trim().isEmpty
          ? Center(
              child: Text(
                '¿Qué se te antoja?',
                style: TextStyle(color: c.atenuado),
              ),
            )
          : res.isEmpty
          ? Center(
              child: Text(
                'No encontramos “$_q”.',
                style: TextStyle(color: c.atenuado),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              itemCount: res.length,
              itemBuilder: (_, i) => ProductoTile(res[i]),
              separatorBuilder: (_, _) => Divider(color: c.linea, height: 1),
            ),
      bottomNavigationBar: const BarraCarrito(),
    );
  }
}
