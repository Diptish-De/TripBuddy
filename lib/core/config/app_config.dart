/// Build-time configuration. Nothing here is hard-coded: every value is
/// supplied when the app is built, e.g.
///
///   flutter run --dart-define-from-file=.env
///   flutter build apk --dart-define-from-file=.env
///
/// (GitHub Actions passes the same keys from repository secrets.)
/// See `.env.example` for the keys.
class AppConfig {
  AppConfig._();

  /// Supabase project URL, e.g. https://abcd.supabase.co
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// Supabase anon / publishable key. Public by design; data is protected by
  /// row-level security.
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Where friends can download the Android app. Included in invite messages
  /// when set.
  static const appDownloadUrl = String.fromEnvironment('APP_DOWNLOAD_URL');

  static bool get hasDownloadUrl => appDownloadUrl.trim().startsWith('https://');
}
