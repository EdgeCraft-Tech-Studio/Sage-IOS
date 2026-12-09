import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';

final RegExp _emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
bool isValidEmail(String v) => _emailRe.hasMatch(v.trim());
String cleanEmail(String v) => v.trim().toLowerCase();
bool hasLetter(String p) => RegExp(r'[A-Za-z]').hasMatch(p);
bool hasDigit(String p) => RegExp(r'\d').hasMatch(p);

/// Must match the server rule: 8+ characters, letters and digits.
bool isStrongPassword(String p) => p.length >= 8 && hasLetter(p) && hasDigit(p);

Future<void> openLink(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

/// Text field for the auth screens: autofill hints, show/hide password, optional big code style.
class AuthField extends StatefulWidget {
  const AuthField({
    super.key,
    required this.controller,
    required this.hint,
    this.obscure = false,
    this.keyboardType,
    this.capitalization = TextCapitalization.none,
    this.action,
    this.onSubmitted,
    this.onChanged,
    this.hints,
    this.maxLength,
    this.formatters,
    this.code = false,
    this.autofocus = false,
  });
  final TextEditingController controller;
  final String hint;
  final bool obscure, code, autofocus;
  final TextInputType? keyboardType;
  final TextCapitalization capitalization;
  final TextInputAction? action;
  final ValueChanged<String>? onSubmitted, onChanged;
  final Iterable<String>? hints;
  final int? maxLength;
  final List<TextInputFormatter>? formatters;

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  late bool _hidden = widget.obscure;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: T.line));
    final style = widget.code ? ts(26, w: FontWeight.w800, ls: 10) : ts(16);
    return TextField(
      controller: widget.controller,
      obscureText: _hidden,
      autocorrect: false,
      enableSuggestions: !widget.obscure,
      autofocus: widget.autofocus,
      keyboardType: widget.keyboardType,
      textCapitalization: widget.capitalization,
      textInputAction: widget.action,
      onSubmitted: widget.onSubmitted,
      onChanged: widget.onChanged,
      autofillHints: widget.hints,
      maxLength: widget.maxLength,
      inputFormatters: widget.formatters,
      textAlign: widget.code ? TextAlign.center : TextAlign.start,
      keyboardAppearance: T.dark ? Brightness.dark : Brightness.light,
      style: style,
      decoration: InputDecoration(
        hintText: widget.hint,
        hintStyle: widget.code
            ? ts(26, w: FontWeight.w800, c: T.sub, ls: 10)
            : ts(16, c: T.sub),
        filled: true,
        fillColor: T.card,
        isDense: true,
        counterText: '',
        contentPadding: EdgeInsets.symmetric(
            horizontal: 16, vertical: widget.code ? 16 : 14),
        border: border,
        enabledBorder: border,
        focusedBorder: border,
        suffixIcon: widget.obscure
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _hidden = !_hidden),
                child: Icon(
                    _hidden
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 20,
                    color: T.sub),
              )
            : null,
      ),
    );
  }
}

/// Error (red) or info (green) message. Renders nothing when empty.
class AuthBanner extends StatelessWidget {
  const AuthBanner(this.text, {super.key, this.error = false});
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) => text.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(text,
              textAlign: TextAlign.center,
              style: ts(13, c: error ? T.bad : T.good, lh: 18)),
        );
}

/// Live checklist under a new-password field.
class PasswordChecklist extends StatelessWidget {
  const PasswordChecklist({super.key, required this.password});
  final String password;

  Widget _item(bool ok, String t) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Text(ok ? '✓' : '○',
            style: ts(12, w: FontWeight.w700, c: ok ? T.good : T.sub)),
        const SizedBox(width: 5),
        Text(t, style: ts(12, c: ok ? T.good : T.sub)),
      ]);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 4),
        child: Wrap(spacing: 14, runSpacing: 4, children: [
          _item(password.length >= 8, '8+ characters'),
          _item(hasLetter(password), 'A letter'),
          _item(hasDigit(password), 'A number'),
        ]),
      );
}

/// Terms and Privacy links (Apple requires an accessible privacy policy).
class LegalLinks extends StatelessWidget {
  const LegalLinks({super.key});

  Widget _link(String label, String url) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => openLink(url),
        child: Text(label,
            style: ts(12,
                w: FontWeight.w600,
                c: T.gold,
                deco: TextDecoration.underline,
                decoColor: T.gold)),
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            Text('By creating an account you agree to our',
                style: ts(12, c: T.sub)),
            _link('Terms', kTermsUrl),
            Text('and', style: ts(12, c: T.sub)),
            _link('Privacy Policy', kPrivacyUrl),
          ],
        ),
      );
}
