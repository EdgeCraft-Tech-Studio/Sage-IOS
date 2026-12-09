import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:get/get.dart';
import 'package:sage/common/widgets/sage_painters.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/features/authentication/controller/auth_controller.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';

/// The "S" zooms out (spring), holds, fades away, then routes. Loading runs in parallel
/// with the animation and can never block it: every step is guarded and time-limited.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _op = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 620));
  late final AnimationController _spring =
      AnimationController.unbounded(vsync: this);
  late final AnimationController _out = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 460), value: 1);
  late final Animation<double> _opC =
      CurvedAnimation(parent: _op, curve: Curves.easeInOut);
  late final Animation<double> _outC =
      CurvedAnimation(parent: _out, curve: Curves.easeInOut);

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _safe(Future<void> f) async {
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _run() async {
    final user = Get.find<UserController>();
    final auth = Get.find<AuthController>();
    final boot =
        Future.wait<void>([_safe(user.hydrate()), _safe(auth.restore())]);

    const desc = SpringDescription(mass: 1, stiffness: 237, damping: 22);
    await Future.wait<void>(
        [_op.forward(), _spring.animateWith(SpringSimulation(desc, 0, 1, 0))]);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    await _out.reverse();
    // The saved-session check has its own 8 second limit, so this cannot hang.
    await boot;
    if (!mounted) return;
    if (!auth.hasSession) {
      Get.offAllNamed(Routes.login);
    } else {
      Get.offAllNamed(user.onboarded.value ? Routes.main : Routes.onboarding);
    }
    // Now that the router is ready, open any email link that launched the app.
    WidgetsBinding.instance.addPostFrameCallback((_) => auth.markReady());
  }

  @override
  void dispose() {
    _op.dispose();
    _spring.dispose();
    _out.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: T.bg,
        body: FadeTransition(
          opacity: _outC,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: Listenable.merge([_opC, _spring]),
                  builder: (_, child) => Opacity(
                    opacity: _opC.value,
                    child: Transform.scale(
                        scale: 1.7 - 0.7 * _spring.value, child: child),
                  ),
                  child: const Wordmark(size: 72),
                ),
                const SizedBox(height: 18),
                FadeTransition(
                  opacity: _opC,
                  child: Text('A MENTOR ON YOUR PHONE',
                      style: ts(11, c: T.sub, ls: 4)),
                ),
              ],
            ),
          ),
        ),
      );
}
