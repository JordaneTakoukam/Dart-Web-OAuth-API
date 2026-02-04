import 'dart:convert';
import 'dart:typed_data';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:http/http.dart' as http;
import '../config/env_config.dart';

class AuthRoutes {
  final Router _router = Router();

  AuthRoutes() {
    _assertSupabaseConfigured();
    _setupRoutes();
  }

  void _assertSupabaseConfigured() {
    if (!EnvConfig.supabaseConfigured) {
      throw Exception(
        'Supabase is not configured. Please set SUPABASE_URL and SUPABASE_ANON_KEY in .env',
      );
    }
  }

  void _setupRoutes() {
    // Health check
    _router.get('/', _rootHandler);
    _router.get('/health', _healthHandler);

    // Supabase OAuth URLs endpoint
    _router.get('/auth/supabase/urls', _supabaseUrlsHandler);

    // User info endpoint (get current user from access token)
    _router.get('/auth/user', _userInfoHandler);

    // Session endpoint (verify session)
    _router.get('/auth/session', _sessionHandler);

    // Logout endpoint
    _router.post('/auth/logout', _logoutHandler);
  }

  Map<String, String> _supabaseAuthHeaders({String? accessToken}) {
    return <String, String>{
      'apikey': EnvConfig.supabaseAnonKey,
      if (accessToken != null && accessToken.isNotEmpty)
        'Authorization': 'Bearer $accessToken',
      'Accept': 'application/json',
    };
  }

  Uri _supabaseAuthUri(String path) {
    final base = Uri.parse(EnvConfig.supabaseUrl);
    return base.resolve(path);
  }

  Uri _buildAuthorizeUri({
    required String provider,
    required String redirectTo,
  }) {
    final uri = _supabaseAuthUri('/auth/v1/authorize');
    return uri.replace(
      queryParameters: <String, String>{
        'provider': provider,
        'redirect_to': redirectTo,
      },
    );
  }

  String _resolveRedirectTo(Request request) {
    final requested = request.url.queryParameters['redirect_to'];
    if (requested == null || requested.isEmpty) return EnvConfig.oauthRedirectTo;

    Uri? requestedUri;
    Uri? frontendUri;
    try {
      requestedUri = Uri.parse(requested);
      frontendUri = Uri.parse(EnvConfig.frontendUrl);
    } catch (_) {
      return EnvConfig.oauthRedirectTo;
    }

    final sameOrigin = requestedUri.scheme == frontendUri.scheme &&
        requestedUri.host == frontendUri.host &&
        requestedUri.port == frontendUri.port;

    return sameOrigin ? requested : EnvConfig.oauthRedirectTo;
  }

