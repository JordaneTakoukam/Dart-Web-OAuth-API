import 'package:dotenv/dotenv.dart';

class EnvConfig {
  static late DotEnv _env;
  static bool _initialized = false;

  static void init() {
    if (_initialized) return;
    _env = DotEnv(includePlatformEnvironment: true)..load();
    _initialized = true;
  }

  static String get(String key, {String defaultValue = ''}) {
    init();
    return _env[key] ?? defaultValue;
  }

  static int getInt(String key, {int defaultValue = 0}) {
    final value = get(key);
    return int.tryParse(value) ?? defaultValue;
  }

  // API Configuration
  static int get port => getInt('PORT', defaultValue: 8080);
  static String get apiBaseUrl => get('API_BASE_URL', defaultValue: 'http://localhost:8080');
  static String get frontendUrl => get('FRONTEND_URL', defaultValue: 'http://localhost:3000');

  // OAuth Configuration
  // This must match a redirect URL allowed in Supabase Auth settings.
  // For Flutter web with go_router default hash strategy, this is typically:
  // http://localhost:3000/#/auth/callback
  static String get oauthRedirectTo =>
      get('OAUTH_REDIRECT_TO', defaultValue: '${frontendUrl}/#/auth/callback');

  // Supabase Configuration
  static String get supabaseUrl => get('SUPABASE_URL');
  static String get supabaseAnonKey => get('SUPABASE_ANON_KEY');
  static String get supabaseServiceRoleKey => get('SUPABASE_SERVICE_ROLE_KEY');

  static bool get supabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
