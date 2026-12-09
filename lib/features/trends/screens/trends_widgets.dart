import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sage/common/widgets/sage_visuals.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/data/mock/mock_data.dart';
import 'package:sage/data/models/sage_models.dart';
import 'package:sage/features/main/controller/dashboard_controller.dart';
import 'package:sage/features/mentor/controller/mentor_controller.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:sage/utils/helpers/helpers.dart';

int dayTotalMin(List<Map<String, int>> week, int i) =>
    kCats.fold<int>(0, (s, c) => s + (week[i][c.key] ?? 0));

/// One stacked bar. [flat] renders a single muted bar (unselected days).
class StackBar extends StatelessWidget {
  const StackBar(
      {super.key,
      required this.seg,
      required this.total,
      required this.maxV,
      required this.width,
      required this.chartH,
      this.flat = false});
  final Map<String, num> seg;
  final double total, maxV, width, chartH;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    if (total <= 0) {
      return Container(
          width: width,
          height: 3,
          decoration: BoxDecoration(
              color: T.line, borderRadius: BorderRadius.circular(1.5)));
    }
    final h = math.max(3.0, total / maxV * chartH);
    final r = BorderRadius.circular(math.min(6.0, width / 2));
    if (flat) {
      return Container(
          width: width,
          height: h,
          decoration:
              BoxDecoration(color: T.gold.withAlpha(0x33), borderRadius: r));
    }
    return ClipRRect(
      borderRadius: r,
      child: SizedBox(
        width: width,
        height: h,
        child: Column(children: [
          for (final c in kCats)
            if (((seg[c.key] ?? 0) / total) * h > 0.4)
              Container(
                  height: ((seg[c.key] ?? 0) / total) * h, color: c.color),
        ]),
      ),
    );
  }
}

/// Week bar chart (also the mini overview in Day view).
class WeekBars extends StatelessWidget {
  const WeekBars(
      {super.key,
      required this.week,
      required this.limit,
      required this.sel,
      required this.onDayPress,
      this.highlightOnly = false});
  final List<Map<String, int>> week;
  final double limit;
  final int sel;
  final ValueChanged<int> onDayPress;
  final bool highlightOnly;

  @override
  Widget build(BuildContext context) {
    const ch = 150.0;
    final limitMin = limit * 60;
    final weekMax = math.max(
            limitMin,
            [for (var i = 0; i < 7; i++) dayTotalMin(week, i).toDouble()]
                .reduce(math.max)) *
        1.16;
    final lineTop = ch * (1 - limitMin / weekMax);
    return Column(children: [
      SizedBox(
        height: ch,
        child: Stack(children: [
          Positioned(
            left: 0,
            right: 34,
            top: lineTop,
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < 22; i++)
                    Container(
                        width: 6,
                        height: 2,
                        decoration: BoxDecoration(
                            color: T.gold,
                            borderRadius: BorderRadius.circular(1))),
                ]),
          ),
          Positioned(
            right: 0,
            top: lineTop - 7,
            width: 32,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(fmtH(limit), style: ts(10, w: FontWeight.w800, c: T.gold)),
              Text('YOUR LINE',
                  textAlign: TextAlign.end,
                  style: ts(7.5,
                      w: FontWeight.w800, c: T.gold.withAlpha(0xAA), ls: 0.5)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 34),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Tap(
                    pressedOpacity: 1,
                    onTap: () {
                      hap(Haptic.light);
                      onDayPress(i);
                    },
                    child: SizedBox(
                      height: ch,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: StackBar(
                            seg: week[i],
                            total: dayTotalMin(week, i).toDouble(),
                            maxV: weekMax,
                            width: 22,
                            chartH: ch,
                            flat: highlightOnly && i != sel),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.only(right: 34, top: 7),
        child: Row(children: [
          for (var i = 0; i < 7; i++)
            Expanded(
                child: Text(kDayLetters[i],
                    textAlign: TextAlign.center,
                    style: ts(11,
                        w: i == sel ? FontWeight.w800 : FontWeight.w400,
                        c: i == sel ? T.gold : T.sub))),
        ]),
      ),
    ]);
  }
}

/// 24 hourly stacked bars for the selected day.
class HourBars extends StatelessWidget {
  const HourBars({super.key, required this.day});
  final Map<String, int> day;

  @override
  Widget build(BuildContext context) {
    const ch = 118.0;
    final sw = kHourW.fold<int>(0, (a, b) => a + b);
    final hours = [
      for (final wt in kHourW)
        {for (final c in kCats) c.key: (day[c.key] ?? 0) * (wt / sw)}
    ];
    final totals = [
      for (final h in hours) h.values.fold<double>(0, (a, b) => a + b)
    ];
    final maxV = math.max(1.0, totals.reduce(math.max)) * 1.15;
    return Column(children: [
      SizedBox(
        height: ch,
        child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var h = 0; h < 24; h++)
                StackBar(
                    seg: hours[h],
                    total: totals[h],
                    maxV: maxV,
                    width: 7,
                    chartH: ch),
            ]),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 7),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final t in const ['12 AM', '6 AM', '12 PM', '6 PM', '11 PM'])
            Text(t, style: ts(10, c: T.sub)),
        ]),
      ),
    ]);
  }
}

