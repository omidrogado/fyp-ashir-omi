/// Application-wide constants and environment configuration keys.
class AppConstants {
  AppConstants._();

  static const String appName = 'Lafzio';
  static const String tagline = 'Say it your way.';

  /// Passed via `--dart-define=SUPABASE_URL=...` and `--dart-define=SUPABASE_ANON_KEY=...`
  /// or configured during Step 5 setup. Never hardcoded in source control.
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Optional TURN server credentials for cross-network WebRTC calls.
  static const String turnUrl = String.fromEnvironment('TURN_URL');
  static const String turnUsername = String.fromEnvironment('TURN_USERNAME');
  static const String turnPassword = String.fromEnvironment('TURN_PASSWORD');

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Synthesizes an internal Supabase auth email from a normalized phone number
  /// so SRDS phone + password login works on Supabase free tier without SMS OTP.
  static String phoneToAuthEmail(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    return 'u$digits@lafzio.app';
  }
}
