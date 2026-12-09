import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:sage/common/widgets/sage_painters.dart';
import 'package:sage/common/widgets/sage_visuals.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/features/main/controller/main_controller.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/features/mentor/controller/mentor_controller.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';

enum _Phase { loading, consent, chat, error }

/// Full-screen chat with Sage. Shows a consent screen first (required before any data goes to the AI provider).
class MentorScreen extends StatefulWidget {
  const MentorScreen({super.key});

  @override
  State<MentorScreen> createState() => _MentorScreenState();
}

class _MentorScreenState extends State<MentorScreen> {
  final _m = Get.find<MainController>();
  final _u = Get.find<UserController>();
  final _chat = MentorController();
  final _input = TextEditingController();
  final _scroll = ScrollController();

  _Phase _phase = _Phase.loading;
  bool _working = false;

  static const _chips = [
    'Why can’t I stop scrolling?',
    'I keep failing at night',
    'Help me focus'
  ];

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    setState(() => _phase = _Phase.loading);
    final ok = await _u.loadRemote();
    if (!mounted) return;
    if (!ok && !_u.aiConsent.value) {
      setState(() => _phase = _Phase.error);
      return;
    }
    if (!_u.aiConsent.value) {
      setState(() => _phase = _Phase.consent);
      return;
    }
    await _openChat();
  }

  Future<void> _openChat() async {
    await _chat.loadHistory();
    if (!mounted) return;
    if (_chat.msgs.isEmpty) {
      final name = _u.profile.value.name;
      _chat.addSage(
          'Hey ${name.isEmpty ? 'there' : name}. I’m Sage. Ask me anything about breaking the scroll — cravings, late nights, focus, whatever’s pulling at you.');
    }
    setState(() => _phase = _Phase.chat);
  }

  Future<void> _agree() async {
    if (_working) return;
    setState(() => _working = true);
    final ok = await _chat.setConsent(true);
    if (!mounted) return;
    setState(() => _working = false);
    if (!ok) {
      Get.snackbar("Couldn't turn on the AI mentor",
          'Check your connection and try again.',
          snackPosition: SnackPosition.BOTTOM,
          margin: const EdgeInsets.all(16),
          backgroundColor: T.card,
          colorText: T.text);
      return;
    }
    setState(() => _phase = _Phase.loading);
    await _openChat();
  }

  void _send([String? text]) {
    if (_chat.typing.value) return;
    final q = (text ?? _input.text).trim();
    if (q.isEmpty) return;
    _input.clear();
    _chat.send(q);
  }

  // ── menu ───────────────────────────────────────────────────────────────────
  Widget _menuTile(String label, VoidCallback onTap, {Color? color}) => Tap(
        pressedOpacity: 0.7,
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
          child: Text(label,
              style: ts(16, w: FontWeight.w600, c: color ?? T.text)),
        ),
      );

  void _menu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: T.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          _menuTile('Clear this conversation', () {
            Navigator.of(ctx).pop();
            _confirm(
                'Clear conversation?',
                'Sage will forget this chat. This cannot be undone.',
                'Clear', () async {
              final ok = await _chat.clear();
              if (!mounted) return;
              if (!ok) {
                Get.snackbar("Couldn't clear the chat",
                    'Check your connection and try again.',
                    snackPosition: SnackPosition.BOTTOM,
                    margin: const EdgeInsets.all(16),
                    backgroundColor: T.card,
                    colorText: T.text);
                return;
              }
              final name = _u.profile.value.name;
              _chat.addSage(
                  'Fresh start${name.isEmpty ? '' : ', $name'}. What’s on your mind?');
            });
          }),
          Divider(height: 1, color: T.line),
          _menuTile('Stop sharing data with AI', () {
            Navigator.of(ctx).pop();
            _confirm(
                'Stop sharing with AI?',
                'Sage will stop using the AI service and your saved conversation will be deleted. You can turn it on again later.',
                'Turn off', () async {
              final ok = await _chat.setConsent(false);
              if (!mounted) return;
              if (ok) {
                _m.close();
              } else {
                Get.snackbar("Couldn't turn it off",
                    'Check your connection and try again.',
                    snackPosition: SnackPosition.BOTTOM,
                    margin: const EdgeInsets.all(16),
                    backgroundColor: T.card,
                    colorText: T.text);
              }
            });
          }, color: kOver),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  void _confirm(
      String title, String body, String action, Future<void> Function() onYes) {
    showAdaptiveDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog.adaptive(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              onYes();
            },
            child: Text(action, style: const TextStyle(color: kOver)),
          ),
        ],
      ),
    );
  }

  // ── layout ─────────────────────────────────────────────────────────────────
  Widget _header() => Container(
        padding: EdgeInsets.fromLTRB(18, kTop + 2, 18, 14),
        decoration:
            BoxDecoration(border: Border(bottom: BorderSide(color: T.line))),
        child: Row(children: [
          Tap(onTap: _m.close, child: Text('‹', style: ts(24, c: T.sub))),
          Container(
            width: 36,
            height: 36,
            margin: const EdgeInsets.only(left: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: T.bg2,
                border: Border.all(color: T.gold, width: 1.5)),
            child: const SageMark(size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Sage', style: ts(16, w: FontWeight.w700)),
              Text('your AI mentor', style: ts(11, c: T.sub)),
            ]),
          ),
          if (_phase == _Phase.chat)
            Tap(
              onTap: _menu,
              child: Padding(
                  padding: const EdgeInsets.all(6),
                  child:
                      Text('⋯', style: ts(24, w: FontWeight.w700, c: T.sub))),
            ),
        ]),
      );

  Widget _centered(Widget child) => LayoutBuilder(
        builder: (_, box) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 20, 28, 30),
          child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 50),
              child: Center(child: child)),
        ),
      );

  Widget _loadingView() => Center(
      child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(strokeWidth: 2.5, color: T.gold)));

  Widget _errorView() =>
      _centered(Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Couldn’t reach Sage',
            textAlign: TextAlign.center, style: ts(22, w: FontWeight.w800)),
        const SizedBox(height: 10),
        Text('Check your internet connection and try again.',
            textAlign: TextAlign.center, style: ts(15, c: T.sub, lh: 22)),
        const SizedBox(height: 24),
        SageButton(label: 'Try again', onPressed: _boot),
      ]));

  Widget _bullet(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
              padding: const EdgeInsets.only(top: 1),
              child:
                  Text('•  ', style: ts(14.5, w: FontWeight.w800, c: T.gold))),
          Expanded(child: Text(t, style: ts(14.5, lh: 21))),
        ]),
      );

  Widget _consentView() => _centered(Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(child: SageMark(size: 44)),
            const SizedBox(height: 18),
            Center(
                child: Text('Before we chat',
                    textAlign: TextAlign.center,
                    style: ts(26, w: FontWeight.w800))),
            const SizedBox(height: 10),
            Text(
                'Sage is powered by an AI service from OpenAI, a third party. To write replies, SAGE shares this with it:',
                style: ts(14.5, c: T.sub, lh: 21)),
            const SizedBox(height: 16),
            _bullet('Your messages to Sage and the recent conversation.'),
            _bullet(
                'Your answers from setup: first name, age range, how long you say you use your phone, your daily goal, and the apps you chose.'),
            _bullet(
                'We do not share your email, password, or anything from other apps on your phone.'),
            _bullet(
                'Your conversation is saved in your SAGE account so Sage can remember it. You can clear it, or turn this off and delete it, anytime from the ⋯ menu.'),
            const SizedBox(height: 4),
            Tap(
              onTap: () async {
                try {
                  await launchUrl(Uri.parse(kPrivacyUrl),
                      mode: LaunchMode.externalApplication);
                } catch (_) {}
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text('Read the Privacy Policy',
                    style: ts(13.5,
                        w: FontWeight.w600,
                        c: T.gold,
                        deco: TextDecoration.underline,
                        decoColor: T.gold)),
              ),
            ),
            const SizedBox(height: 18),
            SageButton(
                label: _working ? 'Just a moment…' : 'Agree and continue',
                disabled: _working,
                onPressed: _agree),
            Center(
              child: Tap(
                onTap: _m.close,
                child: Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text('Not now', style: ts(14, c: T.sub))),
              ),
            ),
          ]));

  Widget _chatView(double kb) => Column(children: [
        Expanded(
          child: Obx(() {
            final msgs = _chat.msgs.toList();
            final typing = _chat.typing.value;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (_scroll.hasClients) {
                _scroll.animateTo(_scroll.position.maxScrollExtent,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut);
              }
            });
            return SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < msgs.length; i++)
                      Align(
                        alignment: msgs[i].fromUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(
                              maxWidth:
                                  MediaQuery.sizeOf(context).width * 0.84 - 36),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 15, vertical: 11),
                          decoration: BoxDecoration(
                            color: msgs[i].fromUser ? T.gold : T.card,
                            border: msgs[i].fromUser
                                ? null
                                : Border.all(color: T.line),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: msgs[i].fromUser
                              ? Text(msgs[i].text,
                                  style: ts(14.5, c: kInk, lh: 21))
                              : (i < _chat.historyCount
                                  ? Text(msgs[i].text, style: ts(14.5, lh: 21))
                                  : Typewriter(
                                      text: msgs[i].text,
                                      style: ts(14.5, lh: 21))),
                        ),
                      ),
                    if (typing)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                            color: T.card,
                            border: Border.all(color: T.line),
                            borderRadius: BorderRadius.circular(18)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const _TypingLeaf(),
                          const SizedBox(width: 8),
                          Text('Sage is thinking…', style: ts(13, c: T.sub)),
                        ]),
                      ),
                    if (msgs.length <= 1)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final c in _chips)
                                Tap(
                                  onTap: () => _send(c),
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 8),
                                    decoration: BoxDecoration(
                                        border: Border.all(color: T.gold),
                                        borderRadius:
                                            BorderRadius.circular(100)),
                                    child: Text(c, style: ts(13.5, c: T.gold)),
                                  ),
                                ),
                            ]),
                      ),
                  ]),
            );
          }),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration:
              BoxDecoration(border: Border(top: BorderSide(color: T.line))),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _input,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                inputFormatters: [LengthLimitingTextInputFormatter(1000)],
                keyboardAppearance: T.dark ? Brightness.dark : Brightness.light,
                style: ts(15),
                decoration: InputDecoration(
                  hintText: 'Ask Sage…',
                  hintStyle: ts(15, c: T.sub),
                  filled: true,
                  fillColor: T.card,
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide(color: T.line)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide(color: T.line)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide(color: T.line)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Obx(() => Opacity(
                  opacity: _chat.typing.value ? 0.4 : 1,
                  child: Tap(
                    onTap: _send,
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration:
                          BoxDecoration(shape: BoxShape.circle, color: T.gold),
                      child:
                          Text('↑', style: ts(19, w: FontWeight.w800, c: kInk)),
                    ),
                  ),
                )),
          ]),
        ),
        Padding(
          padding: EdgeInsets.only(bottom: kb > 0 ? 8 : 24),
          child: Text('AI mentor · not a substitute for professional help',
              textAlign: TextAlign.center, style: ts(10, c: T.sub)),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final kb = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      color: T.bg,
      padding: EdgeInsets.only(bottom: kb),
      child: Column(children: [
        _header(),
        Expanded(
          child: switch (_phase) {
            _Phase.loading => _loadingView(),
            _Phase.error => _errorView(),
            _Phase.consent => _consentView(),
            _Phase.chat => _chatView(kb),
          },
        ),
      ]),
    );
  }
}

/// A leaf that wiggles while Sage is thinking.
class _TypingLeaf extends StatefulWidget {
  const _TypingLeaf();

  @override
  State<_TypingLeaf> createState() => _TypingLeafState();
}

class _TypingLeafState extends State<_TypingLeaf>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1080))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final s = math.sin(_c.value * 2 * math.pi);
          return Transform.translate(
              offset: Offset(0, -1 - 3 * s),
              child: Transform.rotate(
                  angle: s * 24 * math.pi / 180, child: child));
        },
        child: const TinyLeaf(size: 20),
      );
}
