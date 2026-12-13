/// Application environment configuration.
///
/// Live Supabase credentials can be supplied at build/run time via:
/// `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`
/// Without those defines, the app runs in local interactive Demo Mode using
/// an in-memory transactional repository that mirrors PostgreSQL rules.
class AppConfig {
  const AppConfig._();

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get hasSupabaseCredentials =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  /// Illustrative platform commission rate in basis points (500 bps = 5%).
  /// Must be confirmed by business/legal approval before production payments.
  static const int defaultCommissionBps = 500;
}
