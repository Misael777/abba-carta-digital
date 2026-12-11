import 'dart:io';

import 'package:abba_ui/abba_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el tema usa las fuentes empaquetadas de abba_ui', () {
    final tema = AbbaTema.claro();
    expect(tema.textTheme.bodyMedium!.fontFamily, 'packages/abba_ui/DMSans');
    expect(
      tema.textTheme.headlineSmall!.fontFamily,
      'packages/abba_ui/PlayfairDisplay',
    );
    expect(
      AbbaFuentes.shrikhand(fontSize: 20).fontFamily,
      'packages/abba_ui/Shrikhand',
    );
  });

  test('los archivos de fuente declarados existen', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final assets = RegExp(
      r'asset: (fonts/\S+\.ttf)',
    ).allMatches(pubspec).map((m) => m.group(1)!).toList();
    expect(assets, hasLength(9));
    for (final a in assets) {
      expect(File(a).existsSync(), isTrue, reason: a);
    }
  });
}
