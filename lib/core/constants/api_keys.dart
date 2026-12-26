import 'package:flutter_dotenv/flutter_dotenv.dart';

class ApiKeys {
  static String get supabaseUrl => dotenv.env['SUPABASE_URL'] ?? '';
  static String get supabaseAnonKey => dotenv.env['SUPABASE_ANON_KEY'] ?? '';
  static String get googleWebClientId =>
      dotenv.env['GOOGLE_OAUTH_WEB_CLIENT_ID'] ?? '';
  static String get googleAndroidClientId =>
      dotenv.env['GOOGLE_OAUTH_ANDROID_CLIENT_ID'] ?? '';

  /// `ENFORCE_PREMIUM=true` in `.env` turns the Free / Pro split on.
  ///
  /// Off by default, so every AI feature stays open until Razorpay is set up
  /// (keys, plans and webhook — see supabase/functions/billing). Without them
  /// the paywall can only show its "unavailable" state, which would lock the
  /// AI features behind a door with no handle. Set the same flag as the
  /// `ENFORCE_PREMIUM` secret on the `gemini-proxy` function.
  static bool get enforcePremium => _optional('ENFORCE_PREMIUM') == 'true';

  /// Reads a key that may legitimately be absent, without throwing when
  /// dotenv itself was never loaded (widget tests, a missing `.env`).
  static String? _optional(String key) {
    if (!dotenv.isInitialized) return null;
    final value = dotenv.env[key]?.trim();
    return (value == null || value.isEmpty) ? null : value;
  }
}
