import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sage/common/widgets/sage_painters.dart';
import 'package:sage/common/widgets/sage_visuals.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/data/mock/mock_data.dart';
import 'package:sage/data/models/sage_models.dart';
import 'package:sage/features/main/controller/dashboard_controller.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:sage/utils/helpers/helpers.dart';

const _inviteText =
    'Join my Circle on SAGE — we keep each other under our screen-time limits. sageband.co/j/8241';

class CircleScreen extends StatefulWidget {
  const CircleScreen({super.key});

  @override
  State<CircleScreen> createState() => _CircleScreenState();
}

class _CircleScreenState extends State<CircleScreen> {
  final _u = Get.find<UserController>();
  final _d = Get.find<DashboardController>();
  int? _open;
  String? _sent;
  bool _invite = false;
  Timer? _toast;

  @override
  void dispose() {
    _toast?.cancel();
    super.dispose();
  }

  void _nudge(String name, String emoji) {
    hap(Haptic.light);
    setState(() => _sent = 'Sent $emoji to $name');
    _toast?.cancel();
    _toast = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _sent = null);
    });
    // TODO(backend): send the nudge to the member through Supabase.
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(
            child: Image.asset(SageImages.circle, fit: BoxFit.cover)),
        Positioned.fill(
            child: ColoredBox(
                color: T.dark
                    ? const Color.fromRGBO(16, 18, 13, 0.62)
                    : const Color.fromRGBO(245, 242, 234, 0.55))),
        Positioned.fill(
          child: Obx(() {
            final paid = _u.profile.value.paid;
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(22, kTop, 22, 120),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Circle', style: ts(26, w: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('Quiet accountability. Everyone opts in.',
                        style: ts(14, c: T.sub)),
                    const SizedBox(height: 20),
                    if (!paid)
                      const LockCard(
                        title: 'Accountability is a membership perk.',
                        line:
                            'Your Circle keeps you honest — streaks, gentle nudges, and the people you love cheering you on. It wakes up when SAGE is active.',
                        cta: 'Unlock Circle',
                      )
                    else ...[
                      for (var i = 0; i < _d.s.circle.length; i++)
                        _member(i, _d.s.circle[i]),
                      Tap(
                        onTap: () => setState(() => _invite = true),
                        child: Container(
                          margin: const EdgeInsets.only(top: 8),
                          height: 56,
                          decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(color: T.gold, width: 1.5)),
                          child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('+',
                                    style:
                                        ts(22, w: FontWeight.w700, c: T.gold)),
                                const SizedBox(width: 8),
                                Text('Invite to your Circle',
                                    style:
                                        ts(16, w: FontWeight.w700, c: T.gold)),
                              ]),
                        ),
                      ),
                    ],
                  ]),
            );
          }),
        ),
        if (_sent != null)
          Positioned(
            bottom: 100,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                      color: T.gold, borderRadius: BorderRadius.circular(100)),
                  child:
                      Text(_sent!, style: ts(14, w: FontWeight.w800, c: kInk)),
                ),
              ),
            ),
          ),
        if (_invite)
          Positioned.fill(
              child:
                  _InviteModal(onClose: () => setState(() => _invite = false))),
      ]);

  Widget _member(int i, CircleMember m) {
    final isOpen = _open == i;
    final emojis = m.under ? const ['👏', '🔥', '💪'] : const ['😅', '👀', '⏰'];
    final col = m.under ? T.good : kOver;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(children: [
        Tap(
          pressedOpacity: 1,
          onTap: () => setState(() => _open = isOpen ? null : i),
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: T.bg2,
                  border: Border.all(color: T.line)),
              child: Text(m.name[0], style: ts(16, w: FontWeight.w700)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.name, style: ts(15, w: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text('${fmtH(m.hrs)} today · ${m.streak}-day streak',
                        style: ts(12.5, c: T.sub)),
                  ]),
            ),
            Container(
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                  color: col.withAlpha(0x22),
                  borderRadius: BorderRadius.circular(100)),
              child: Text(m.under ? 'under' : 'over',
                  style: ts(11.5, w: FontWeight.w700, c: col)),
            ),
            Text(isOpen ? '⌃' : '⌄', style: ts(16, c: T.sub)),
          ]),
        ),
        if (isOpen)
          Container(
            margin: const EdgeInsets.only(top: 18),
            padding: const EdgeInsets.only(top: 16),
            decoration:
                BoxDecoration(border: Border(top: BorderSide(color: T.line))),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _MiniWeek(m: m),
              const SizedBox(height: 16),
              Row(children: [
                for (final (k, v) in [
                  ('Limit', fmtH(m.limit)),
                  ('Longest focus', m.focus),
                  ('Pickups', '${m.pickups}')
                ])
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(v, style: ts(16, w: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(k, style: ts(11, c: T.sub))
                      ])),
              ]),
              Padding(
                  padding: const EdgeInsets.only(top: 18, bottom: 10),
                  child: Text('TOP APPS',
                      style: ts(11, w: FontWeight.w700, c: T.sub, ls: 1.5))),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                for (final (an, ah) in m.apps)
                  Expanded(
                      child: Column(children: [
                    AppIcon(name: an, size: 42),
                    const SizedBox(height: 6),
                    Text(fmtH(ah), style: ts(11.5, w: FontWeight.w700)),
                    Text(an, maxLines: 1, style: ts(9, c: T.sub))
                  ])),
              ]),
              if (m.name != 'You')
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 18),
                  padding:
                      const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
                  decoration: BoxDecoration(
                      color: T.gold.withAlpha(0x14),
                      border: Border.all(color: T.gold.withAlpha(0x55)),
                      borderRadius: BorderRadius.circular(18)),
                  child: Column(children: [
                    Text('NUDGE ${m.name.toUpperCase()} — TAP TO SEND A PING',
                        textAlign: TextAlign.center,
                        style: ts(11.5, w: FontWeight.w800, c: T.gold, ls: 1)),
                    const SizedBox(height: 12),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (final e in emojis)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 9),
                          child: Tap(
                            pressedScale: 0.9,
                            pressedOpacity: 1,
                            onTap: () => _nudge(m.name, e),
                            child: Container(
                              width: 58,
                              height: 58,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: T.card,
                                  border: Border.all(
                                      color: T.gold.withAlpha(0x77),
                                      width: 1.5)),
                              child: Text(e,
                                  style: const TextStyle(
                                      fontSize: 30,
                                      decoration: TextDecoration.none)),
                            ),
                          ),
                        ),
                    ]),
                  ]),
                ),
            ]),
          ),
      ]),
    );
  }
}

