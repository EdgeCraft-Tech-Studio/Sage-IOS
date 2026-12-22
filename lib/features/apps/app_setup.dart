import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart'; 
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:sage/common/widgets/sage_painters.dart';
import 'package:sage/common/widgets/sage_visuals.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/core/native/models/app_selection.dart';
import 'package:sage/core/native/native_contract.dart';
import 'package:sage/features/apps/app_selection_controller.dart';
import 'package:sage/features/main/controller/main_controller.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:sage/utils/helpers/helpers.dart';

AppSelectionController get _apps => Get.find<AppSelectionController>();

// ── Widgets ──────────────────────────────────────────────────────────────────

/// The picked apps. On iPhone: Apple's real app icons with the user's names and stars (a native
/// view, because only iOS can draw an icon from Apple's token). Elsewhere: soft chips.
class PickedAppsView extends StatelessWidget {
  const PickedAppsView({super.key, required this.summary});
  final AppSelectionSummary summary;

  /// Height of one native row. Must stay within 40...80 (checked in Swift).
  static const double rowHeight = 52;

  @override
  Widget build(BuildContext context) {
    if (nativeActive && summary.items.isNotEmpty) {
      // A new key whenever the list or the theme changes, so the native view is rebuilt with it.
      final key = [
        T.dark,
        T.bg.toARGB32(),
        for (final i in summary.items) '${i.kind.wire}:${i.label}:${i.starred}',
      ].join('|');
      return SizedBox(
        height: summary.items.length * rowHeight,
        width: double.infinity,
        child: UiKitView(
          key: ValueKey<String>(key),
          viewType: NativeContract.pickedAppsViewType,
          creationParams: <String, Object>{
            'theme': nativeThemeArgs(T),
            'rowHeight': rowHeight,
          },
          creationParamsCodec: const StandardMessageCodec(),
        ),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final item in summary.items) _PickedChip(item: item),
      ],
    );
  }
}

class _PickedChip extends StatelessWidget {
  const _PickedChip({required this.item});
  final PickedItem item;

  IconData get _icon {
    switch (item.kind) {
      case PickedKind.app:
        return Icons.apps_rounded;
      case PickedKind.category:
        return Icons.grid_view_rounded;
      case PickedKind.site:
        return Icons.language_rounded;
    }
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
        decoration: BoxDecoration(
          color: item.starred ? T.gold.withAlpha(0x22) : T.bg2,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
              color: item.starred ? T.gold.withAlpha(0xAA) : T.line,
              width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(item.starred ? Icons.star_rounded : _icon,
                size: 16, color: item.starred ? T.gold : T.sub),
            const SizedBox(width: 7),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200),
              child: Text(
                item.displayLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ts(14,
                    w: item.isNamed ? FontWeight.w600 : FontWeight.w400,
                    c: item.isNamed ? T.text : T.sub,
                    st: item.isNamed ? null : FontStyle.italic),
              ),
            ),
          ],
        ),
      );
}

/// A friendly card for the states where the picker can't open.
class AppSetupNotice extends StatelessWidget {
  const AppSetupNotice({
    super.key,
    required this.outcome,
    required this.onAllow,
    required this.onRetry,
    this.busy = false,
  });

  final AppPickOutcome outcome;
  final VoidCallback onAllow;
  final VoidCallback onRetry;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final (String title, String body) = switch (outcome) {
      AppPickOutcome.needsPermission => (
          'Screen Time access is off',
          'Sage needs it to see which apps you pick. Your app details stay private with Apple.'
        ),
      AppPickOutcome.unavailable => (
          "This phone can't do that yet",
          'Choosing apps needs Screen Time on a real iPhone. You can set it up later in Settings.'
        ),
      _ => (
          "Couldn't open the app list",
          'Something got in the way. Give it another try.'
        ),
    };
    return AppCard(
      margin: const EdgeInsets.only(top: 18),
      borderColor: T.gold.withAlpha(0x66),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            TinyLeaf(size: 18, color: T.gold),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: ts(16, w: FontWeight.w800))),
          ]),
          const SizedBox(height: 8),
          Text(body, style: ts(14, c: T.sub, lh: 20)),
          if (outcome == AppPickOutcome.needsPermission) ...[
            const SizedBox(height: 16),
            SageButton(
                label: busy ? 'Asking…' : 'Allow Screen Time',
                disabled: busy,
                onPressed: onAllow),
            const SizedBox(height: 10),
            Center(
              child: Tap(
                onTap:
                    busy ? null : () => fireAndForget(_apps.openSystemSettings),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text('Open iPhone Settings',
                      style: ts(14, w: FontWeight.w600, c: T.sub)),
                ),
              ),
            ),
          ] else if (outcome == AppPickOutcome.failed) ...[
            const SizedBox(height: 16),
            SageButton(
                label: 'Try again',
                subtle: true,
                disabled: busy,
                onPressed: onRetry),
          ],
        ],
      ),
    );
  }
}

