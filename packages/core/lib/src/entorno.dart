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

  static bool get esProduccion => ambiente == 'prod';

  /// Lista de variables obligatorias que faltan (vacía = todo bien).
  static List<String> get faltantes => [
    if (supabaseUrl.isEmpty) 'SUPABASE_URL',
    if (supabasePublishableKey.isEmpty) 'SUPABASE_PUBLISHABLE_KEY',
    if (localId.isEmpty) 'LOCAL_ID',
  ];
}
