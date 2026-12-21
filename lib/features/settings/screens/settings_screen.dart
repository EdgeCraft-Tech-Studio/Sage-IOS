import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sage/common/widgets/sage_painters.dart';
import 'package:sage/common/widgets/sage_visuals.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/core/native/models/app_selection.dart';
import 'package:sage/data/mock/mock_data.dart';
import 'package:sage/features/apps/app_selection_controller.dart';
import 'package:sage/features/apps/app_setup.dart';
import 'package:sage/features/authentication/controller/auth_controller.dart';
import 'package:sage/features/main/controller/dashboard_controller.dart';
import 'package:sage/features/main/controller/main_controller.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:sage/utils/helpers/helpers.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Widget _label(String t, {double top = 24, double bottom = 8}) => Padding(
      padding: EdgeInsets.only(top: top, bottom: bottom),
      child: Text(t, style: ts(12, w: FontWeight.w700, c: T.sub, ls: 2)));

  @override
  Widget build(BuildContext context) {
    final u = Get.find<UserController>();
    final m = Get.find<MainController>();
    final d = Get.find<DashboardController>();
    final auth = Get.find<AuthController>();
    return Obx(() {
      final p = u.profile.value;
      final connected = p.puckConnected;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(22, kTop, 22, 120),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Settings', style: ts(26, w: FontWeight.w700)),
          const SizedBox(height: 20),
          _label('DAILY LIMIT', top: 0, bottom: 10),
          _LimitSlider(
              value0: p.limitHours,
              onSave: (v) => u.up((x) => x.copyWith(limitHours: v))),
          _label('APPEARANCE', bottom: 10),
          Row(children: [
            for (final th in SageColors.all.values)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: th.key == 'life' ? 0 : 8),
                  child: Tap(
                    pressedOpacity: 1,
                    onTap: () {
                      hap(Haptic.select);
                      u.setTheme(th.key);
                    },
                    child: Column(children: [
                      Container(
                        height: 58,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: th.bg,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                                color: th.key == u.themeKey.value
                                    ? T.gold
                                    : T.line,
                                width: th.key == u.themeKey.value ? 2 : 1)),
                        child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                                shape: BoxShape.circle, color: th.gold)),
                      ),
                      const SizedBox(height: 6),
                      Text(th.label,
                          style: ts(11,
                              w: th.key == u.themeKey.value
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              c: th.key == u.themeKey.value ? T.gold : T.sub)),
                    ]),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 10),
          Tap(
            onTap: () {
              hap(Haptic.select);
              u.up((x) => x.copyWith(redLight: !x.redLight));
            },
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                      color: p.redLight ? const Color(0xFFE8945A) : T.line)),
              child: Container(
                color: p.redLight ? const Color(0x22F4C98E) : T.card,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(children: [
                  Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    margin: const EdgeInsets.only(right: 14),
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.redLight ? const Color(0xFFE8945A) : T.bg2,
                        border: p.redLight ? null : Border.all(color: T.line)),
                    child: Text(p.redLight ? '🌙' : '☀️',
                        style: const TextStyle(
                            fontSize: 21, decoration: TextDecoration.none)),
                  ),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Anti-blue-light mode',
                              style: ts(15, w: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(
                              p.redLight
                                  ? 'Warm filter on — kinder on your sleep'
                                  : 'Warm the screen to protect your sleep',
                              style: ts(12, c: T.sub)),
                        ]),
                  ),
                  SageToggle(
                      value: p.redLight,
                      onChanged: (v) => u.up((x) => x.copyWith(redLight: v))),
                ]),
              ),
            ),
          ),
          if (p.redLight)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                  'A warm filter now covers the app to protect your sleep. For a system-wide red screen, also turn on iOS Settings → Accessibility → Color Filters.',
                  style: ts(11.5, c: T.sub, lh: 17)),
            ),
          _label('YOUR PUCK'),
          AppCard(
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: TextFormField(
                    initialValue: p.puck,
                    onChanged: (t) => u.up((x) => x.copyWith(puck: t)),
                    keyboardAppearance:
                        T.dark ? Brightness.dark : Brightness.light,
                    style: ts(17, w: FontWeight.w700),
                    decoration: InputDecoration.collapsed(
                        hintText: 'Sage',
                        hintStyle: ts(17, w: FontWeight.w700, c: T.sub)),
                  ),
                ),
                Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.only(right: 7),
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: connected ? T.good : kOver)),
                Text(connected ? '${d.s.puckBattery}%' : 'Off',
                    style: ts(14, w: FontWeight.w600, c: T.sub)),
              ]),
              Container(
                  height: 1,
                  color: T.line,
                  margin: const EdgeInsets.symmetric(vertical: 14)),
              Row(children: [
                Expanded(
                  child: Text.rich(
                      TextSpan(style: ts(14, w: FontWeight.w600), children: [
                    const TextSpan(text: 'Connection · '),
                    TextSpan(
                        text: connected ? 'Connected' : 'Disconnected',
                        style: ts(14,
                            w: FontWeight.w800, c: connected ? T.good : kOver)),
                  ])),
                ),
                // TODO(native): reflect the real puck connection state; this toggle is a demo control.
                SageToggle(
                    value: connected,
                    onChanged: (v) =>
                        u.up((x) => x.copyWith(puckConnected: v))),
              ]),
            ]),
          ),
          _label('APPS & ACCESS'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
            child: Column(children: [
              Obx(() {
                final apps = Get.find<AppSelectionController>();
                final native = apps.isNative;
                return _Row(
                    label: 'Monitored apps',
                    lead: native ? const AppsAttentionDot() : null,
                    value: native
                        ? appsSettingsValue(
                            apps.status.value, apps.summary.value)
                        : (p.struggleApps.length == kApps.length
                            ? 'ALL'
                            : '${p.struggleApps.length}'),
                    onTap: () => m.open(OverlayKind.apps));
              }),
              _ToggleRow(
                  label: 'Notifications',
                  value: p.notif,
                  last: true,
                  onChanged: (v) => u.up((x) => x.copyWith(notif: v))),
            ]),
          ),
          _label('MEMBERSHIP'),
          Tap(
            onTap: () {
              hap(Haptic.select);
              u.up((x) => x.copyWith(paid: !x.paid));
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                  color: p.paid ? T.gold.withAlpha(0x18) : T.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.paid ? T.gold : T.line)),
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.paid ? 'SAGE is active' : 'Free mode',
                            style: ts(15, w: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(
                            p.paid
                                ? 'Yearly · full mentor unlocked'
                                : 'Tracking only — mentor is asleep',
                            style: ts(12, c: T.sub)),
                      ]),
                ),
                SageToggle(
                    value: p.paid,
                    onChanged: (v) => u.up((x) => x.copyWith(paid: v))),
              ]),
            ),
          ),
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                  'Demo switch — flip this to preview exactly what a non-subscriber sees. Real purchases happen at sageband.co.',
                  style: ts(11, c: T.sub, lh: 16))),
          const SizedBox(height: 10),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
            child: Column(children: [
              _Row(
                  label: p.paid ? 'Plan' : 'Status',
                  value: p.paid ? 'Yearly · \$149' : 'Not subscribed'),
              _Row(
                  label: p.paid ? 'Manage or cancel' : 'Start membership',
                  onTap: openSageSite,
                  last: true),
            ]),
          ),
          _label('ACCOUNT'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
            child: Column(children: [
              _Row(label: 'Signed in as', value: auth.email),
              _Row(label: 'Sign out', onTap: auth.signOut),
              _Row(
                  label: 'Delete account',
                  last: true,
                  onTap: () => _confirmDelete(context, auth)),
            ]),
          ),
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                  'Deleting your account permanently removes your data.',
                  style: ts(11, c: T.sub, lh: 16))),
          const SizedBox(height: 24),
          SageButton(
              label: 'Restart demo — re-run setup',
              subtle: true,
              onPressed: auth.signOut),
          const SizedBox(height: 28),
          Center(
              child: Column(children: [
            const Wordmark(size: 28),
            const SizedBox(height: 6),
            Text('v10 · sageband.co', style: ts(12, c: T.sub))
          ])),
        ]),
      );
    });
  }

  void _confirmDelete(BuildContext context, AuthController auth) {
    showAdaptiveDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog.adaptive(
        title: const Text('Delete account?'),
        content: const Text(
            'This permanently removes your account and all your data. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              auth.deleteAccount();
            },
            child: const Text('Delete', style: TextStyle(color: kOver)),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(
      {required this.label,
      this.value,
      this.onTap,
      this.last = false,
      this.lead});
  final String label;
  final String? value;

  /// Optional small marker before the value (e.g. the gold "needs you" dot).
  final Widget? lead;
  final VoidCallback? onTap;
  final bool last;

  @override
  Widget build(BuildContext context) => Tap(
        pressedOpacity: 1,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 15),
          decoration: BoxDecoration(
              border: Border(
                  bottom:
                      BorderSide(color: last ? Colors.transparent : T.line))),
          child: Row(children: [
            Expanded(child: Text(label, style: ts(15))),
            if (lead != null) lead!,
            if (value != null)
              Flexible(
                  child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text(value!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ts(14, c: T.sub)))),
            if (onTap != null) Text('›', style: ts(18, c: T.sub)),
          ]),
        ),
      );
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow(
      {required this.label,
      required this.value,
      required this.onChanged,
      this.last = false});
  final String label;
  final bool value, last;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
            border: Border(
                bottom: BorderSide(color: last ? Colors.transparent : T.line))),
        child: Row(children: [
          Expanded(child: Text(label, style: ts(15))),
          SageToggle(value: value, onChanged: onChanged)
        ]),
      );
}