  Map<String, dynamic>? _tryDecodeJwtPayload(String jwt) {
    final parts = jwt.split('.');
    if (parts.length != 3) return null;

    try {
      final payload = _base64UrlDecode(parts[1]);
      final payloadJson = utf8.decode(payload);
      return jsonDecode(payloadJson) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Uint8List _base64UrlDecode(String input) {
    final normalized = input.padRight(
      input.length + ((4 - input.length % 4) % 4),
      '=',
    );
    return base64Url.decode(normalized);
  }

  Future<Map<String, dynamic>> _fetchSupabaseUser(String accessToken) async {
    final response = await http.get(
      _supabaseAuthUri('/auth/v1/user'),
      headers: _supabaseAuthHeaders(accessToken: accessToken),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Supabase user lookup failed: ${response.statusCode} ${response.body}',
      );
    }

    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Map<String, dynamic> _toUserInfo(Map<String, dynamic> userJson) {
    final userMetadata =
        (userJson['user_metadata'] as Map?)?.cast<String, dynamic>();
    final appMetadata =
        (userJson['app_metadata'] as Map?)?.cast<String, dynamic>();

    String? createdAt = userJson['created_at'] as String?;
    String? updatedAt = userJson['updated_at'] as String?;

    // Some responses use `confirmed_at` / `email_confirmed_at`
    final emailConfirmedAt = userJson['email_confirmed_at'] ??
        userJson['confirmed_at'] ??
        userJson['emailConfirmedAt'];

    return <String, dynamic>{
      'id': userJson['id'],
      'email': userJson['email'],
      'name': userMetadata?['name'] ?? userMetadata?['full_name'] ?? userJson['email'],
      'firstName': userMetadata?['given_name'] ?? userMetadata?['first_name'],
      'lastName': userMetadata?['family_name'] ?? userMetadata?['last_name'],
      'pictureUrl': userMetadata?['avatar_url'] ?? userMetadata?['picture'],
      'provider': appMetadata?['provider'] ?? 'email',
      'emailVerified': emailConfirmedAt != null,
      if (createdAt != null) 'createdAt': createdAt,
      if (updatedAt != null) 'updatedAt': updatedAt,
    };
  }

  // Root handler
  Future<Response> _rootHandler(Request request) async {
    return Response.ok(
      jsonEncode({
        'name': 'Auth API',
        'version': '2.0.0',
        'description': 'Supabase Authentication Proxy API',
        'supabase_configured': EnvConfig.supabaseConfigured,
        'supabase_url': EnvConfig.supabaseUrl,
        'endpoints': {
          'health': 'GET /health',
          'supabase_urls': 'GET /auth/supabase/urls?redirect_to=...',
          'user_info': 'GET /auth/user?access_token=xxx',
          'session': 'GET /auth/session?access_token=xxx',
          'logout': 'POST /auth/logout',
        },
      }),
      headers: {'Content-Type': 'application/json'},
    );
  }

  // Health check handler
  Future<Response> _healthHandler(Request request) async {
    return Response.ok(
      jsonEncode({
        'status': 'healthy',
        'timestamp': DateTime.now().toIso8601String(),
        'supabase_configured': EnvConfig.supabaseConfigured,
      }),
      headers: {'Content-Type': 'application/json'},
    );
  }

  // Supabase OAuth URLs handler
  // Returns the OAuth URLs that the frontend should use for Supabase auth
  Future<Response> _supabaseUrlsHandler(Request request) async {
    try {
      final baseUrl = EnvConfig.supabaseUrl;
      final redirectTo = _resolveRedirectTo(request);

      final googleAuthUrl = _buildAuthorizeUri(
        provider: 'google',
        redirectTo: redirectTo,
      ).toString();

      return Response.ok(
        jsonEncode({
          'success': true,
          'supabase_url': baseUrl,
          'oauth_urls': {
            'google': googleAuthUrl,
          },
          'redirect_to': redirectTo,
        }),
        headers: {'Content-Type': 'application/json'},
      );
    } catch (e) {
      return Response(
        500,
        body: jsonEncode({'success': false, 'error': e.toString()}),
        headers: {'Content-Type': 'application/json'},
      );
    }
  }

  // User info handler - get user from Supabase using access token
  Future<Response> _userInfoHandler(Request request) async {
    try {
      final accessToken = request.url.queryParameters['access_token'];

      if (accessToken == null || accessToken.isEmpty) {
        return Response(
          401,
          body: jsonEncode({
            'success': false,
            'error': 'Missing access_token parameter',
          }),
          headers: {'Content-Type': 'application/json'},
        );
      }

      final userJson = await _fetchSupabaseUser(accessToken);
      final user = _toUserInfo(userJson);

      return Response.ok(
        jsonEncode({
          'success': true,
          'user': user,
        }),
        headers: {'Content-Type': 'application/json'},
      );
    } catch (e) {
      return Response(
        500,
        body: jsonEncode({'success': false, 'error': e.toString()}),
        headers: {'Content-Type': 'application/json'},
      );
    }
  }

  // Session handler - verify and return session info
  Future<Response> _sessionHandler(Request request) async {
    try {
      final accessToken = request.url.queryParameters['access_token'];

      if (accessToken == null || accessToken.isEmpty) {
        return Response(
          401,
          body: jsonEncode({
            'success': false,
            'error': 'Missing access_token parameter',
          }),
          headers: {'Content-Type': 'application/json'},
        );
      }

      final userJson = await _fetchSupabaseUser(accessToken);
      final user = _toUserInfo(userJson);

      final payload = _tryDecodeJwtPayload(accessToken);
      DateTime? expiresAt;
      final exp = payload?['exp'];
      if (exp is int) {
        expiresAt = DateTime.fromMillisecondsSinceEpoch(
          exp * 1000,
          isUtc: true,
        );
      } else if (exp is num) {
        expiresAt = DateTime.fromMillisecondsSinceEpoch(
          exp.round() * 1000,
          isUtc: true,
        );
      }

      return Response.ok(
        jsonEncode({
          'success': true,
          'session': {
            'access_token': accessToken,
            'expires_at': expiresAt?.toIso8601String(),
            'user': user,
          },
        }),
        headers: {'Content-Type': 'application/json'},
      );
    } catch (e) {
      return Response(
        500,
        body: jsonEncode({'success': false, 'error': e.toString()}),
        headers: {'Content-Type': 'application/json'},
      );
    }
  }

  // Logout handler
  Future<Response> _logoutHandler(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final accessToken = data['access_token'] as String?;

      if (accessToken == null || accessToken.isEmpty) {
        return Response(
          400,
          body: jsonEncode({
            'success': false,
            'error': 'Missing access_token in request body',
          }),
          headers: {'Content-Type': 'application/json'},
        );
      }

      final response = await http.post(
        _supabaseAuthUri('/auth/v1/logout'),
        headers: <String, String>{
          ..._supabaseAuthHeaders(accessToken: accessToken),
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode != 204 && response.statusCode != 200) {
        return Response(
          400,
          body: jsonEncode({
            'success': false,
            'error': 'Supabase logout failed: ${response.statusCode} ${response.body}',
          }),
          headers: {'Content-Type': 'application/json'},
        );
      }

      return Response.ok(
        jsonEncode({'success': true, 'message': 'Logged out successfully'}),
        headers: {'Content-Type': 'application/json'},
      );
    } catch (e) {
      return Response(
        500,
        body: jsonEncode({'success': false, 'error': e.toString()}),
        headers: {'Content-Type': 'application/json'},
      );
    }
  }

  Router get router => _router;
}
