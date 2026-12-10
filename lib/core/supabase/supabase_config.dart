import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_config.dart';

class SupabaseConfig {
  SupabaseConfig._();

  static bool _isInitialized = false;
  static bool get isInitialized => _isInitialized;

  // Supplied at build time (see AppConfig); never hard-coded.
  static String get url => AppConfig.supabaseUrl.trim();
  static String get anonKey => AppConfig.supabaseAnonKey.trim();

  static bool get hasValidCredentials {
    final lower = '$url $anonKey'.toLowerCase();
    return url.startsWith('https://') && anonKey.isNotEmpty && !lower.contains('your');
  }

  static SupabaseClient? get client {
    if (!_isInitialized) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> initialize() async {
    if (!hasValidCredentials) {
      debugPrint('[SupabaseConfig] No Supabase credentials found. Accounts are unavailable in this build.');
      _isInitialized = false;
      return false;
    }

    try {
      await Supabase.initialize(url: url, anonKey: anonKey);
      _isInitialized = true;
      return true;
    } catch (e) {
      debugPrint('[SupabaseConfig] Failed to initialize Supabase: $e');
      _isInitialized = false;
      return false;
    }
  }
}