/// Big draggable daily-limit control with live guidance and a Save confirm.
class _LimitSlider extends StatefulWidget {
  const _LimitSlider({required this.value0, required this.onSave});
  final double value0;
  final ValueChanged<double> onSave;

  @override
  State<_LimitSlider> createState() => _LimitSliderState();
}

class _LimitSliderState extends State<_LimitSlider> {
  static const _min = 1.0, _max = 8.0, _step = 0.25;
  late double _val = widget.value0;
  double _start = 0, _dx = 0, _w = 0;

  @override
  void didUpdateWidget(covariant _LimitSlider old) {
    super.didUpdateWidget(old);
    if (old.value0 != widget.value0) _val = widget.value0;
  }

  String _note(double v) => v <= 1.5
      ? 'Elite — very few live here. You’ll fight for every day.'
      : v <= 2.5
          ? 'Strong. A focused, intentional life.'
          : v <= 3.5
              ? 'A healthy balance for most people.'
              : v <= 5
                  ? 'Average — there are real hours to win back here.'
                  : 'High. Let’s bring this down together, a little at a time.';

  @override
  Widget build(BuildContext context) {
    final pct = (_val - _min) / (_max - _min);
    final dirty = (_val - widget.value0).abs() > 0.001;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Daily screen-time limit', style: ts(12.5, c: T.sub)),
        Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 14),
            child:
                Text(fmtH(_val), style: ts(36, w: FontWeight.w800, c: T.gold))),
        LayoutBuilder(builder: (_, box) {
          _w = box.maxWidth;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) {
              _start = _val;
              _dx = 0;
              hap(Haptic.light);
            },
            onHorizontalDragUpdate: (g) {
              _dx += g.delta.dx;
              if (_w == 0) return;
              var nv = _start + (_dx / _w) * (_max - _min);
              nv = (nv / _step).round() * _step;
              nv = nv.clamp(_min, _max).toDouble();
              if (nv != _val) setState(() => _val = nv);
            },
            child: SizedBox(
              height: 40,
              child: Stack(alignment: Alignment.centerLeft, children: [
                Container(
                    height: 8,
                    decoration: BoxDecoration(
                        color: T.line, borderRadius: BorderRadius.circular(4))),
                FractionallySizedBox(
                    widthFactor: pct.clamp(0.0, 1.0).toDouble(),
                    child: Container(
                        height: 8,
                        decoration: BoxDecoration(
                            color: T.gold,
                            borderRadius: BorderRadius.circular(4)))),
                Positioned(
                  left: (pct * _w - 13)
                      .clamp(0.0, (_w - 26).clamp(0.0, double.infinity))
                      .toDouble(),
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: T.gold,
                        border: Border.all(color: T.bg, width: 3),
                        boxShadow: const [
                          BoxShadow(
                              color: Color(0x33000000),
                              blurRadius: 4,
                              offset: Offset(0, 2))
                        ]),
                  ),
                ),
              ]),
            ),
          );
        }),
        Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('1h', style: ts(10.5, c: T.sub)),
                  Text('8h', style: ts(10.5, c: T.sub))
                ])),
        Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_note(_val), style: ts(13.5, lh: 19))),
        const SizedBox(height: 14),
        SageButton(
          label: dirty ? 'Save ${fmtH(_val)} limit' : 'Saved ✓',
          disabled: !dirty,
          onPressed: () {
            hap(Haptic.success);
            widget.onSave(_val);
          },
        ),
      ]),
    );
  }
}