/// A small, gently floating illustration: the Sage mark with three app bubbles around it.
class AppsIntroArt extends StatefulWidget {
  const AppsIntroArt({super.key});

  @override
  State<AppsIntroArt> createState() => _AppsIntroArtState();
}

class _AppsIntroArtState extends State<AppsIntroArt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 4200))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _bubble(IconData icon, double phase, Offset at) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final t = _c.value * 2 * math.pi + phase;
          return Transform.translate(
            offset: at + Offset(math.cos(t) * 3, math.sin(t) * 6),
            child: child,
          );
        },
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: T.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: T.line),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withAlpha(T.dark ? 0x44 : 0x14),
                  blurRadius: 12,
                  offset: const Offset(0, 4)),
            ],
          ),
          child: Icon(icon, size: 22, color: T.sub),
        ),
      );

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 190,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  T.gold.withAlpha(0x40),
                  T.gold.withAlpha(0x00),
                ]),
              ),
            ),
            Pulse(
              amount: 0.05,
              speed: 1600,
              child: Container(
                width: 92,
                height: 92,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: T.bg2,
                  border: Border.all(color: T.gold, width: 2),
                  boxShadow: [
                    BoxShadow(color: T.gold.withAlpha(0x66), blurRadius: 18)
                  ],
                ),
                child: const SageMark(size: 42),
              ),
            ),
            _bubble(Icons.play_arrow_rounded, 0, const Offset(-104, -38)),
            _bubble(Icons.photo_camera_rounded, 2.1, const Offset(102, -50)),
            _bubble(Icons.sports_esports_rounded, 4.2, const Offset(88, 52)),
            Transform.translate(
              offset: const Offset(-86, 58),
              child: TinyLeaf(size: 22, color: T.good),
            ),
          ],
        ),
      );
}

/// Three short lines explaining the sheet before it opens.
class AppSetupSteps extends StatelessWidget {
  const AppSetupSteps({super.key});

  static const _steps = <(String, String)>[
    ('1', "Pick them in Apple's list"),
    ('2', 'Give each one a name'),
    ('3', 'Star your toughest (up to 3)'),
  ];

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (final (n, text) in _steps)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: T.gold, width: 1.5),
                  ),
                  child: Text(n, style: ts(13, w: FontWeight.w800, c: T.gold)),
                ),
                const SizedBox(width: 14),
                Expanded(
                    child: Text(text, style: ts(15.5, w: FontWeight.w600))),
              ]),
            ),
        ],
      );
}

/// Calls [action] at most once at a time, so double taps can never open two sheets.
class OnceAtATime {
  bool _running = false;
  bool get running => _running;

  Future<T?> run<T>(Future<T> Function() action) async {
    if (_running) return null;
    _running = true;
    try {
      return await action();
    } finally {
      _running = false;
    }
  }
}

/// Pauses briefly so a sheet that just closed finishes its animation before the next UI change.
Future<void> settleAfterSheet() =>
    Future<void>.delayed(const Duration(milliseconds: 120));

/// Short success tap used after a save.
void appsSavedHaptic() => hap(Haptic.success);

/// Never-throwing wrapper: unawaited futures in UI handlers can't crash the app.
void fireAndForget(Future<void> Function() action) {
  unawaited(action().catchError((Object _) {}));
}

// ── Reminder ─────────────────────────────────────────────────────────────────

/// The words for each status that needs the user. Null = nothing to say.
({String title, String sub, String action})? appsReminderText(
  AppsStatus status, {
  required int unnamed,
  required bool returning,
}) {
  switch (status) {
    case AppsStatus.needsSetup:
      return returning
          ? (
              title: 'Welcome back! Pick your apps again',
              sub:
                  'Your app names are saved. Apple’s list starts empty on this phone.',
              action: 'Pick',
            )
          : (
              title: 'Choose the apps Sage should count',
              sub: 'It takes a minute. Until then your daily limit can’t work.',
              action: 'Choose',
            );
    case AppsStatus.needsNames:
      return (
        title:
            unnamed == 1 ? '1 app needs a name' : '$unnamed apps need a name',
        sub: 'Name them so your reports make sense.',
        action: 'Name',
      );
    case AppsStatus.accessOff:
      return (
        title: 'Screen Time access is off',
        sub: 'Sage can’t count or limit your apps. Turn it back on.',
        action: 'Fix',
      );
    case AppsStatus.repick:
      return (
        title: 'Pick your apps again',
        sub:
            'Screen Time was off, so Apple cleared your list. Your names are saved.',
        action: 'Pick',
      );
    case AppsStatus.unknown:
    case AppsStatus.unavailable:
    case AppsStatus.ready:
      return null;
  }
}

