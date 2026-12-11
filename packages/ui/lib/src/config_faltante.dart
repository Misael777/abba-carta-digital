import 'package:flutter/material.dart';

import 'componentes.dart';
import 'tema.dart';

/// Pantalla que aparece si faltan variables de entorno (llaves de Supabase).
class ConfigFaltanteApp extends StatelessWidget {
  const ConfigFaltanteApp({super.key, required this.faltantes});
  final List<String> faltantes;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AbbaTema.claro(),
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AbbaWordmark(size: 40),
                const SizedBox(height: 16),
                const Text(
                  'Falta configurar las llaves',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  'Copia env/dev.example.json como env/dev.json, completa '
                  '${faltantes.join(', ')} y ejecuta:\n\n'
                  'flutter run --dart-define-from-file=../../env/dev.json',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