/// Overlay: pick which apps SAGE watches.
/// Real iPhone: the saved selection + "Edit apps" (Apple's picker). Elsewhere: the preview list.
class AppsManagerScreen extends StatelessWidget {
  const AppsManagerScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      Get.find<AppSelectionController>().isNative
          ? const _AppsManagerNative()
          : const _AppsManagerPreview();
}

class _AppsManagerNative extends StatefulWidget {
  const _AppsManagerNative();

  @override
  State<_AppsManagerNative> createState() => _AppsManagerNativeState();
}

class _AppsManagerNativeState extends State<_AppsManagerNative>
    with AppPickerActions<_AppsManagerNative> {
  @override
  void initState() {
    super.initState();
    fireAndForget(apps.recheck);
  }

  @override
  Widget build(BuildContext context) {
    final m = Get.find<MainController>();
    return FadeIn(
      child: Container(
        color: T.bg,
        padding: EdgeInsets.fromLTRB(22, kTop + 8, 22, 0),
        child: Obx(() {
          final status = apps.status.value;
          final summary = apps.summary.value;
          final busy = apps.busy.value;
          final returning = apps.knownNames.isNotEmpty;

          Widget card;
          String button;
          VoidCallback? action;
          const mode = AppSetupMode.settings;
          switch (status) {
            case AppsStatus.unknown:
            case AppsStatus.unavailable:
              card = const SizedBox(
                  key: ValueKey('loading'),
                  height: 120,
                  child: Center(child: CircularProgressIndicator.adaptive()));
              button = 'Choose apps';
              action = null;
            case AppsStatus.accessOff:
              card = AppSetupNotice(
                key: const ValueKey('off'),
                outcome: AppPickOutcome.needsPermission,
                busy: busy,
                onAllow: () => fireAndForget(() => allowAccess(mode)),
                onRetry: () {},
              );
              button = 'Turn on Screen Time';
              action = () => fireAndForget(() => allowAccess(mode));
            case AppsStatus.repick:
              card = _InfoCard(
                key: const ValueKey('repick'),
                title: 'Pick your apps again',
                body:
                    'Screen Time was turned off, so Apple cleared your list. Your names are saved: tap them while naming.',
              );
              button = 'Pick apps again';
              action = () => fireAndForget(() => pickApps(AppSetupMode.repick));
            case AppsStatus.needsSetup:
              card = _InfoCard(
                key: const ValueKey('empty'),
                title: returning ? 'Welcome back!' : 'No apps picked yet',
                body: returning
                    ? 'Your app names are saved. Apple’s list starts empty on this phone, so pick your apps again.'
                    : 'Choose the apps that pull you in. Only these count toward your daily limit.',
              );
              button = 'Choose apps';
              action = () => fireAndForget(() => pickApps(mode));
            case AppsStatus.needsNames:
            case AppsStatus.ready:
              card = AppCard(
                key: const ValueKey('list'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(summary?.countText ?? '',
                        style: ts(15, w: FontWeight.w800)),
                    if (status == AppsStatus.needsNames)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                            summary?.unnamedCount == 1
                                ? '1 app needs a name'
                                : '${summary?.unnamedCount ?? 0} apps need a name',
                            style: ts(13, w: FontWeight.w700, c: T.gold)),
                      ),
                    const SizedBox(height: 14),
                    if (summary != null && !summary.isEmpty)
                      PickedAppsView(summary: summary),
                  ],
                ),
              );
              button =
                  status == AppsStatus.needsNames ? 'Name them' : 'Edit apps';
              action = () => fireAndForget(() => pickApps(mode));
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Tap(
                  onTap: busy ? null : m.close,
                  child: Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text('‹  Back', style: ts(15, c: T.sub)))),
              Text('Monitored apps', style: ts(26, w: FontWeight.w700)),
              Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 16),
                  child: Text(
                      'Only these count toward your daily limit. Starred ones get Sage’s closest eye.',
                      style: ts(14, c: T.sub, lh: 20))),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 40),
                  children: [
                    AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: card),
                    if (issue != null && status != AppsStatus.accessOff)
                      AppSetupNotice(
                          outcome: issue!,
                          busy: busy,
                          onAllow: () => fireAndForget(() => allowAccess(mode)),
                          onRetry: () => fireAndForget(() => pickApps(mode))),
                    const SizedBox(height: 20),
                    SageButton(
                      label: busy ? 'Opening…' : button,
                      disabled: busy || action == null,
                      onPressed: action,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(
                        'Apple keeps the real app list private on your iPhone. Sage only sees the names you type, and keeps them with your account.',
                        textAlign: TextAlign.center,
                        style: ts(12.5, c: T.sub, lh: 18),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({super.key, required this.title, required this.body});
  final String title, body;

  @override
  Widget build(BuildContext context) => AppCard(
        borderColor: T.gold.withAlpha(0x66),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: TinyLeaf(size: 20, color: T.gold),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: ts(16, w: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(body, style: ts(14, c: T.sub, lh: 20)),
              ],
            ),
          ),
        ]),
      );
}