/// Free mode: a deliberately thin chart (this week's totals only).
class FreeUsageChart extends StatelessWidget {
  const FreeUsageChart({super.key, required this.limit});
  final double limit;

  @override
  Widget build(BuildContext context) {
    const ch = 110.0;
    final limitMin = limit * 60;
    final totals = [
      for (var i = 0; i < 7; i++) dayTotalMin(kBaseWeek, i).toDouble()
    ];
    final avg = totals.fold<double>(0, (a, b) => a + b) / 7;
    final weekMax = math.max(limitMin, totals.reduce(math.max)) * 1.16;
    final lineTop = ch * (1 - limitMin / weekMax);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Your average day', style: ts(12.5, c: T.sub)),
        Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(fmtH(avg / 60), style: ts(28, w: FontWeight.w800))),
        SizedBox(
          height: ch,
          child: Stack(children: [
            Positioned(
              left: 0,
              right: 34,
              top: lineTop,
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < 22; i++)
                      Container(
                          width: 6,
                          height: 2,
                          decoration: BoxDecoration(
                              color: T.gold,
                              borderRadius: BorderRadius.circular(1))),
                  ]),
            ),
            Positioned(
                right: 0,
                top: lineTop - 7,
                width: 32,
                child: Text(fmtH(limit),
                    textAlign: TextAlign.end,
                    style: ts(10, w: FontWeight.w800, c: T.gold))),
            Padding(
              padding: const EdgeInsets.only(right: 34),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final t in totals)
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                          width: 22,
                          height: math.max(4, t / weekMax * ch),
                          decoration: BoxDecoration(
                              color:
                                  t > limitMin ? kOver : T.gold.withAlpha(0xAA),
                              borderRadius: BorderRadius.circular(6))),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 34, top: 7),
          child: Row(children: [
            for (final d in kDayLetters)
              Expanded(
                  child: Text(d,
                      textAlign: TextAlign.center, style: ts(11, c: T.sub)))
          ]),
        ),
        const SizedBox(height: 12),
        Center(
            child: Text(
                'Categories, daily detail and history unlock with membership.',
                textAlign: TextAlign.center,
                style: ts(11, c: T.sub, lh: 16))),
      ]),
    );
  }
}

// ── "Most used" list ─────────────────────────────────────────────────────────
class AppRow extends StatelessWidget {
  const AppRow(
      {super.key,
      required this.app,
      required this.min,
      required this.limitMin,
      required this.topMin,
      required this.onOpen});
  final AppUsage app;
  final double min, topMin;
  final double? limitMin;
  final void Function(AppUsage app, bool chat) onOpen;

  @override
  Widget build(BuildContext context) {
    final over = limitMin != null && min > limitMin!;
    final pct = limitMin != null
        ? math.min(1.0, min / math.max(1.0, limitMin!))
        : math.min(1.0, min / math.max(1.0, topMin));
    final fill = app.necessity
        ? T.sub
        : over
            ? kOver
            : T.gold;
    return Tap(
      pressedOpacity: 0.8,
      onTap: () {
        hap(Haptic.light);
        onOpen(app, false);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(children: [
          AppIcon(name: app.name, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(children: [
              Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                        child: Text(app.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ts(14.5, w: FontWeight.w600))),
                    if (app.necessity)
                      Text('${fmtMin(min)} · needed', style: ts(12.5, c: T.sub))
                    else
                      Text.rich(TextSpan(children: [
                        TextSpan(
                            text: fmtMin(min),
                            style: ts(13,
                                w: FontWeight.w800, c: over ? kOver : T.text)),
                        TextSpan(
                            text: ' / ${fmtMin(limitMin!)}',
                            style: ts(13, c: T.sub)),
                      ])),
                  ]),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: Container(
                  height: 6,
                  color: T.line,
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                      widthFactor: pct, child: Container(color: fill)),
                ),
              ),
            ]),
          ),
          if (over && !app.necessity)
            Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Tap(
                onTap: () {
                  hap(Haptic.light);
                  onOpen(app, true);
                },
                child: Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration:
                        BoxDecoration(shape: BoxShape.circle, color: T.gold),
                    child: const Text('🌿',
                        style: TextStyle(
                            fontSize: 14, decoration: TextDecoration.none))),
              ),
            ),
        ]),
      ),
    );
  }
}

