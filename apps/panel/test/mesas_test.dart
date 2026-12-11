import 'package:abba_panel/features/mesas/mesas_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el QR de cada mesa apunta a la carta con la mesa elegida', () {
    expect(urlMesa(4), endsWith('/m/4'));
  });

  test('PDF de QR: una página por cada 4 mesas', () async {
    final bytes = await pdfQrMesas(List.generate(10, (i) => i + 1));
    final texto = String.fromCharCodes(bytes);
    expect(texto.startsWith('%PDF'), isTrue);
    // 10 mesas → 3 páginas
    expect(RegExp(r'/Type\s*/Page[^s]').allMatches(texto).length, 3);
  });
}
