import 'package:sage/core/native/native_contract.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:sage/binding/general_bindings.dart';
import 'package:sage/features/authentication/forget/forgot_password_screen.dart';
import 'package:sage/features/authentication/login/login_screen.dart';
import 'package:sage/features/authentication/signup/signup_screen.dart';
import 'package:sage/features/authentication/verify/verify_code_screen.dart';
import 'package:sage/features/debug/native_debug_screen.dart';
import 'package:sage/features/onboarding/screens/onboarding_screen.dart';
import 'package:sage/features/onboarding/screens/splash_screen.dart';
import 'package:sage/navigation_menus.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';

class SageApp extends StatelessWidget {
  const SageApp({super.key});

  @override
  Widget build(BuildContext context) {
    GetPage<dynamic> page(String name, Widget Function() w) => GetPage(
          name: name,
          page: w,
          transition: Transition.fadeIn,
          transitionDuration: const Duration(milliseconds: 300),
        );

    return GetMaterialApp(
      title: 'SAGE',
      debugShowCheckedModeBanner: false,
      initialBinding: GeneralBindings(),
      initialRoute: Routes.splash,
      theme: ThemeData(
        useMaterial3: true,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        textSelectionTheme:
            const TextSelectionThemeData(cursorColor: Color(0xFF007AFF)),
      ),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final Widget app = child ?? const SizedBox.shrink();
        return MediaQuery(
          // Keeps layouts from breaking when a user sets a huge system text size.
          data: mq.copyWith(
              textScaler: mq.textScaler
                  .clamp(minScaleFactor: 0.9, maxScaleFactor: 1.3)),
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarBrightness: T.dark ? Brightness.dark : Brightness.light,
              statusBarIconBrightness:
                  T.dark ? Brightness.light : Brightness.dark,
            ),
            child: showNativeDebug ? _DebugHandleOverlay(child: app) : app,
          ),
        );
      },
      getPages: [
        page(Routes.splash, () => const SplashScreen()),
        page(Routes.login, () => const LoginScreen()),
        page(Routes.signup, () => const SignupScreen()),
        page(Routes.forgot, () => const ForgotPasswordScreen()),
        page(Routes.verify, () => const VerifyCodeScreen()),
        page(Routes.onboarding, () => const OnboardingScreen()),
        page(Routes.main, () => const NavigationMenu()),
        if (showNativeDebug)
          page(Routes.nativeDebug, () => const NativeDebugScreen()),
      ],
    );
  }
}

/// DEBUG BUILDS ONLY: a tiny translucent handle on the left screen edge that opens the native
/// bridge debug screen. It is never built in profile or release builds.
class _DebugHandleOverlay extends StatelessWidget {
  const _DebugHandleOverlay({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.sizeOf(context).height * 0.45;
    return Stack(
      textDirection: TextDirection.ltr,
      fit: StackFit.expand,
      children: [
        child,
        Positioned(
          left: 0,
          top: top,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (Get.currentRoute != Routes.nativeDebug) {
                Get.toNamed(Routes.nativeDebug);
              }
            },
            child: Container(
              width: 16,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.black.withAlpha(90),
                borderRadius:
                    const BorderRadius.horizontal(right: Radius.circular(8)),
              ),
              child: const Icon(Icons.bug_report_outlined,
                  size: 12, color: Colors.white70),
            ),
          ),
        ),
      ],
    );
  }
}
