import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:get/get.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/features/apps/app_setup.dart';
import 'package:sage/features/circle/screens/circle_screen.dart';
import 'package:sage/features/limits/screens/limit_flow_screen.dart';
import 'package:sage/features/main/controller/dashboard_controller.dart';
import 'package:sage/features/main/controller/main_controller.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/features/main/screens/home_screen.dart';
import 'package:sage/features/main/screens/overlay_screens.dart';
import 'package:sage/features/main/screens/sage_age_screen.dart';
import 'package:sage/features/mentor/screens/mentor_screen.dart';
import 'package:sage/features/settings/screens/settings_screen.dart';
import 'package:sage/features/trends/screens/trends_screen.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:sage/utils/helpers/helpers.dart';

/// Main shell. Mirrors the React logic: lock mode > overlay > tabs. Changing the theme remounts everything.
class NavigationMenu extends StatelessWidget {
  const NavigationMenu({super.key});

  Widget _overlay(OverlayKind k, MainController m) {
    switch (k) {
      case OverlayKind.limit:
        return const LimitFlowScreen();
      case OverlayKind.report:
        return const WeeklyReportScreen();
      case OverlayKind.achieve:
        return const AchievementsScreen();
      case OverlayKind.apps:
        return const AppsManagerScreen();
      case OverlayKind.mentor:
        return const MentorScreen();
      case OverlayKind.pillar:
        return PillarDetailScreen(initial: m.pillarId.value);
      case OverlayKind.share:
        return const ShareCardScreen();
    }
  }

  Widget _tab(MainTab t) {
    switch (t) {
      case MainTab.today:
        return const HomeScreen();
      case MainTab.trends:
        return const TrendsScreen();
      case MainTab.sageage:
        return const SageAgeScreen();
      case MainTab.circle:
        return const CircleScreen();
      case MainTab.settings:
        return const SettingsScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = Get.find<UserController>();
    final m = Get.find<MainController>();
    final d = Get.find<DashboardController>();
    return Scaffold(
      backgroundColor: T.bg,
      resizeToAvoidBottomInset: false,
      body: Obx(() {
        final themeKey = u.themeKey.value;
        if (!d.ready.value) {
          return KeyedSubtree(
              key: ValueKey('wait$themeKey'), child: ColoredBox(color: T.bg));
        }
        Widget body;
        if (m.locked.value) {
          body = const LockModeScreen();
        } else if (m.overlay.value != null) {
          body = _overlay(m.overlay.value!, m);
        } else {
          final tab = m.tab.value;
          body = Stack(
            children: [
              Positioned.fill(
                  child: FadeIn(key: ValueKey(tab), child: _tab(tab))),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _FloatingNavBar(
                  selected: tab,
                  onTap: (t) {
                    hap(Haptic.light);
                    m.tab.value = t;
                  },
                ),
              ),
              // "Choose / name / pick your apps again" reminder. Only on the tabs, never over a flow.
              Positioned(
                left: 14,
                right: 14,
                top: kTop - 6,
                child: const AppsReminderBanner(),
              ),
            ],
          );
        }
        final c = m.celebrate.value;
        return KeyedSubtree(
          key: ValueKey(themeKey),
          child: Stack(
            children: [
              Positioned.fill(child: body),
              if (u.profile.value.redLight &&
                  !m.locked.value &&
                  m.overlay.value == null)
                const Positioned.fill(
                    child: IgnorePointer(
                        child: ColoredBox(
                            color: Color.fromRGBO(255, 72, 0, 0.20)))),
              if (c != null)
                Positioned.fill(
                    child: Celebration(
                        key: ValueKey(c.title),
                        title: c.title,
                        sub: c.sub,
                        onDone: () => m.celebrate.value = null)),
            ],
          ),
        );
      }),
    );
  }
}

// ─────────────────────────────────────────────
// NAV ITEM MODEL
// ─────────────────────────────────────────────
class _NavItem {
  const _NavItem({
    required this.tab,
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.isCenter = false,
  });
  final MainTab tab;
  final IconData icon, activeIcon;
  final String label;
  final bool isCenter;
}

