import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:auth_api/config/env_config.dart';
import 'package:auth_api/routes/auth_routes.dart';

void main(List<String> args) async {
  // Load environment variables
  EnvConfig.init();

  // Display configuration
  // ignore: avoid_print
  print('═══════════════════════════════════════════════════════');
  // ignore: avoid_print
  print('           AUTH API - Supabase Auth Proxy');
  // ignore: avoid_print
  print('═══════════════════════════════════════════════════════');
  // ignore: avoid_print
  print('Port: ${EnvConfig.port}');
  // ignore: avoid_print
  print('API Base URL: ${EnvConfig.apiBaseUrl}');
  // ignore: avoid_print
  print('Frontend URL: ${EnvConfig.frontendUrl}');
  // ignore: avoid_print
  print('');
  // ignore: avoid_print
  print('Supabase Configuration:');
  // ignore: avoid_print
  print('  URL: ${EnvConfig.supabaseUrl.isNotEmpty ? "✓ Configured" : "✗ Not configured"}');
  // ignore: avoid_print
  print('  Anon Key: ${EnvConfig.supabaseAnonKey.isNotEmpty ? "✓ Configured" : "✗ Not configured"}');
  // ignore: avoid_print
  print('═══════════════════════════════════════════════════════');

  if (!EnvConfig.supabaseConfigured) {
    // ignore: avoid_print
    print('');
    // ignore: avoid_print
    print('ERROR: Supabase is not configured!');
    // ignore: avoid_print
    print('Please set the following environment variables in .env:');
    // ignore: avoid_print
    print('  SUPABASE_URL=https://your-project.supabase.co');
    // ignore: avoid_print
    print('  SUPABASE_ANON_KEY=your_supabase_anon_key');
    // ignore: avoid_print
    print('');
    exit(1);
  }

  // Create CORS middleware
  final corsMiddleware = createMiddleware(
    requestHandler: (Request request) {
      // Add CORS headers to all responses
      if (request.method == 'OPTIONS') {
        return Response.ok(
          null,
          headers: {
            'Access-Control-Allow-Origin': EnvConfig.frontendUrl,
            'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
            'Access-Control-Allow-Headers': 'Origin, Content-Type, Accept, Authorization',
            'Access-Control-Max-Age': '86400',
          },
        );
      }
      return null;
    },
    responseHandler: (Response response) {
      return response.change(
        headers: {
          'Access-Control-Allow-Origin': EnvConfig.frontendUrl,
          'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
          'Access-Control-Allow-Headers': 'Origin, Content-Type, Accept, Authorization',
          ...response.headers,
        },
      );
    },
  );

  // Create auth routes
  final authRoutes = AuthRoutes();

  // Create handler pipeline
  final handler = Pipeline()
      .addMiddleware(corsMiddleware)
      .addHandler(authRoutes.router);

  // Start server
  final server = await io.serve(
    handler,
    InternetAddress.anyIPv4,
    EnvConfig.port,
  );

  // ignore: avoid_print
  print('');
  // ignore: avoid_print
  print('Server listening on http://${server.address.host}:${server.port}');
  // ignore: avoid_print
  print('');
  // ignore: avoid_print
  print('Available endpoints:');
  // ignore: avoid_print
  print('  GET  /');
  // ignore: avoid_print
  print('  GET  /health');
  // ignore: avoid_print
  print('  GET  /auth/supabase/urls');
  // ignore: avoid_print
  print('  GET  /auth/user?access_token=xxx');
  // ignore: avoid_print
  print('  GET  /auth/session?access_token=xxx');
  // ignore: avoid_print
  print('  POST /auth/logout');
  // ignore: avoid_print
  print('');
  // ignore: avoid_print
  print('Press Ctrl+C to stop the server');
  // ignore: avoid_print
  print('═══════════════════════════════════════════════════════');
}
