import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart' show EdgeInsets;
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:sage/core/network/supabase_config.dart';
import 'package:sage/data/repositories/auth_repository.dart';
import 'package:sage/features/apps/app_selection_controller.dart';
import 'package:sage/features/main/controller/main_controller.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:sage/utils/helpers/helpers.dart';

/// What the verify screen needs to know.
class VerifyArgs {
  const VerifyArgs(this.email, this.mode, {this.startAtPassword = false});
  final String email;
  final VerifyMode mode;
  final bool
      startAtPassword; // true when the user came back from the email link
}

class AuthController extends GetxController {
  final AuthRepository _repo = Get.find<AuthRepository>();
  final UserController _user = Get.find<UserController>();

  final isBusy = false.obs;
  final error = ''.obs;
  final info = ''.obs;
  AuthSession? session;

  // Kept in memory only, so "resend" can re-send the confirmation email.
  ({String email, String password, String name})? _lastSignup;

  // Email-link handling
  final AppLinks _links = AppLinks();
  StreamSubscription<Uri>? _linkSub;
  bool _ready = false; // the splash screen finished and the router can be used
  Uri? _pendingLink;
  String? _lastCode;

  bool get hasSession => session != null;
  String get email => session?.email ?? '—';

  @override
  void onInit() {
    super.onInit();
    _repo.onSessionExpired = _onExpired;
    _linkSub = _links.uriLinkStream.listen(_onUri, onError: (_) {});
    _links.getInitialLink().then((u) {
      if (u != null) _onUri(u);
    }).catchError((_) {});
  }

  @override
  void onClose() {
    _linkSub?.cancel();
    super.onClose();
  }

  Future<void> restore() async {
    try {
      session = await _repo.restoreSession();
      // Refresh the saved setup + AI consent from the server in the background.
      if (session != null) {
        unawaited(_user.loadRemote());
        unawaited(
            Get.find<AppSelectionController>().onSignedIn(session!.email));
      }
    } catch (_) {
      session = null;
    }
  }

  /// Called by the splash screen once it has routed. Opens a link that arrived during start-up.
  void markReady() {
    _ready = true;
    final u = _pendingLink;
    _pendingLink = null;
    if (u != null) _handleLink(u);
  }

  void clearError() => error.value = '';
  void clearMessages() {
    error.value = '';
    info.value = '';
  }

  /// After any successful sign-in: ask the SERVER whether onboarding was already completed.
  /// This is what makes onboarding appear only once per account, on any phone.
  Future<void> _afterAuth() async {
    TextInput.finishAutofillContext(); // lets iOS offer to save the password
    hap(Haptic.success);
    final n = session?.name ?? '';
    if (n.isNotEmpty && _user.profile.value.name.isEmpty) {
      _user.up((p) => p.copyWith(name: n));
    }
    await _user.loadRemote();
    // Clears another account's picks on this phone, then syncs the app names with the server.
    unawaited(
        Get.find<AppSelectionController>().onSignedIn(session?.email ?? ''));
    Get.offAllNamed(_user.onboarded.value ? Routes.main : Routes.onboarding);
  }

  void _openVerify(String email, VerifyMode mode, String message) {
    Get.toNamed(Routes.verify, arguments: VerifyArgs(email, mode));
    info.value = message;
  }

  Future<bool> _run(Future<void> Function() job) async {
    if (isBusy.value) return false;
    clearMessages();
    isBusy.value = true;
    try {
      await job();
      return true;
    } on AuthFailure catch (e) {
      error.value = e.message;
      return false;
    } catch (_) {
      error.value = 'Something went wrong. Please try again.';
      return false;
    } finally {
      isBusy.value = false;
    }
  }

  // ── email links (sage://auth-callback?code=...) ────────────────────────────
  void _onUri(Uri u) {
    if (!_ready) {
      _pendingLink = u;
      return;
    }
    _handleLink(u);
  }

  Future<void> _handleLink(Uri uri) async {
    final cb = Uri.parse(SupabaseConfig.authCallback);
    if (uri.scheme != cb.scheme || uri.host != cb.host) return;

    final params = <String, String>{
      if (uri.fragment.contains('=')) ...Uri.splitQueryString(uri.fragment),
      ...uri.queryParameters,
    };

    if (params['error'] != null || params['error_description'] != null) {
      Get.offAllNamed(Routes.login);
      info.value =
          'That link has expired or was already used. Please request a new one.';
      return;
    }

    final code = params['code'];
    if (code == null || code == _lastCode) return; // ignore duplicates
    _lastCode = code;

    final ok = await _run(() async {
      final r = await _repo.exchangeCode(code);
      session = r.session;
      if (r.mode == VerifyMode.recovery) {
        Get.offAllNamed(Routes.verify,
            arguments: VerifyArgs(r.session.email, VerifyMode.recovery,
                startAtPassword: true));
      } else {
        await _afterAuth();
      }
    });
    if (!ok) {
      final msg = error.value;
      Get.offAllNamed(Routes.login);
      info.value = msg.isEmpty
          ? 'That link did not work. Please request a new one.'
          : msg;
      error.value = '';
    }
  }

