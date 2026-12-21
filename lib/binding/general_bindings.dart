import 'package:get/get.dart';
import 'package:sage/core/native/native_contract.dart';
import 'package:sage/core/native/screentime_channel.dart';
import 'package:sage/core/network/api_client.dart';
import 'package:sage/data/repositories/app_labels_repository.dart';
import 'package:sage/data/repositories/auth_repository.dart';
import 'package:sage/data/repositories/native_screentime_repository.dart';
import 'package:sage/data/repositories/onboarding_repository.dart';
import 'package:sage/data/repositories/profile_repository.dart';
import 'package:sage/data/repositories/sage_repository.dart';
import 'package:sage/data/repositories/usage_repository.dart';
import 'package:sage/features/apps/app_selection_controller.dart';
import 'package:sage/features/authentication/controller/auth_controller.dart';
import 'package:sage/features/main/controller/dashboard_controller.dart';
import 'package:sage/features/main/controller/main_controller.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/features/onboarding/controller/onboarding_controller.dart';

class GeneralBindings extends Bindings {
  @override
  void dependencies() {
    final api = Get.put<ApiClient>(ApiClient(), permanent: true);
    Get.put<AuthRepository>(SupabaseAuthRepository(api), permanent: true);
    Get.put<ProfileRepository>(SupabaseProfileRepository(api), permanent: true);
    Get.put<AppLabelsRepository>(SupabaseAppLabelsRepository(api),
        permanent: true);
    Get.put<SageRepository>(SupabaseSageRepository(api), permanent: true);
    // TODO(native): replace FakeUsageRepository with the native usage-report implementation.
    Get.put<UsageRepository>(FakeUsageRepository(), permanent: true);
    // Native Screen Time layer: real only when kNativeEnabled && iOS, otherwise the fake
    // (Windows, Android, web, tests).
    Get.put<ScreenTimeRepository>(
      nativeActive
          ? NativeScreenTimeRepository(ScreenTimeChannel())
          : FakeScreenTimeRepository(),
      permanent: true,
    );
    Get.put<OnboardingRepository>(
        OnboardingRepositoryImpl(Get.find<ScreenTimeRepository>()),
        permanent: true);
    Get.put<UserController>(UserController(), permanent: true);
    // The apps Sage counts: status checks, reminders, server sync, sign-out clearing.
    Get.put<AppSelectionController>(AppSelectionController(), permanent: true);
    Get.put<MainController>(MainController(), permanent: true);
    Get.put<DashboardController>(DashboardController(), permanent: true);
    Get.put<AuthController>(AuthController(), permanent: true);
    Get.lazyPut<OnboardingController>(() => OnboardingController(),
        fenix: true);
  }
}
