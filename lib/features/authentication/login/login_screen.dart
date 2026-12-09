import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/features/authentication/controller/auth_controller.dart';
import 'package:sage/features/authentication/widgets/auth_widgets.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _auth = Get.find<AuthController>();
  final _email = TextEditingController();
  final _pw = TextEditingController();

  @override
  void initState() {
    super.initState();
    _email.addListener(_refresh);
    _pw.addListener(_refresh);
    _auth.clearError();
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _email.dispose();
    _pw.dispose();
    super.dispose();
  }

  // Only "not empty" for the password: older accounts may have shorter passwords.
  bool get _valid => isValidEmail(_email.text) && _pw.text.isNotEmpty;

  void _submit() {
    if (!_valid) return;
    FocusScope.of(context).unfocus();
    _auth.signIn(cleanEmail(_email.text), _pw.text);
  }

  @override
  Widget build(BuildContext context) => AuthShell(
        subtitle: 'Welcome back',
        children: [
          AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AuthField(
                  controller: _email,
                  hint: 'Email',
                  keyboardType: TextInputType.emailAddress,
                  action: TextInputAction.next,
                  hints: const [AutofillHints.email],
                ),
                const SizedBox(height: 12),
                AuthField(
                  controller: _pw,
                  hint: 'Password',
                  obscure: true,
                  action: TextInputAction.done,
                  hints: const [AutofillHints.password],
                  onSubmitted: (_) => _submit(),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                _auth.clearMessages();
                Get.toNamed(Routes.forgot);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 2, 12),
                child: Text('Forgot password?',
                    style: ts(13, w: FontWeight.w600, c: T.gold)),
              ),
            ),
          ),
          Obx(() => AuthBanner(_auth.error.value, error: true)),
          Obx(() => AuthBanner(_auth.info.value)),
          Obx(() => SageButton(
                label: _auth.isBusy.value ? 'Just a moment…' : 'Sign in',
                disabled: !_valid || _auth.isBusy.value,
                onPressed: _submit,
              )),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              _auth.clearMessages();
              Get.offNamed(Routes.signup);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 26, 8, 8),
              child: Text('New here? Create an account',
                  textAlign: TextAlign.center, style: ts(13.5, c: T.sub)),
            ),
          ),
        ],
      );
}
