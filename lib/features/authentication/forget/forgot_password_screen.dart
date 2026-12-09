import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/features/authentication/controller/auth_controller.dart';
import 'package:sage/features/authentication/widgets/auth_widgets.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';

/// Step 1 of password reset: ask for the email, then open the code screen.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _auth = Get.find<AuthController>();
  final _email = TextEditingController();

  @override
  void initState() {
    super.initState();
    _email.addListener(() => setState(() {}));
    _auth.clearMessages();
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  bool get _valid => isValidEmail(_email.text);

  void _submit() {
    if (!_valid) return;
    FocusScope.of(context).unfocus();
    _auth.sendReset(cleanEmail(_email.text));
  }

  @override
  Widget build(BuildContext context) => AuthShell(
        subtitle: 'Reset your password',
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Text(
              'Enter the email linked to your account and we’ll send you a 6-digit code.',
              textAlign: TextAlign.center,
              style: ts(14, c: T.sub, lh: 21),
            ),
          ),
          AuthField(
            controller: _email,
            hint: 'Email',
            keyboardType: TextInputType.emailAddress,
            action: TextInputAction.done,
            hints: const [AutofillHints.email],
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 16),
          Obx(() => AuthBanner(_auth.error.value, error: true)),
          Obx(() => SageButton(
                label: _auth.isBusy.value ? 'Just a moment…' : 'Send code',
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
              child: Text('Back to sign in',
                  textAlign: TextAlign.center, style: ts(13.5, c: T.sub)),
            ),
          ),
        ],
      );
}
