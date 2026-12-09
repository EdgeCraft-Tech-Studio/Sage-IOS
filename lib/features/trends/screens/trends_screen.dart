import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sage/common/widgets/sage_visuals.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/data/mock/mock_data.dart';
import 'package:sage/data/models/sage_models.dart';
import 'package:sage/features/main/controller/dashboard_controller.dart';
import 'package:sage/features/main/controller/main_controller.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/features/trends/screens/trends_widgets.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:sage/utils/helpers/helpers.dart';

class TrendsScreen extends StatefulWidget {
  const TrendsScreen({super.key});

  @override
  State<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends State<TrendsScreen> {
  final _u = Get.find<UserController>();
  final _d = Get.find<DashboardController>();
  final _m = Get.find<MainController>();

  String _view = 'Week';
  int _weekOffset = 0;
  int _sel = 6;
  bool _showAll = false;
  ({AppUsage app, bool chat})? _appSel;
  double _dx = 0;

  List<Map<String, int>> get _week => _d.weekData(_weekOffset);
  int get _daysAgo => -_weekOffset * 7 + (6 - _sel);
  bool get _canNewer => _view == 'Week' ? _weekOffset < 0 : _daysAgo > 0;
  DateTime get _dayDate => DateTime.now().subtract(Duration(days: _daysAgo));

  String get _weekLabel => _weekOffset == 0
      ? 'This week'
      : _weekOffset == -1
          ? 'Last week'
          : '${-_weekOffset} weeks ago';

  String _dayLabel({required bool long}) => _daysAgo == 0
      ? 'Today'
      : _daysAgo == 1
          ? 'Yesterday'
          : fmtDay(_dayDate, long: long);

  void _older() => setState(() {
        if (_view == 'Week') {
          if (_weekOffset > -12) _weekOffset--;
        } else if (_sel > 0) {
          _sel--;
        } else if (_weekOffset > -12) {
          _weekOffset--;
          _sel = 6;
        }
      });

  void _newer() => setState(() {
        if (_view == 'Week') {
          if (_weekOffset < 0) _weekOffset++;
        } else if (_daysAgo > 0) {
          if (_sel < 6) {
            _sel++;
          } else if (_weekOffset < 0) {
            _weekOffset++;
            _sel = 0;
          }
        }
      });

  /// Minutes an app used inside whatever scope the chart is showing.
  double _appMin(AppUsage app) {
    final denom = _d.s.apps
        .where((a) => a.cat == app.cat)
        .fold<double>(0, (s, a) => s + a.w);
    final share = app.w / (denom == 0 ? 1 : denom);
    if (_view == 'Day') return (_week[_sel][app.cat] ?? 0) * share;
    return List.generate(7, (i) => _week[i][app.cat] ?? 0)
            .fold<int>(0, (a, b) => a + b) *
        share;
  }

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Positioned.fill(
              child: Image.asset(SageImages.pond, fit: BoxFit.cover)),
          Positioned.fill(
              child: ColoredBox(
                  color: T.dark
                      ? const Color.fromRGBO(16, 18, 13, 0.62)
                      : const Color.fromRGBO(245, 242, 234, 0.55))),
          Positioned.fill(
            child: Obx(() {
              final p = _u.profile.value;
              final limit = p.limitHours;
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(22, kTop, 22, 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                          child: Text('Trends',
                              style: ts(26, w: FontWeight.w700))),
                      if (p.paid)
                        Tap(
                          onTap: () => _m.open(OverlayKind.report),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 13, vertical: 7),
                            decoration: BoxDecoration(
                                color: T.card,
                                border: Border.all(color: T.line),
                                borderRadius: BorderRadius.circular(100)),
                            child: Text("This week's report  ›",
                                style: ts(12.5, w: FontWeight.w700, c: T.gold)),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 14),
                    if (!p.paid)
                      FreeUsageChart(limit: limit)
                    else
                      _chart(limit),
                    if (p.paid)
                      AppsSection(
                        appMin: _appMin,
                        scopeLabel: _view == 'Week'
                            ? _weekLabel
                            : _dayLabel(long: false),
                        scopeDays: _view == 'Week' ? 7 : 1,
                        dailyLimit: limit,
                        struggleApps: p.struggleApps,
                        showAll: _showAll,
                        onToggleAll: () => setState(() => _showAll = !_showAll),
                        onOpen: (a, chat) =>
                            setState(() => _appSel = (app: a, chat: chat)),
                      )
                    else
                      const Padding(
                        padding: EdgeInsets.only(top: 16),
                        child: LockCard(
                          title:
                              'This is the mirror. The coaching is the point.',
                          line:
                              "Free SAGE shows you this week's totals. The per-app breakdown, daily detail, your limits and the insights that tell you what to do next wake up with your membership.",
                          cta: 'Unlock insights',
                        ),
                      ),
                  ],
                ),
              );
            }),
          ),
          if (_showAll && _appSel == null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 104,
              child: FadeIn(
                child: Center(
                  child: Tap(
                    onTap: () {
                      hap(Haptic.light);
                      setState(() => _showAll = false);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 26, vertical: 11),
                      decoration: BoxDecoration(
                        color: T.gold,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: const [
                          BoxShadow(
                              color: Color(0x40000000),
                              blurRadius: 10,
                              offset: Offset(0, 4))
                        ],
                      ),
                      child: Text('Show less  ↑',
                          style: ts(13.5, w: FontWeight.w800, c: kInk)),
                    ),
                  ),
                ),
              ),
            ),
          if (_appSel != null)
            Positioned.fill(
              child: AppModal(
                key: ValueKey(_appSel!.app.name),
                app: _appSel!.app,
                daily: _view == 'Day',
                startChat: _appSel!.chat,
                onClose: () => setState(() => _appSel = null),
              ),
            ),
        ],
      );

  Widget _chart(double limit) {
    final week = _week;
    final prev = _d.weekData(_weekOffset - 1);
    double avgOf(List<Map<String, int>> w) =>
        List.generate(7, (i) => dayTotalMin(w, i))
            .fold<int>(0, (a, b) => a + b) /
        7;
    final avg = avgOf(week), prevAvg = avgOf(prev);
    final total = avg * 7;
    final delta = prevAvg > 0 ? ((avg - prevAvg) / prevAvg * 100).round() : 0;
    final selTotal = dayTotalMin(week, _sel);
    double scopeMin(String k) => _view == 'Week'
        ? List.generate(7, (i) => week[i][k] ?? 0)
            .fold<int>(0, (a, b) => a + b)
            .toDouble()
        : (week[_sel][k] ?? 0).toDouble();

    return GestureDetector(
      onHorizontalDragStart: (_) => _dx = 0,
      onHorizontalDragUpdate: (g) => _dx += g.delta.dx,
      onHorizontalDragEnd: (_) {
        if (_dx > 42) {
          hap(Haptic.light);
          _older();
        } else if (_dx < -42 && _canNewer) {
          hap(Haptic.light);
          _newer();
        }
      },
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.all(3),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
                color: T.bg2,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: T.line)),
            child: Row(children: [
              for (final v in const ['Week', 'Day'])
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      hap(Haptic.light);
                      setState(() => _view = v);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          color: _view == v ? T.gold : Colors.transparent,
                          borderRadius: BorderRadius.circular(9)),
                      child: Text(v,
                          style: ts(13,
                              w: FontWeight.w700,
                              c: _view == v ? kInk : T.sub)),
                    ),
                  ),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              Tap(
                onTap: () {
                  hap(Haptic.light);
                  _older();
                },
                child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Text('‹',
                        style: ts(20, w: FontWeight.w700, c: T.gold))),
              ),
              Expanded(
                  child: Text(
                      _view == 'Week' ? _weekLabel : _dayLabel(long: true),
                      textAlign: TextAlign.center,
                      style: ts(12.5, w: FontWeight.w700, c: T.sub, ls: 0.5))),
              Opacity(
                opacity: _canNewer ? 1 : 0.25,
                child: Tap(
                  onTap: () {
                    if (_canNewer) {
                      hap(Haptic.light);
                      _newer();
                    }
                  },
                  child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Text('›',
                          style: ts(20, w: FontWeight.w700, c: T.gold))),
                ),
              ),
            ]),
          ),
          if (_view == 'Week') ...[
            Text('Your average day', style: ts(12.5, c: T.sub)),
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(children: [
                Expanded(
                    child: Text(fmtH(avg / 60),
                        style: ts(30, w: FontWeight.w800))),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                      color: (delta <= 0 ? T.good : kOver).withAlpha(0x1F),
                      borderRadius: BorderRadius.circular(100)),
                  child: Text(
                      '${delta <= 0 ? '↓' : '↑'} ${delta.abs()}% vs last week',
                      style: ts(12.5,
                          w: FontWeight.w800, c: delta <= 0 ? T.good : kOver)),
                ),
              ]),
            ),
            WeekBars(
                week: week,
                limit: limit,
                sel: _sel,
                onDayPress: (i) => setState(() {
                      _sel = i;
                      _view = 'Day';
                    })),
            const SizedBox(height: 8),
            Center(
                child: Text('tap a day to open it · swipe for other weeks',
                    style: ts(11, c: T.sub))),
          ] else ...[
            Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(fmtH(selTotal / 60),
                    style: ts(30, w: FontWeight.w800))),
            WeekBars(
                week: week,
                limit: limit,
                sel: _sel,
                highlightOnly: true,
                onDayPress: (i) => setState(() => _sel = i)),
            const SizedBox(height: 18),
            HourBars(day: week[_sel]),
            const SizedBox(height: 8),
            Center(
                child: Text('swipe for other days', style: ts(11, c: T.sub))),
          ],
          Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.only(top: 14),
            decoration:
                BoxDecoration(border: Border(top: BorderSide(color: T.line))),
            child: Row(children: [
              for (final c in kCats.take(3))
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Container(
                              width: 9,
                              height: 9,
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                  color: c.color,
                                  borderRadius: BorderRadius.circular(3))),
                          Expanded(
                              child: Text(c.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      ts(11.5, w: FontWeight.w600, c: T.sub))),
                        ]),
                        const SizedBox(height: 3),
                        Text(fmtH(scopeMin(c.key) / 60),
                            style: ts(14.5, w: FontWeight.w800)),
                      ]),
                ),
            ]),
          ),
          if (_view == 'Week')
            Container(
              margin: const EdgeInsets.only(top: 14),
              padding: const EdgeInsets.only(top: 12),
              decoration:
                  BoxDecoration(border: Border(top: BorderSide(color: T.line))),
              child: Row(children: [
                Expanded(
                    child:
                        Text('Week total', style: ts(14, w: FontWeight.w600))),
                Text(fmtH(total / 60),
                    style: ts(14.5, w: FontWeight.w800, c: T.gold)),
              ]),
            ),
        ]),
      ),
    );
  }
}
