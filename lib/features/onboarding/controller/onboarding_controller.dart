import 'package:flutter/material.dart' show EdgeInsets;
import 'package:get/get.dart';
import 'package:sage/data/repositories/onboarding_repository.dart';
import 'package:sage/features/main/controller/main_controller.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';

enum ObStep {
  welcome,
  name,
  age,
  hours,
  reveal,
  limit,
  permission,
  apps,
  connect,
  guide
}

class OnboardingController extends GetxController {
  final OnboardingRepository _repo = Get.find<OnboardingRepository>();
  final UserController _user = Get.find<UserController>();

  final step = ObStep.welcome.obs;
  final saving = false.obs;

  void next() {
    final i = step.value.index;
    if (i < ObStep.values.length - 1) step.value = ObStep.values[i + 1];
  }

  void back() {
    final i = step.value.index;
    if (i > 0) step.value = ObStep.values[i - 1];
  }

  Future<bool> requestTrackingAccess() => _repo.requestTrackingAuthorization();

  Future<bool> pairPuck() => _repo.pairPuck();

  /// Saves the answers to the account, then opens the app. If saving fails the user stays here,
  /// so onboarding can never be lost and shown again.
  Future<void> finish() async {
    if (saving.value) return;
    saving.value = true;
    final ok = await _user.completeOnboardingRemote();
    saving.value = false;
    if (!ok) {
      Get.snackbar(
        "Couldn't save your setup",
        'Check your connection and tap Enter SAGE again.',
        snackPosition: SnackPosition.BOTTOM,
        margin: const EdgeInsets.all(16),
        backgroundColor: T.card,
        colorText: T.text,
      );
      return;
    }
    Get.find<MainController>().celebrate.value = (
      title: "You're in!",
      sub: 'Your climb begins today — day one of the rest of your life.'
    );
    Get.offAllNamed(Routes.main);
  }
}
