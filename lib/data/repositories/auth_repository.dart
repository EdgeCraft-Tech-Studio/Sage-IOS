import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sage/core/network/api_client.dart';
import 'package:sage/core/network/supabase_config.dart';

enum VerifyMode { signup, recovery }

class AuthSession {
  const AuthSession(
      {required this.email,
      this.name,
      this.accessToken,
      this.refreshToken,
      this.expiresAt});
  final String email;
  final String? name, accessToken, refreshToken;
  final DateTime? expiresAt;

  Map<String, dynamic> toJson() => {
        'email': email,
        'name': name,
        'access_token': accessToken,
        'refresh_token': refreshToken,
        'expires_at': expiresAt?.millisecondsSinceEpoch,
      };

  factory AuthSession.fromJson(Map<String, dynamic> j) => AuthSession(
        email: (j['email'] as String?) ?? '',
        name: j['name'] as String?,
        accessToken: j['access_token'] as String?,
        refreshToken: j['refresh_token'] as String?,
        expiresAt: j['expires_at'] is num
            ? DateTime.fromMillisecondsSinceEpoch(
                (j['expires_at'] as num).toInt())
            : null,
      );
}

class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.code});
  final String message;
  final String? code;
  @override
  String toString() => message;
}

abstract class AuthRepository {
  /// Called when the server rejects the saved session mid-use (the user must sign in again).
  VoidCallback? onSessionExpired;

  Future<AuthSession?> restoreSession();

  /// Returns null when the email must be confirmed (link or code) before the account is active.
  Future<AuthSession?> signUp(
      {required String email, required String password, required String name});
  Future<AuthSession> signIn({required String email, required String password});

  /// Typing the 6-digit code from the email (only when the email template contains {{ .Token }}).
  Future<AuthSession> verifyCode(
      {required String email, required String code, required VerifyMode mode});

  /// Opening the email link: swaps the one-time code from the link for a session (PKCE).
  Future<({AuthSession session, VerifyMode mode})> exchangeCode(String code);

  Future<void> sendPasswordReset(String email);
  Future<void> updatePassword(String newPassword);
  Future<void> signOut();
  Future<void> deleteAccount();
}

