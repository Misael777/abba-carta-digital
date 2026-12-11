/// Utilidades de dinero. Todos los montos se manejan en **céntimos** (`int`),
/// nunca en `double`, para evitar errores de redondeo.
library;

/// Formatea céntimos como soles: `1250` → `S/ 12.50`.
String soles(int centimos) {
  final negativo = centimos < 0;
  final abs = centimos.abs();
  final enteros = abs ~/ 100;
  final dec = (abs % 100).toString().padLeft(2, '0');
  final miles = _conMiles(enteros);
  return '${negativo ? '-' : ''}S/ $miles.$dec';
}

/// Formato corto para chips de extras: `200` → `+S/ 2`, `150` → `+S/ 1.50`.
String extraCorto(int centimos) {
  if (centimos == 0) return '';
  final abs = centimos.abs();
  final txt = abs % 100 == 0 ? '${abs ~/ 100}' : soles(abs).substring(3);
  return '${centimos < 0 ? '-' : '+'}S/ $txt';
}

String _conMiles(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}