class AppsSection extends StatelessWidget {
  const AppsSection({
    super.key,
    required this.appMin,
    required this.scopeLabel,
    required this.scopeDays,
    required this.dailyLimit,
    required this.struggleApps,
    required this.showAll,
    required this.onToggleAll,
    required this.onOpen,
  });
  final double Function(AppUsage) appMin;
  final String scopeLabel;
  final int scopeDays;
  final double dailyLimit;
  final List<String> struggleApps;
  final bool showAll;
  final VoidCallback onToggleAll;
  final void Function(AppUsage app, bool chat) onOpen;

  @override
  Widget build(BuildContext context) {
    final apps = Get.find<DashboardController>().s.apps;
    final rows = [for (final a in apps) (app: a, min: appMin(a))]
        .where((r) => r.min > 0.5)
        .toList()
      ..sort((x, y) => y.min.compareTo(x.min));
    final topMin = rows.isEmpty ? 1.0 : rows.first.min;
    final shown = showAll ? rows : rows.take(5).toList();
    return Padding(
      padding: const EdgeInsets.only(
        top: 22,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                  child: Text('MOST USED',
                      style: ts(12, w: FontWeight.w700, c: T.sub, ls: 2))),
              Text(scopeLabel, style: ts(12, w: FontWeight.w700, c: T.gold)),
            ]),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 12),
          child: Text(
              'Limits are set from your ${fmtH(dailyLimit)} daily goal — social & entertainment capped tightest. Tap an app for insight; 🌿 to talk to Sage.',
              style: ts(11, c: T.sub)),
        ),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
          child: Column(children: [
            for (var i = 0; i < shown.length; i++)
              Container(
                decoration: BoxDecoration(
                    border: Border(
                        bottom: BorderSide(
                            color: i == shown.length - 1
                                ? Colors.transparent
                                : T.line))),
                child: AppRow(
                  app: shown[i].app,
                  min: shown[i].min,
                  limitMin: () {
                    final d =
                        shown[i].app.dailyCapMin(dailyLimit, struggleApps);
                    return d == null ? null : (d * scopeDays).toDouble();
                  }(),
                  topMin: topMin,
                  onOpen: onOpen,
                ),
              ),
          ]),
        ),
        if (rows.length > 5)
          Center(
            child: Tap(
              onTap: () {
                hap(Haptic.light);
                onToggleAll();
              },
              child: Container(
                margin: const EdgeInsets.only(top: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
                decoration: BoxDecoration(
                    color: T.card,
                    border: Border.all(color: T.line),
                    borderRadius: BorderRadius.circular(20)),
                child: Text(
                    showAll
                        ? 'Show less  ↑'
                        : 'Show all ${rows.length} apps  ↓',
                    style: ts(13.5, w: FontWeight.w700, c: T.gold)),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Center(
              child: Text(
                  'Apps marked “needed” (texts, calls, mail, maps) are tracked but never capped.',
                  textAlign: TextAlign.center,
                  style: ts(10.5, c: T.sub))),
        ),
      ]),
    );
  }
}

// ── App pop-up ───────────────────────────────────────────────────────────────
class AppModal extends StatefulWidget {
  const AppModal(
      {super.key,
      required this.app,
      required this.daily,
      required this.startChat,
      required this.onClose});
  final AppUsage app;
  final bool daily, startChat;
  final VoidCallback onClose;

  @override
  State<AppModal> createState() => _AppModalState();
}

class _AppModalState extends State<AppModal> {
  final _chatCtl = MentorController();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _chat = false;

