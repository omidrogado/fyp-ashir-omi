import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants/app_constants.dart';

/// Initializes Supabase when credentials are provided via `--dart-define`.
class SupabaseService {
  SupabaseService._();

  static bool _initialized = false;

  static bool get isReady => _initialized && AppConstants.isSupabaseConfigured;

  static SupabaseClient get client => Supabase.instance.client;

  static Future<void> init() async {
    if (!AppConstants.isSupabaseConfigured || _initialized) return;
    await Supabase.initialize(
      url: AppConstants.supabaseUrl,
      publishableKey: AppConstants.supabaseAnonKey,
    );
    _initialized = true;
  }
}
