import 'dart:async';
import 'package:get/get.dart';

enum MainTab { today, trends, sageage, circle, settings }

enum OverlayKind { limit, report, achieve, apps, mentor, pillar, share }

/// Navigation + limit-ritual state (the React `tab`, `overlay`, `hits`, `extendLeft`, `locked`, `celebrate`).
class MainController extends GetxController {
  final tab = MainTab.today.obs;
  final overlay = Rxn<OverlayKind>();
  final pillarId = 'focus'.obs;
  final celebrate = Rxn<({String title, String sub})>();

  /// Limit hits today. Grace shrinks each time: 5 min, then 2, then lock.
  final hits = 0.obs;
  final extendLeft =
      RxnInt(); // display seconds; the demo runs ~1s per shown minute
  final locked = false.obs;
  Timer? _timer;

  void open(OverlayKind k) => overlay.value = k;

  void openPillar(String id) {
    pillarId.value = id;
    overlay.value = OverlayKind.pillar;
  }

  void close() => overlay.value = null;

  void triggerLimit() {
    if (hits.value >= 2) {
      locked.value = true;
    } else {
      overlay.value = OverlayKind.limit;
    }
  }

  void onExtend() {
    overlay.value = null;
    extendLeft.value = hits.value == 0 ? 300 : 120;
    hits.value++;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), _tick);
  }

  void _tick(Timer t) {
    final s = extendLeft.value;
    if (s == null) {
      t.cancel();
      return;
    }
    if (s <= 60) {
      // grace just ran out: breathe again, or lock after the 2nd grace
      extendLeft.value = null;
      t.cancel();
      triggerLimit();
    } else {
      extendLeft.value = s - 60;
    }
  }

  void unlock() {
    locked.value = false;
    hits.value = 0;
  }

  void reset() {
    _timer?.cancel();
    tab.value = MainTab.today;
    overlay.value = null;
    celebrate.value = null;
    extendLeft.value = null;
    hits.value = 0;
    locked.value = false;
  }

  @override
  void onClose() {
    _timer?.cancel();
    super.onClose();
  }
}