  @override
  void initState() {
    super.initState();
    if (widget.startChat) _openChat();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _openChat() {
    _chat = true;
    if (_chatCtl.msgs.isEmpty) {
      _chatCtl.addSage(
          "That's ${fmtH(widget.app.w)} on ${widget.app.name} this week. No judgment — want to bring it down, or figure out why you keep reaching for it?");
    }
  }

  void _send() {
    final q = _input.text.trim();
    if (q.isEmpty) return;
    _input.clear();
    _chatCtl.send(
      q,
      prompt:
          'The user is talking about the app ${widget.app.name}, where they spend about ${fmtH(widget.app.w)} per week. They said: "${q.replaceAll('"', "'")}"',
      context: {'app': widget.app.name, 'weekHours': widget.app.w},
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final hrs = widget.daily ? app.d : app.w;
    return Pop(
      onClose: widget.onClose,
      child: Container(
        decoration: BoxDecoration(
            color: T.card,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: T.gold.withAlpha(0x55))),
        child: Stack(children: [
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AppIcon(name: app.name, size: _chat ? 54 : 78),
              const SizedBox(height: 12),
              Text(app.name, style: ts(20, w: FontWeight.w800)),
              const SizedBox(height: 8),
              Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(fmtH(hrs),
                        style:
                            ts(_chat ? 22 : 34, w: FontWeight.w800, c: T.gold)),
                    const SizedBox(width: 8),
                    Text(widget.daily ? 'TODAY' : 'THIS WEEK',
                        style: ts(12, w: FontWeight.w700, c: T.sub, ls: 1)),
                  ]),
              if (!_chat) ..._info(app) else ..._chatView(app),
            ]),
          ),
          Positioned(
              top: 14,
              right: 16,
              child: Tap(
                  onTap: widget.onClose,
                  child: Text('✕', style: ts(20, c: T.sub)))),
        ]),
      ),
    );
  }

  List<Widget> _info(AppUsage app) => [
        Container(
            height: 1,
            color: T.line,
            margin: const EdgeInsets.symmetric(vertical: 18)),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(app.necessity ? '🌿' : '💡',
              style: const TextStyle(
                  fontSize: 17, decoration: TextDecoration.none)),
          const SizedBox(width: 10),
          Expanded(child: Text(app.memo, style: ts(15, lh: 22))),
        ]),
        const SizedBox(height: 18),
        if (app.necessity)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
                color: T.bg2,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: T.line)),
            child: Text.rich(
                TextSpan(style: ts(12.5, c: T.sub, lh: 18), children: [
              TextSpan(
                  text: 'Needed app.',
                  style: ts(12.5, w: FontWeight.w900, lh: 18)),
              const TextSpan(
                  text:
                      ' Tracked for your records, but never counted against your limit or streak.'),
            ])),
          )
        else
          Tap(
            onTap: () {
              hap(Haptic.light);
              setState(_openChat);
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(
                  color: T.gold, borderRadius: BorderRadius.circular(24)),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Text('🌿',
                    style: TextStyle(
                        fontSize: 15, decoration: TextDecoration.none)),
                const SizedBox(width: 7),
                Text('Talk to Sage about ${app.name}',
                    style: ts(14.5, w: FontWeight.w800, c: kInk)),
              ]),
            ),
          ),
      ];

  List<Widget> _chatView(AppUsage app) => [
        Container(
            height: 1,
            color: T.line,
            margin: const EdgeInsets.symmetric(vertical: 14)),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 240),
          child: Obx(() {
            final msgs = _chatCtl.msgs.toList();
            final typing = _chatCtl.typing.value;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (_scroll.hasClients) {
                _scroll.animateTo(_scroll.position.maxScrollExtent,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut);
              }
            });
            return SingleChildScrollView(
              controller: _scroll,
              child: Column(children: [
                for (final m in msgs)
                  Align(
                    alignment: m.fromUser
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * 0.62),
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 13, vertical: 10),
                      decoration: BoxDecoration(
                        color: m.fromUser ? T.gold : T.bg2,
                        border: m.fromUser ? null : Border.all(color: T.line),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: m.fromUser
                          ? Text(m.text, style: ts(14, c: kInk, lh: 20))
                          : Typewriter(text: m.text, style: ts(14, lh: 20)),
                    ),
                  ),
                if (typing)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 13, vertical: 10),
                      decoration: BoxDecoration(
                          color: T.bg2,
                          border: Border.all(color: T.line),
                          borderRadius: BorderRadius.circular(16)),
                      child: Text('Sage is thinking…', style: ts(13, c: T.sub)),
                    ),
                  ),
              ]),
            );
          }),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: SageTextField(
                controller: _input,
                hint: 'Tell Sage about ${app.name}…',
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send()),
          ),
          const SizedBox(width: 9),
          Tap(
            onTap: _send,
            child: Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration:
                    BoxDecoration(shape: BoxShape.circle, color: T.gold),
                child: Text('↑', style: ts(18, w: FontWeight.w800, c: kInk))),
          ),
        ]),
      ];
}
