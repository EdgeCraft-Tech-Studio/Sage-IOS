import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/data/repositories/auth_repository.dart';
import 'package:sage/features/authentication/controller/auth_controller.dart';
import 'package:sage/features/authentication/widgets/auth_widgets.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';

/// "Check your email": the user taps the link in the email (opens the app), or types the 6-digit code
/// if the email has one. For password reset, a second step asks for the new password.
class VerifyCodeScreen extends StatefulWidget {
  const VerifyCodeScreen({super.key});

  @override
  State<VerifyCodeScreen> createState() => _VerifyCodeScreenState();
}

class _VerifyCodeScreenState extends State<VerifyCodeScreen> {
  final _auth = Get.find<AuthController>();
  late final VerifyArgs _args = Get.arguments is VerifyArgs
      ? Get.arguments as VerifyArgs
      : const VerifyArgs('', VerifyMode.signup);
  final _code = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  Timer? _timer;
  int _cooldown = 60; // the email was just sent
  int _step = 0; // 0 = check email / code, 1 = new password (recovery only)

  @override
  void initState() {
    super.initState();
    for (final c in [_code, _pw, _pw2]) {
      c.addListener(() => setState(() {}));
    }
    if (_args.email.isEmpty) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => Get.offAllNamed(Routes.login));
    } else if (_args.startAtPassword) {
      _step = 1;
      _cooldown = 0;
    } else {
      _tick();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _pw.dispose();
    _pw2.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) => _auth.clearMessages());
    super.dispose();
  }

  void _tick() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cooldown <= 1) {
        t.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown--);
      }
    });
  }

  Future<void> _verify() async {
    final c = _code.text.trim();
    if (c.length != 6) return;
    FocusScope.of(context).unfocus();
    final ok = _args.mode == VerifyMode.signup
        ? await _auth.confirmSignup(_args.email, c)
        : await _auth.verifyRecovery(_args.email, c);
    if (ok && _args.mode == VerifyMode.recovery && mounted) {
      setState(() => _step = 1);
    }
  }

  Future<void> _resend() async {
    if (_cooldown > 0) return;
    final ok = await _auth.resend(_args.email, _args.mode);
    if (ok && mounted) {
      setState(() => _cooldown = 60);
      _tick();
    }
  }

  bool get _pwValid => isStrongPassword(_pw.text) && _pw.text == _pw2.text;

  void _savePassword() {
    if (!_pwValid) return;
    FocusScope.of(context).unfocus();
    _auth.setNewPassword(_pw.text);
  }

  Widget _linkText(String t, VoidCallback? onTap, {Color? c}) =>
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 18, 8, 4),
          child: Text(t,
              textAlign: TextAlign.center, style: ts(13.5, c: c ?? T.sub)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_step == 1) {
      return AuthShell(
        subtitle: 'Choose a new password',
        children: [
          AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AuthField(
                    controller: _pw,
                    hint: 'New password',
                    obscure: true,
                    autofocus: true,
                    action: TextInputAction.next,
                    hints: const [AutofillHints.newPassword],
                  ),
                  const SizedBox(height: 12),
                  AuthField(
                    controller: _pw2,
                    hint: 'Repeat new password',
                    obscure: true,
                    action: TextInputAction.done,
                    hints: const [AutofillHints.newPassword],
                    onSubmitted: (_) => _savePassword(),
                  ),
                ]),
          ),
          PasswordChecklist(password: _pw.text),
          if (_pw2.text.isNotEmpty && _pw.text != _pw2.text)
            Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text("Passwords don't match.", style: ts(12, c: T.bad))),
          const SizedBox(height: 14),
          Obx(() => AuthBanner(_auth.error.value, error: true)),
          Obx(() => SageButton(
                label:
                    _auth.isBusy.value ? 'Just a moment…' : 'Update password',
                disabled: !_pwValid || _auth.isBusy.value,
                onPressed: _savePassword,
              )),
        ],
      );
    }

    final isSignup = _args.mode == VerifyMode.signup;
    return AuthShell(
      subtitle: 'Check your email',
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            isSignup
                ? 'We sent you a confirmation email.'
                : 'We sent you a password reset email.',
            textAlign: TextAlign.center,
            style: ts(15, w: FontWeight.w600),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: Text(
            'Open it on this phone and tap the link. SAGE will open by itself.\n\nIf your email shows a 6-digit code instead, type it below.',
            textAlign: TextAlign.center,
            style: ts(14, c: T.sub, lh: 21),
          ),
        ),
        AuthField(
          controller: _code,
          hint: '000000',
          code: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          formatters: [FilteringTextInputFormatter.digitsOnly],
          hints: const [AutofillHints.oneTimeCode],
          onChanged: (v) {
            if (v.length == 6) _verify();
          },
        ),
        const SizedBox(height: 16),
        Obx(() => AuthBanner(_auth.error.value, error: true)),
        Obx(() => AuthBanner(_auth.info.value)),
        Obx(() => SageButton(
              label: _auth.isBusy.value ? 'Just a moment…' : 'Verify code',
              disabled: _code.text.length != 6 || _auth.isBusy.value,
              onPressed: _verify,
            )),
        _linkText(
          _cooldown > 0 ? 'Resend email in ${_cooldown}s' : 'Resend email',
          _cooldown > 0 ? null : _resend,
          c: _cooldown > 0 ? T.sub : T.gold,
        ),
        _linkText('Back', () => Get.back()),
      ],
    );
  }
}