class _AppsManagerPreview extends StatelessWidget {
  const _AppsManagerPreview();

  @override
  Widget build(BuildContext context) {
    final u = Get.find<UserController>();
    final m = Get.find<MainController>();
    return FadeIn(
      child: Container(
        color: T.bg,
        padding: EdgeInsets.fromLTRB(22, kTop + 8, 22, 0),
        child: Obx(() {
          final list = u.profile.value.struggleApps;
          final allOn = list.length == kApps.length;
          void toggle(String a) => u.up((x) => x.copyWith(
              struggleApps: list.contains(a)
                  ? list.where((e) => e != a).toList()
                  : [...list, a]));
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Tap(
                    onTap: m.close,
                    child: Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text('‹  Back', style: ts(15, c: T.sub)))),
                Text('Monitored apps', style: ts(26, w: FontWeight.w700)),
                Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 16),
                    child: Text(
                        'Tap to add or remove. These count against your limit.',
                        style: ts(14, c: T.sub))),
                Expanded(
                  child: ListView(
                      padding: const EdgeInsets.only(bottom: 40),
                      children: [
                        Tap(
                          onTap: () => u.up((x) => x.copyWith(
                              struggleApps:
                                  allOn ? <String>[] : List<String>.of(kApps))),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 16),
                            decoration: BoxDecoration(
                                color: T.card,
                                borderRadius: BorderRadius.circular(16),
                                border:
                                    Border.all(color: allOn ? T.gold : T.line)),
                            child: Row(children: [
                              const SageMark(size: 22),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: Text('Monitor all apps',
                                      style: ts(15.5, w: FontWeight.w700))),
                              _Pill(on: allOn, onText: 'On', offText: 'Off'),
                            ]),
                          ),
                        ),
                        for (var i = 0; i < kApps.length; i++)
                          Tap(
                            pressedOpacity: 1,
                            onTap: () => toggle(kApps[i]),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              decoration: BoxDecoration(
                                  border: Border(
                                      bottom: BorderSide(
                                          color: i == kApps.length - 1
                                              ? Colors.transparent
                                              : T.line))),
                              child: Row(children: [
                                Expanded(
                                    child: Text(kApps[i], style: ts(15.5))),
                                _Pill(
                                    on: list.contains(kApps[i]),
                                    onText: 'Watching',
                                    offText: 'Off')
                              ]),
                            ),
                          ),
                      ]),
                ),
              ]);
        }),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.on, required this.onText, required this.offText});
  final bool on;
  final String onText, offText;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
            color: on ? T.gold : Colors.transparent,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: on ? T.gold : T.line, width: 1.5)),
        child: Text(on ? onText : offText,
            style: ts(12.5, w: FontWeight.w700, c: on ? kInk : T.sub)),
      );
}