/// Real Supabase auth (GoTrue over REST). Session lives in the iOS Keychain.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._api) {
    _api.tokenProvider = ({bool force = false}) => _validToken(force: force);
  }

  final ApiClient _api;
  static const _key = 'sage_session_v2';
  static const _pkceKey = 'sage_pkce_v1';
  static const _installFlag = 'sage_installed_v1';
  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device),
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  @override
  VoidCallback? onSessionExpired;

  AuthSession? _session;
  Future<String?>? _refreshing;
  bool _signingOut = false;

  String get _auth => SupabaseConfig.authUrl;
  String get _redirect => Uri.encodeQueryComponent(SupabaseConfig.authCallback);

  // ── PKCE: the link alone is useless without the secret that never leaves this phone ──
  String _randomVerifier() {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final r = math.Random.secure();
    return List.generate(64, (_) => chars[r.nextInt(chars.length)]).join();
  }

  String _challengeOf(String verifier) => base64Url
      .encode(sha256.convert(utf8.encode(verifier)).bytes)
      .replaceAll('=', '');

  Future<String> _newChallenge(VerifyMode kind) async {
    final v = _randomVerifier();
    await _storage.write(
      key: _pkceKey,
      value: jsonEncode(
          {'v': v, 'k': kind.name, 't': DateTime.now().millisecondsSinceEpoch}),
    );
    return _challengeOf(v);
  }

  // ── helpers ────────────────────────────────────────────────────────────────
  Future<T> _guard<T>(Future<T> Function() job) async {
    try {
      return await job();
    } on ApiException catch (e) {
      throw _fail(e);
    }
  }

  AuthFailure _fail(ApiException e) {
    const rate = 'Too many attempts. Please wait a minute and try again.';
    if (e.isNetwork) return AuthFailure(e.message, code: 'network');
    switch (e.code) {
      case 'invalid_credentials':
      case 'invalid_grant':
        return AuthFailure('Wrong email or password.', code: e.code);
      case 'otp_expired':
      case 'flow_state_expired':
      case 'flow_state_not_found':
        return AuthFailure(
            'That link or code is wrong, expired, or already used. Request a new one.',
            code: e.code);
      case 'email_not_confirmed':
        return AuthFailure('Please confirm your email first.', code: e.code);
      case 'weak_password':
        return AuthFailure(
            'Choose a stronger password (8+ characters with letters and numbers).',
            code: e.code);
      case 'same_password':
        return AuthFailure('Choose a password different from your old one.',
            code: e.code);
      case 'user_already_exists':
      case 'email_exists':
        return AuthFailure(
            'An account with this email already exists. Try signing in.',
            code: e.code);
      case 'over_request_rate_limit':
      case 'over_email_send_rate_limit':
        return AuthFailure(rate, code: e.code);
    }
    if (e.status == 429) return const AuthFailure(rate, code: 'rate_limit');
    if (e.status != null && e.status! >= 500) {
      return AuthFailure(
          'Our servers are having a problem. Please try again shortly.',
          code: e.code);
    }
    return AuthFailure(e.message, code: e.code);
  }

  AuthSession _parse(Map<String, dynamic> j,
      {String? fallbackEmail, String? name}) {
    final user = (j['user'] as Map?)?.cast<String, dynamic>();
    final meta = (user?['user_metadata'] as Map?)?.cast<String, dynamic>();
    DateTime? exp;
    final ea = j['expires_at'], ei = j['expires_in'];
    if (ea is num) {
      exp = DateTime.fromMillisecondsSinceEpoch(ea.toInt() * 1000);
    } else if (ei is num) {
      exp = DateTime.now().add(Duration(seconds: ei.toInt()));
    }
    return AuthSession(
      email:
          (user?['email'] as String?) ?? fallbackEmail ?? _session?.email ?? '',
      name: name ?? (meta?['name'] as String?) ?? _session?.name,
      accessToken: j['access_token'] as String?,
      refreshToken: j['refresh_token'] as String?,
      expiresAt: exp,
    );
  }

  Future<void> _save(AuthSession s) async {
    _session = s;
    _api.accessToken = s.accessToken;
    try {
      await _storage.write(key: _key, value: jsonEncode(s.toJson()));
    } catch (_) {/* keep working from memory if the Keychain is unavailable */}
  }

  Future<void> _clear() async {
    _session = null;
    _api.accessToken = null;
    try {
      await _storage.delete(key: _key);
    } catch (_) {}
  }

  Future<AuthSession> _adopt(Map<String, dynamic> j,
      {String? email, String? name}) async {
    if (j['access_token'] == null || j['refresh_token'] == null) {
      throw const AuthFailure(
          'Could not start your session. Please try again.');
    }
    final s = _parse(j, fallbackEmail: email, name: name);
    await _save(s);
    return s;
  }

  /// Keychain items survive app deletion on iOS. On the first launch after a (re)install, wipe them.
  Future<void> _wipeOnFreshInstall() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool(_installFlag) != true) {
        await _storage.deleteAll();
        await p.remove(
            'sage_session'); // plain-text session written by older builds
        await p.setBool(_installFlag, true);
      }
    } catch (_) {}
  }

  Future<AuthSession?> _load() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return null;
      final s = AuthSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      if (s.accessToken == null || s.refreshToken == null) return null;
      return s;
    } catch (_) {
      try {
        await _storage.delete(key: _key);
      } catch (_) {}
      return null;
    }
  }

  // ── token management (one refresh at a time: refresh tokens are single-use) ─
  Future<String?> _validToken({bool force = false}) async {
    final s = _session;
    if (s == null) return null;
    final exp = s.expiresAt;
    if (!force &&
        exp != null &&
        exp.isAfter(DateTime.now().add(const Duration(seconds: 60)))) {
      return s.accessToken;
    }
    final running = _refreshing;
    if (running != null) return running;
    final f = _doRefresh().whenComplete(() => _refreshing = null);
    _refreshing = f;
    return f;
  }

  Future<String?> _doRefresh() async {
    final s = _session;
    if (s == null || s.refreshToken == null) return s?.accessToken;
    try {
      final j = await _api.post('$_auth/token?grant_type=refresh_token',
          {'refresh_token': s.refreshToken});
      final ns = _parse(j, fallbackEmail: s.email, name: s.name);
      if (ns.accessToken == null || ns.refreshToken == null) {
        return s.accessToken;
      }
      await _save(ns);
      return ns.accessToken;
    } on ApiException catch (e) {
      if (e.isRejected) {
        // The server really revoked this session. Only now do we sign the user out.
        await _clear();
        if (!_signingOut) onSessionExpired?.call();
        return null;
      }
      return s
          .accessToken; // offline, timeout, 429, 5xx: keep the session and try again later
    }
  }

  // ── public API ─────────────────────────────────────────────────────────────
  @override
  Future<AuthSession?> restoreSession() async {
    await _wipeOnFreshInstall();
    final s = await _load();
    if (s == null) return null;
    _session = s;
    _api.accessToken = s.accessToken;
    try {
      await _validToken().timeout(const Duration(seconds: 8));
    } catch (_) {
      /* slow network: open the app with the saved session, refresh continues in the background */
    }
    return _session;
  }

  @override
  Future<AuthSession?> signUp(
          {required String email,
          required String password,
          required String name}) =>
      _guard(() async {
        final challenge = await _newChallenge(VerifyMode.signup);
        final j = await _api.post('$_auth/signup?redirect_to=$_redirect', {
          'email': email,
          'password': password,
          if (name.isNotEmpty) 'data': {'name': name},
          'code_challenge': challenge,
          'code_challenge_method': 's256',
        });
        if (j['access_token'] == null) {
          return null; // email confirmation required
        }
        return _adopt(j, email: email, name: name);
      });

  @override
  Future<AuthSession> signIn(
          {required String email, required String password}) =>
      _guard(() async {
        final j = await _api.post('$_auth/token?grant_type=password',
            {'email': email, 'password': password});
        return _adopt(j, email: email);
      });

  @override
  Future<AuthSession> verifyCode(
          {required String email,
          required String code,
          required VerifyMode mode}) =>
      _guard(() async {
        final j = await _api.post('$_auth/verify', {
          'type': mode == VerifyMode.signup ? 'signup' : 'recovery',
          'email': email,
          'token': code,
        });
        return _adopt(j, email: email);
      });

  @override
  Future<({AuthSession session, VerifyMode mode})> exchangeCode(String code) =>
      _guard(() async {
        final raw = await _storage.read(key: _pkceKey);
        if (raw == null) {
          throw const AuthFailure(
              'This link was opened on a different device or has expired. Please request a new one.');
        }
        final m = jsonDecode(raw) as Map<String, dynamic>;
        final age = DateTime.now().millisecondsSinceEpoch -
            ((m['t'] as num?)?.toInt() ?? 0);
        if (age > const Duration(hours: 2).inMilliseconds) {
          await _storage.delete(key: _pkceKey);
          throw const AuthFailure(
              'This link has expired. Please request a new one.');
        }
        final mode =
            m['k'] == 'recovery' ? VerifyMode.recovery : VerifyMode.signup;
        final j = await _api.post('$_auth/token?grant_type=pkce',
            {'auth_code': code, 'code_verifier': m['v']});
        await _storage.delete(key: _pkceKey);
        final s = await _adopt(j);
        return (session: s, mode: mode);
      });

  @override
  Future<void> sendPasswordReset(String email) => _guard(() async {
        final challenge = await _newChallenge(VerifyMode.recovery);
        await _api.post('$_auth/recover?redirect_to=$_redirect', {
          'email': email,
          'code_challenge': challenge,
          'code_challenge_method': 's256',
        });
      });

  @override
  Future<void> updatePassword(String newPassword) => _guard(() async {
        await _api.put('$_auth/user', {'password': newPassword});
        // Changing the password signs out every other device. Best effort.
        try {
          await _api.post('$_auth/logout?scope=others', null, true);
        } catch (_) {}
      });

  @override
  Future<void> signOut() async {
    _signingOut = true;
    try {
      String? token = _session?.accessToken;
      if (_session != null) {
        try {
          token = await _validToken().timeout(const Duration(seconds: 3));
        } catch (_) {}
      }
      await _clear();
      // Tell the server to revoke this device's session (best effort, does not block the UI).
      if (token != null) {
        unawaited(_api
            .post('$_auth/logout?scope=local', null, false, token)
            .catchError((_) => <String, dynamic>{}));
      }
    } finally {
      _signingOut = false;
    }
  }

  @override
  Future<void> deleteAccount() async {
    final token = await _validToken();
    if (_session == null || token == null) {
      throw const AuthFailure(
          'Your session expired. Please sign in again, then delete your account.');
    }
    try {
      await _api.post('${SupabaseConfig.restUrl}/rpc/delete_me', null, true);
    } on ApiException catch (e) {
      throw AuthFailure(e.isNetwork
          ? e.message
          : "We couldn't delete your account. Please try again, or contact support.");
    }
    // Only after the server confirmed the deletion do we forget the session locally.
    _signingOut = true;
    await _clear();
    _signingOut = false;
  }
}
