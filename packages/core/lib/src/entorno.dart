/// Variables de entorno **públicas** de la app.
///
/// Se pasan al compilar o ejecutar con:
/// `flutter run --dart-define-from-file=../../env/dev.json`
///
/// Aquí solo van valores que pueden estar en el navegador o en el celular:
/// la URL de Supabase, la llave publishable y las llaves públicas de
/// las pasarelas. Las llaves secretas viven solo en el servidor
/// (`supabase/functions/.env`).
abstract final class Entorno {
  static const ambiente = String.fromEnvironment(
    'AMBIENTE',
    defaultValue: 'dev',
  );
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// Llave pública (sb_publishable_... o la llave anon antigua).
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// `mercadopago` o `culqi`.
  static const pasarela = String.fromEnvironment(
    'PASARELA',
    defaultValue: 'mercadopago',
  );
  static const mpPublicKey = String.fromEnvironment('MP_PUBLIC_KEY');
  static const culqiPublicKey = String.fromEnvironment('CULQI_PUBLIC_KEY');

  /// Id del local (Abba) en la tabla `locales`.
  static const localId = String.fromEnvironment('LOCAL_ID');

  /// URL base de las fotos (dominio de R2), p. ej. `https://img.abba.pe/`.
  static const imgBaseUrl = String.fromEnvironment('IMG_BASE_URL');

  /// URL pública de la web del cliente (para la página de pago en la app móvil).
  static const appUrl = String.fromEnvironment(
    'APP_URL',
    defaultValue: 'https://pide.abba.pe',
  );

  /// Libro de Reclamaciones virtual del local (obligatorio en Perú).
  static const libroReclamacionesUrl = String.fromEnvironment(
    'LIBRO_RECLAMACIONES_URL',
  );

  /// Modo demo: la app usa la carta incluida en la app, sin Supabase ni pagos reales.
  static const modoDemo = bool.fromEnvironment('MODO_DEMO');

  static bool get esProduccion => ambiente == 'prod';

  /// URL completa de una foto de la carta (clave en R2 → URL pública).
  static String? foto(String? clave) {
    if (clave == null || clave.isEmpty) return null;
    if (clave.startsWith('http')) return clave;
    return '$imgBaseUrl$clave';
  }

  /// Lista de variables obligatorias que faltan (vacía = todo bien).
  static List<String> get faltantes => modoDemo
      ? const []
      : [
          if (supabaseUrl.isEmpty) 'SUPABASE_URL',
          if (supabasePublishableKey.isEmpty) 'SUPABASE_PUBLISHABLE_KEY',
          if (localId.isEmpty) 'LOCAL_ID',
        ];
}
