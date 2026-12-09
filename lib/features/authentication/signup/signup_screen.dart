import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/features/authentication/controller/auth_controller.dart';
import 'package:sage/features/authentication/widgets/auth_widgets.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _auth = Get.find<AuthController>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pw = TextEditingController();

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _email, _pw]) {
      c.addListener(_refresh);
    }
    _auth.clearError();
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pw.dispose();
    super.dispose();
  }

  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      isValidEmail(_email.text) &&
      isStrongPassword(_pw.text);

  void _submit() {
    if (!_valid) return;
    FocusScope.of(context).unfocus();
    _auth.signUp(cleanEmail(_email.text), _pw.text, _name.text.trim());
  }

  @override
  Widget build(BuildContext context) => AuthShell(
        subtitle: 'Create your account',
        children: [
          AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AuthField(
                  controller: _name,
                  hint: 'Your name',
                  capitalization: TextCapitalization.words,
                  action: TextInputAction.next,
                  hints: const [AutofillHints.givenName],
                ),
                const SizedBox(height: 12),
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
                  hints: const [AutofillHints.newPassword],
                  onSubmitted: (_) => _submit(),
                ),
              ],
            ),
          ),
          PasswordChecklist(password: _pw.text),
          const SizedBox(height: 14),
          Obx(() => AuthBanner(_auth.error.value, error: true)),
          const LegalLinks(),
          Obx(() => SageButton(
                label: _auth.isBusy.value ? 'Just a moment…' : 'Create account',
                disabled: !_valid || _auth.isBusy.value,
                onPressed: _submit,
              )),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              _auth.clearMessages();
              Get.offNamed(Routes.login);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 18, 8, 8),
              child: Text('Already have an account? Sign in',
                  textAlign: TextAlign.center, style: ts(13.5, c: T.sub)),
            ),
          ),
        ],
      );
}