  // ── sign in / sign up ──────────────────────────────────────────────────────
  Future<bool> signIn(String email, String password) => _run(() async {
        try {
          session = await _repo.signIn(email: email, password: password);
        } on AuthFailure catch (e) {
          if (e.code == 'email_not_confirmed') {
            _lastSignup = (email: email, password: password, name: '');
            try {
              await _repo.signUp(
                  email: email,
                  password: password,
                  name: ''); // sends a fresh confirmation email
            } catch (_) {}
            _openVerify(email, VerifyMode.signup,
                "Your email isn't confirmed yet. We sent you a new confirmation email. Open it on this phone and tap the link.");
            return;
          }
          rethrow;
        }
        await _afterAuth();
      });

  Future<bool> signUp(String email, String password, String name) =>
      _run(() async {
        final s =
            await _repo.signUp(email: email, password: password, name: name);
        if (s != null) {
          session = s;
          if (name.isNotEmpty) _user.up((p) => p.copyWith(name: name));
          await _afterAuth();
        } else {
          _lastSignup = (email: email, password: password, name: name);
          _openVerify(email, VerifyMode.signup,
              'We sent a confirmation email to $email. Open it on this phone and tap the link.');
        }
      });

  // ── typing the 6-digit code (works when the email contains one) ────────────
  Future<bool> confirmSignup(String email, String code) => _run(() async {
        session = await _repo.verifyCode(
            email: email, code: code, mode: VerifyMode.signup);
        await _afterAuth();
      });

  /// Step 1 of password reset by code. Does not navigate.
  Future<bool> verifyRecovery(String email, String code) => _run(() async {
        session = await _repo.verifyCode(
            email: email, code: code, mode: VerifyMode.recovery);
      });

  /// Last step of password reset.
  Future<bool> setNewPassword(String password) => _run(() async {
        await _repo.updatePassword(password);
        await _afterAuth();
      });

  Future<bool> resend(String email, VerifyMode mode) => _run(() async {
        if (mode == VerifyMode.recovery) {
          await _repo.sendPasswordReset(email);
        } else {
          final c = _lastSignup;
          if (c == null || c.email != email) {
            throw const AuthFailure(
                'Please go back and sign in again to get a new confirmation email.');
          }
          await _repo.signUp(
              email: c.email, password: c.password, name: c.name);
        }
        info.value = 'A new email is on its way.';
      });

  Future<bool> sendReset(String email) => _run(() async {
        await _repo.sendPasswordReset(email);
        _openVerify(email, VerifyMode.recovery,
            'If an account exists for $email, we sent a reset email. Open it on this phone and tap the link.');
      });

  // ── leaving ────────────────────────────────────────────────────────────────
  Future<void> _leave({String? message}) async {
    session = null;
    _lastSignup = null;
    // This phone's picked apps belong to the account that is leaving.
    await Get.find<AppSelectionController>().onSignedOut();
    await _user.resetAll();
    Get.find<MainController>().reset();
    clearMessages();
    Get.offAllNamed(Routes.login);
    if (message != null) info.value = message;
  }

  void _onExpired() {
    session = null;
    Get.find<MainController>().reset();
    Get.offAllNamed(Routes.login);
    info.value = 'Your session expired. Please sign in again.';
  }

  Future<void> signOut() async {
    await _repo.signOut();
    await _leave();
  }

  /// Signs out only after the server confirmed the deletion. Failures are shown to the user.
  Future<void> deleteAccount() async {
    if (isBusy.value) return;
    isBusy.value = true;
    String? failure;
    try {
      await _repo.deleteAccount();
    } on AuthFailure catch (e) {
      failure = e.message;
    } catch (_) {
      failure = "We couldn't delete your account. Please try again.";
    }
    isBusy.value = false;
    if (failure != null) {
      Get.snackbar(
        "Couldn't delete account",
        failure,
        snackPosition: SnackPosition.BOTTOM,
        margin: const EdgeInsets.all(16),
        backgroundColor: T.card,
        colorText: T.text,
      );
      return;
    }
    await _leave(message: 'Your account has been deleted.');
  }
}