/// Order MUST match the MainTab order. The center item (SAGE-AGE) is the raised button.
const List<_NavItem> _items = [
  _NavItem(
      tab: MainTab.today,
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Today'),
  _NavItem(
      tab: MainTab.trends,
      icon: Icons.bar_chart_rounded,
      activeIcon: Icons.bar_chart_rounded,
      label: 'Trends'),
  _NavItem(
      tab: MainTab.sageage,
      icon: Icons.eco_rounded,
      activeIcon: Icons.eco_rounded,
      label: 'SAGE-AGE',
      isCenter: true),
  _NavItem(
      tab: MainTab.circle,
      icon: Icons.group_outlined,
      activeIcon: Icons.group_rounded,
      label: 'Circle'),
  _NavItem(
      tab: MainTab.settings,
      icon: Icons.settings_outlined,
      activeIcon: Icons.settings_rounded,
      label: 'Settings'),
];

// ─────────────────────────────────────────────
// FLOATING NAV BAR
// ─────────────────────────────────────────────
// Slots use flex weights: normal items = 10, center slot = 13. The SAME weights drive the Expanded
// widgets AND the pill / button position math, so everything stays aligned on every screen.
class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({required this.selected, required this.onTap});
  final MainTab selected;
  final ValueChanged<MainTab> onTap;

  static const int _normalFlex = 10;
  static const int _centerFlex = 13;

  int _flexOf(int i) => _items[i].isCenter ? _centerFlex : _normalFlex;

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final bool dark = T.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final double barWidth = width > 560 ? 520 : width - 16;
        final double barLeft = (width - barWidth) / 2;

        final int totalFlex =
            List.generate(_items.length, _flexOf).reduce((a, b) => a + b);
        final double unit = barWidth / totalFlex;

        double slotStart(int index) {
          int before = 0;
          for (int i = 0; i < index; i++) {
            before += _flexOf(i);
          }
          return before * unit;
        }

        double slotWidth(int index) => _flexOf(index) * unit;

        final double pillWidth =
            (_normalFlex * unit - 14).clamp(36.0, 60.0).toDouble();

        const double barHeight = 60;
        const double topPad = 20; // room for the raised center button
        const double bottomPad = 6;
        const double sellSize = 54;
        const double sellRing = 4;
        const double sellTop = 4;

        final double stripHeight = topPad + barHeight + bottomPad + bottomInset;

        final int selectedIndex = _items.indexWhere((e) => e.tab == selected);
        final int centerIndex = _items.indexWhere((e) => e.isCenter);
        final bool centerActive = selectedIndex == centerIndex;

        final double centerX =
            barLeft + slotStart(centerIndex) + slotWidth(centerIndex) / 2;

        return SizedBox(
          height: stripHeight,
          child: Stack(
            children: [
              // Frosted blur layer over the whole strip (including the home-indicator area)
              Positioned.fill(
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                    child: Container(
                        color: (dark ? Colors.black : Colors.white)
                            .withValues(alpha: dark ? 0.12 : 0.10)),
                  ),
                ),
              ),

              // The floating bar
              Padding(
                padding: EdgeInsets.only(
                    top: topPad, bottom: bottomPad + bottomInset),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: barWidth,
                      height: barHeight,
                      decoration: BoxDecoration(
                        color: T.card,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                            color: dark
                                ? Colors.white.withValues(alpha: 0.06)
                                : Colors.black.withValues(alpha: 0.04)),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black
                                  .withValues(alpha: dark ? 0.28 : 0.1),
                              blurRadius: 24,
                              offset: const Offset(0, 10)),
                        ],
                      ),
                      child: Stack(
                        children: [
                          // Sliding pill (fades out when the center button is active, it is its own highlight)
                          AnimatedPositioned(
                            duration: const Duration(milliseconds: 320),
                            curve: Curves.easeOutCubic,
                            left: slotStart(selectedIndex) +
                                (slotWidth(selectedIndex) - pillWidth) / 2,
                            top: 8,
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 200),
                              opacity: centerActive ? 0 : 1,
                              child: Container(
                                width: pillWidth,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: T.gold
                                      .withValues(alpha: dark ? 0.22 : 0.14),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                          ),
                          Row(
                            children: List.generate(_items.length, (index) {
                              final item = _items[index];
                              final bool active = index == selectedIndex;
                              final Color color = active ? T.gold : T.sub;

                              // Center slot: label only; the button itself is drawn above, in the outer Stack.
                              if (item.isCenter) {
                                return Expanded(
                                  flex: _centerFlex,
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(26),
                                      onTap: () => onTap(item.tab),
                                      child: Align(
                                        alignment: Alignment.bottomCenter,
                                        child: Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 9),
                                          child: Text(
                                            item.label,
                                            maxLines: 1,
                                            style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: T.gold,
                                                height: 1.0,
                                                decoration:
                                                    TextDecoration.none),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }

                              // Normal item
                              return Expanded(
                                flex: _normalFlex,
                                child: SizedBox(
                                  height: barHeight,
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(26),
                                      onTap: () => onTap(item.tab),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          AnimatedScale(
                                            duration: const Duration(
                                                milliseconds: 320),
                                            curve: Curves.easeOutCubic,
                                            scale: active ? 1.0 : 0.92,
                                            child: Icon(
                                                active
                                                    ? item.activeIcon
                                                    : item.icon,
                                                size: 21,
                                                color: color),
                                          ),
                                          const SizedBox(height: 3),
                                          AnimatedDefaultTextStyle(
                                            duration: const Duration(
                                                milliseconds: 220),
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: active
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: color,
                                              height: 1.0,
                                              decoration: TextDecoration.none,
                                            ),
                                            child: Text(item.label,
                                                maxLines: 1,
                                                overflow:
                                                    TextOverflow.ellipsis),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Raised center button (SAGE-AGE): dark "puck" with a gold ring and the living leaf
              Positioned(
                left: centerX - sellSize / 2,
                top: sellTop,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(_items[centerIndex].tab),
                  child: AnimatedScale(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutBack,
                    scale: centerActive ? 1.08 : 1.0,
                    child: Container(
                      width: sellSize,
                      height: sellSize,
                      padding: const EdgeInsets.all(sellRing),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color:
                            T.bg, // ring that "cuts" the button out of the bar
                        boxShadow: [
                          BoxShadow(
                              color: T.gold.withValues(alpha: 0.45),
                              blurRadius: 16,
                              offset: const Offset(0, 6))
                        ],
                      ),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: T.bg2,
                          border: Border.all(color: T.gold, width: 2),
                        ),
                        child: const LeafLifeIcon(size: 22),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A leaf with a mood: happy (smile) or dying (frown and a tear).
class MoodLeaf extends StatelessWidget {
  const MoodLeaf(
      {super.key, this.size = 28, required this.color, this.happy = true});
  final double size;
  final Color color;
  final bool happy;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size(size, size * 1.1), painter: _MoodLeafPainter(color, happy));
}

class _MoodLeafPainter extends CustomPainter {
  _MoodLeafPainter(this.color, this.happy);
  final Color color;
  final bool happy;

  Paint _stroke(Color c, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..color = c;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 110);
    final leaf = Path()
      ..moveTo(50, 6)
      ..cubicTo(20, 30, 18, 72, 50, 102)
      ..cubicTo(82, 72, 80, 30, 50, 6)
      ..close();
    canvas.drawPath(leaf, Paint()..color = color);
    canvas.drawPath(leaf, _stroke(happy ? T.gold : const Color(0xFF5A4A30), 3));
    const eye = Color(0xFF12211A);
    canvas.drawCircle(const Offset(41, 52), 4.5, Paint()..color = eye);
    canvas.drawCircle(const Offset(59, 52), 4.5, Paint()..color = eye);
    canvas.drawPath(
      Path()
        ..moveTo(41, happy ? 66 : 70)
        ..quadraticBezierTo(50, happy ? 73 : 63, 59, happy ? 66 : 70),
      _stroke(eye, 3),
    );
    if (!happy) {
      canvas.drawPath(
        Path()
          ..moveTo(41, 57)
          ..quadraticBezierTo(39, 65, 42, 69),
        _stroke(const Color(0xFF6FA8D6), 3),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MoodLeafPainter old) =>
      old.color != color || old.happy != happy;
}

/// SAGE-AGE icon: glows ~30s, wilts and sinks ~9s, then the puck springs it back. Forever.
class LeafLifeIcon extends StatefulWidget {
  const LeafLifeIcon({super.key, this.size = 26});
  final double size;

  @override
  State<LeafLifeIcon> createState() => _LeafLifeIconState();
}

class _LeafLifeIconState extends State<LeafLifeIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _life =
      AnimationController.unbounded(vsync: this, value: 1);

  @override
  void initState() {
    super.initState();
    _loop();
  }

  Future<void> _loop() async {
    while (mounted) {
      await Future<void>.delayed(const Duration(seconds: 30));
      if (!mounted) return;
      await _life.animateTo(0,
          duration: const Duration(milliseconds: 1100),
          curve: Curves.easeInCubic);
      await Future<void>.delayed(const Duration(seconds: 9));
      if (!mounted) return;
      await _life.animateWith(SpringSimulation(
          const SpringDescription(mass: 1, stiffness: 150, damping: 12),
          0,
          1,
          0));
    }
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s + 10,
      height: s * 1.25,
      child: AnimatedBuilder(
        animation: _life,
        builder: (_, __) {
          final v = _life.value;
          final alive = v.clamp(0.0, 1.0).toDouble();
          return Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Container(
                  width: s * 0.72,
                  height: 2,
                  margin: const EdgeInsets.only(bottom: 1),
                  decoration: BoxDecoration(
                      color: T.line, borderRadius: BorderRadius.circular(1))),
              Transform.translate(
                offset: Offset(0, 10 * (1 - v)),
                child: Transform.rotate(
                  angle: 16 * (1 - v) * math.pi / 180,
                  child: Transform.scale(
                    scale: 0.8 + 0.2 * v,
                    child: Stack(
                      children: [
                        Opacity(
                          opacity: alive,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: s * 0.6,
                                height: s * 0.6,
                                decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                          color: const Color(0xFF4FD17A)
                                              .withAlpha(150),
                                          blurRadius: 9)
                                    ]),
                              ),
                              MoodLeaf(size: s, color: const Color(0xFF49C277)),
                            ],
                          ),
                        ),
                        Opacity(
                            opacity: 1 - alive,
                            child: MoodLeaf(
                                size: s,
                                color: const Color(0xFF7A5A34),
                                happy: false)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