/// A soft card that slides in at the top when the apps need the user. Tap → Monitored apps.
/// Closing it snoozes it (1 h, 3 h, 12 h, then daily).
class AppsReminderBanner extends StatelessWidget {
  const AppsReminderBanner({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
        final apps = _apps;
        final visible = apps.reminderVisible;
        final text = appsReminderText(
          apps.status.value,
          unnamed: apps.summary.value?.unnamedCount ?? 0,
          returning: apps.knownNames.isNotEmpty,
        );
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, a) => SlideTransition(
            position:
                Tween<Offset>(begin: const Offset(0, -0.6), end: Offset.zero)
                    .animate(a),
            child: FadeTransition(opacity: a, child: child),
          ),
          child: visible && text != null
              ? _ReminderCard(
                  key: ValueKey(text.title),
                  title: text.title,
                  sub: text.sub,
                  action: text.action,
                  onOpen: () {
                    hap(Haptic.light);
                    Get.find<MainController>().open(OverlayKind.apps);
                  },
                  onClose: () {
                    hap(Haptic.select);
                    fireAndForget(apps.dismissReminder);
                  },
                )
              : const SizedBox(key: ValueKey('none'), width: double.infinity),
        );
      });
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({
    super.key,
    required this.title,
    required this.sub,
    required this.action,
    required this.onOpen,
    required this.onClose,
  });

  final String title, sub, action;
  final VoidCallback onOpen, onClose;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: '$title. $sub',
        child: Tap(
          onTap: onOpen,
          pressedScale: 0.98,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            decoration: BoxDecoration(
              color: T.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: T.gold.withAlpha(0x8C)),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withAlpha(T.dark ? 0x55 : 0x1F),
                    blurRadius: 18,
                    offset: const Offset(0, 6)),
              ],
            ),
            child: Row(children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    shape: BoxShape.circle, color: T.gold.withAlpha(0x26)),
                child: TinyLeaf(size: 18, color: T.gold),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ts(14.5, w: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(sub,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ts(12.5, c: T.sub, lh: 17)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                    color: T.gold, borderRadius: BorderRadius.circular(100)),
                child: Text(action, style: ts(13, w: FontWeight.w800, c: kInk)),
              ),
              Tap(
                onTap: onClose,
                child: Semantics(
                  button: true,
                  label: 'Remind me later',
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(Icons.close_rounded, size: 18, color: T.sub),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}

/// A small gold dot for the Settings row while the apps need the user.
class AppsAttentionDot extends StatelessWidget {
  const AppsAttentionDot({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
        final s = _apps.status.value;
        final show = s == AppsStatus.needsSetup ||
            s == AppsStatus.needsNames ||
            s == AppsStatus.accessOff ||
            s == AppsStatus.repick;
        return AnimatedOpacity(
          opacity: show ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          child: Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(shape: BoxShape.circle, color: T.gold),
          ),
        );
      });
}

/// The value shown on the Settings row "Monitored apps".
String appsSettingsValue(AppsStatus status, AppSelectionSummary? summary) {
  switch (status) {
    case AppsStatus.ready:
      final n = summary?.total ?? 0;
      return n == 1 ? '1 app' : '$n apps';
    case AppsStatus.needsSetup:
      return 'Set up';
    case AppsStatus.needsNames:
      return 'Name';
    case AppsStatus.accessOff:
      return 'Off';
    case AppsStatus.repick:
      return 'Pick again';
    case AppsStatus.unknown:
    case AppsStatus.unavailable:
      return '';
  }
}

// ── Shared screen logic ──────────────────────────────────────────────────────

/// The "choose apps" and "allow Screen Time" actions shared by onboarding and Settings.
/// [issue] holds a problem to show (needs permission, failed, unavailable); null = nothing to show.
mixin AppPickerActions<W extends StatefulWidget> on State<W> {
  AppPickOutcome? issue;

  AppSelectionController get apps => _apps;

  Future<void> pickApps(AppSetupMode mode) async {
    if (apps.busy.value) return;
    final result = await apps.pick(mode);
    await settleAfterSheet();
    if (!mounted) return;
    setState(() {
      switch (result.outcome) {
        case AppPickOutcome.saved:
          issue = null;
        case AppPickOutcome.cancelled:
          break;
        case AppPickOutcome.needsPermission:
        case AppPickOutcome.unavailable:
        case AppPickOutcome.failed:
          issue = result.outcome;
      }
    });
    if (result.outcome == AppPickOutcome.saved) appsSavedHaptic();
  }

  /// Asks Apple for access; when approved, opens the picker straight away.
  Future<void> allowAccess(AppSetupMode mode) async {
    if (apps.busy.value) return;
    final ok = await apps.requestAccess();
    if (!mounted) return;
    if (!ok) {
      setState(() => issue = AppPickOutcome.needsPermission);
      return;
    }
    setState(() => issue = null);
    await pickApps(mode);
  }
}
