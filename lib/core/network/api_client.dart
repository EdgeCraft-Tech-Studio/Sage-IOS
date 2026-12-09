import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;
import 'package:http/http.dart' as http;
import 'package:sage/core/network/supabase_config.dart';

class ApiException implements Exception {
  const ApiException(this.message,
      {this.status, this.code, this.isNetwork = false});
  final String message;
  final int? status;
  final String? code;
  final bool isNetwork;

  /// The server says the credentials / refresh token are no longer valid.
  bool get isRejected => status == 400 || status == 401 || status == 403;

  @override
  String toString() => message;
}

/// Returns a valid access token (refreshing it when needed), or null when signed out.
typedef TokenProvider = Future<String?> Function({bool force});

/// JSON-over-HTTPS client for Supabase. One shared connection, timeouts, friendly errors,
/// and automatic token refresh + one retry on 401 for signed-in calls.
class ApiClient {
  ApiClient({http.Client? client}) : _http = client ?? http.Client();
  final http.Client _http;
  static const Duration _timeout = Duration(seconds: 20);

  /// Kept up to date by the auth repository (null when signed out).
  String? accessToken;
  TokenProvider? tokenProvider;

  /// [auth] = send the user's token. [bearer] = send this exact token instead (used for logout).
  Future<Map<String, dynamic>> post(String url,
          [Map<String, dynamic>? body, bool auth = false, String? bearer]) =>
      _send('POST', url, body, auth: auth, bearer: bearer);

  /// Always signed-in.
  Future<Map<String, dynamic>> put(String url, Map<String, dynamic> body) =>
      _send('PUT', url, body, auth: true);

  Future<Map<String, dynamic>> _send(
    String method,
    String url,
    Map<String, dynamic>? body, {
    required bool auth,
    String? bearer,
    bool retried = false,
  }) async {
    var token = bearer;
    if (token == null && auth) {
      token = tokenProvider != null
          ? await tokenProvider!(force: false)
          : accessToken;
      if (token == null) {
        throw const ApiException('Please sign in again.',
            status: 401, code: 'no_session');
      }
    }

    final uri = Uri.parse(url);
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'apikey': SupabaseConfig.anonKey,
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final payload = jsonEncode(body ?? <String, dynamic>{});

    final http.Response res;
    try {
      final call = method == 'PUT'
          ? _http.put(uri, headers: headers, body: payload)
          : _http.post(uri, headers: headers, body: payload);
      res = await call.timeout(_timeout);
    } on TimeoutException {
      throw const ApiException(
          'The connection timed out. Check your internet and try again.',
          isNetwork: true);
    } on SocketException {
      throw const ApiException(
          'No internet connection. Check your connection and try again.',
          isNetwork: true);
    } on http.ClientException {
      throw const ApiException(
          'No internet connection. Check your connection and try again.',
          isNetwork: true);
    }

    var map = <String, dynamic>{};
    try {
      final j = jsonDecode(res.body);
      if (j is Map<String, dynamic>) map = j;
    } catch (_) {}

    // Expired token mid-session: refresh once and retry once.
    if (res.statusCode == 401 &&
        auth &&
        bearer == null &&
        !retried &&
        tokenProvider != null) {
      final fresh = await tokenProvider!(force: true);
      if (fresh != null) {
        return _send(method, url, body, auth: auth, retried: true);
      }
    }

    if (res.statusCode >= 400) {
      final msg = (map['msg'] ??
              map['error_description'] ??
              map['message'] ??
              map['error'] ??
              'Request failed')
          .toString();
      throw ApiException(msg,
          status: res.statusCode,
          code: (map['error_code'] ?? map['error'])?.toString());
    }
    return map;
  }
}