class _MiniWeek extends StatelessWidget {
  const _MiniWeek({required this.m});
  final CircleMember m;

  @override
  Widget build(BuildContext context) {
    const ch = 70.0;
    final mx = [...m.week, m.limit].reduce((a, b) => a > b ? a : b) * 1.15;
    final lineTop = ch * (1 - m.limit / mx);
    return Column(children: [
      SizedBox(
        height: ch,
        child: Stack(children: [
          Positioned(
              left: 0,
              right: 0,
              top: lineTop,
              child: CustomPaint(
                  size: const Size(double.infinity, 1),
                  painter: _DashPainter(T.gold.withAlpha(0x99)))),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final h in m.week)
              Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                      width: 12,
                      height: (h / mx * ch).clamp(4.0, ch).toDouble(),
                      decoration: BoxDecoration(
                          color: h > m.limit ? kOver : T.gold.withAlpha(0xAA),
                          borderRadius: BorderRadius.circular(4))),
                ),
              ),
          ]),
        ]),
      ),
      Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            for (final d in kDayLetters)
              Expanded(
                  child: Text(d,
                      textAlign: TextAlign.center, style: ts(10, c: T.sub)))
          ])),
    ]);
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 6) {
      canvas.drawLine(
          Offset(x, 0), Offset((x + 3).clamp(0, size.width).toDouble(), 0), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

class _InviteModal extends StatefulWidget {
  const _InviteModal({required this.onClose});
  final VoidCallback onClose;

  @override
  State<_InviteModal> createState() => _InviteModalState();
}

class _InviteModalState extends State<_InviteModal> {
  final _code = TextEditingController();

  Future<void> _share() async {
    try {
      await Share.share(_inviteText);
    } catch (_) {}
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Pop(
        onClose: widget.onClose,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
              color: T.card,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: T.line)),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const SageMark(size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text('Grow your Circle',
                          style: ts(19, w: FontWeight.w800))),
                  Tap(
                      onTap: widget.onClose,
                      child: Text('✕', style: ts(20, c: T.sub))),
                ]),
                const SizedBox(height: 6),
                Text("Send a friend your link — one tap and they're in.",
                    style: ts(13.5, c: T.sub, lh: 20)),
                const SizedBox(height: 16),
                Tap(
                  onTap: _share,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: T.bg2,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: T.line)),
                    child: Row(children: [
                      Expanded(
                          child: Text('sageband.co/j/8241', style: ts(14))),
                      Text('SHARE',
                          style: ts(12.5, w: FontWeight.w800, c: T.gold)),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                SageButton(label: 'Share invite link', onPressed: _share),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Row(children: [
                    Expanded(child: Container(height: 1, color: T.line)),
                    Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child:
                            Text('or join a Circle', style: ts(12, c: T.sub))),
                    Expanded(child: Container(height: 1, color: T.line)),
                  ]),
                ),
                Text('No link? Enter their 4-digit code:',
                    style: ts(12.5, c: T.sub)),
                const SizedBox(height: 8),
                TextField(
                  controller: _code,
                  onChanged: (_) => setState(() {}),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4)
                  ],
                  textAlign: TextAlign.center,
                  keyboardAppearance:
                      T.dark ? Brightness.dark : Brightness.light,
                  style: ts(26, w: FontWeight.w800, ls: 10),
                  decoration: InputDecoration(
                    hintText: '0000',
                    hintStyle: ts(26, w: FontWeight.w800, c: T.sub, ls: 10),
                    filled: true,
                    fillColor: T.bg2,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                            color: _code.text.length == 4 ? T.gold : T.line,
                            width: 1.5)),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                            color: _code.text.length == 4 ? T.gold : T.line,
                            width: 1.5)),
                    focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: T.gold, width: 1.5)),
                  ),
                ),
                const SizedBox(height: 12),
                // TODO(backend): join the circle with this 4-digit code.
                SageButton(
                    label: 'Join Circle',
                    subtle: true,
                    disabled: _code.text.length != 4,
                    onPressed: widget.onClose),
              ]),
        ),
      );
}
