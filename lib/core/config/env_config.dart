import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Reads Supabase configuration from `--dart-define` first, falling back to `.env`.
class EnvConfig {
  EnvConfig._();

  static const String _defineUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _defineAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String _definePublishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static const String _defineFirebaseApiKey =
      String.fromEnvironment('FIREBASE_API_KEY');
  static const String _defineFirebaseProjectId =
      String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String _defineFirebaseMessagingSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const String _defineFirebaseAndroidAppId =
      String.fromEnvironment('FIREBASE_APP_ID_ANDROID');
  static const String _defineFirebaseIosAppId =
      String.fromEnvironment('FIREBASE_APP_ID_IOS');
  static const String _defineFirebaseIosBundleId =
      String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID');

  static String get supabaseUrl {
    if (_defineUrl.isNotEmpty) return _defineUrl;
    return dotenv.maybeGet('SUPABASE_URL') ?? '';
  }

  static String get supabaseAnonKey {
    if (_defineAnonKey.isNotEmpty) return _defineAnonKey;
    if (_definePublishableKey.isNotEmpty) return _definePublishableKey;
    final envAnon = dotenv.maybeGet('SUPABASE_ANON_KEY') ?? '';
    if (envAnon.isNotEmpty) return envAnon;
    return dotenv.maybeGet('SUPABASE_PUBLISHABLE_KEY') ?? '';
  }

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static String get firebaseApiKey =>
      _value(_defineFirebaseApiKey, 'FIREBASE_API_KEY');
  static String get firebaseProjectId =>
      _value(_defineFirebaseProjectId, 'FIREBASE_PROJECT_ID');
  static String get firebaseMessagingSenderId =>
      _value(_defineFirebaseMessagingSenderId, 'FIREBASE_MESSAGING_SENDER_ID');
  static String get firebaseAndroidAppId =>
      _value(_defineFirebaseAndroidAppId, 'FIREBASE_APP_ID_ANDROID');
  static String get firebaseIosAppId =>
      _value(_defineFirebaseIosAppId, 'FIREBASE_APP_ID_IOS');
  static String get firebaseIosBundleId =>
      _value(_defineFirebaseIosBundleId, 'FIREBASE_IOS_BUNDLE_ID');

  static String _value(String define, String key) {
    if (define.isNotEmpty) return define;
    return dotenv.maybeGet(key) ?? '';
  }

  /// Loads `.env` if available without failing when `--dart-define` is used.
  static Future<void> load() async {
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      // `.env` is optional when `--dart-define` values are provided.
    }
  }
}
