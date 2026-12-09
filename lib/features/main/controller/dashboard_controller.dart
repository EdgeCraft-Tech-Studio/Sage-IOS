import 'package:get/get.dart';
import 'package:sage/data/mock/mock_data.dart';
import 'package:sage/data/models/sage_models.dart';
import 'package:sage/data/repositories/sage_repository.dart';
import 'package:sage/data/repositories/usage_repository.dart';

/// Loads usage data from the repositories and exposes it to the tabs.
class DashboardController extends GetxController {
  final UsageRepository _usage = Get.find<UsageRepository>();
  final SageRepository _sage = Get.find<SageRepository>();

  final ready = false.obs;
  final sageAge = Rxn<SageAgeResult>();
  late UsageSnapshot s;
  late Map<String, Pillar> pillars;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    s = await _usage.loadSnapshot();
    pillars = buildPillars(s.pillars);
    ready.value = true;
  }

  Future<void> refreshSageAge() async {
    final r = await _sage.sageAge();
    if (r != null) sageAge.value = r;
  }

  List<Map<String, int>> weekData(int offset) => s.weeks[offset] ?? s.weeks[0]!;

  int get points => 12 * 10 + s.badges.where((b) => b.done).length * 25;
  (String, int) get rankNow => kRanks.lastWhere((r) => points >= r.$2);
  (String, int)? get rankNext => kRanks.where((r) => points < r.$2).firstOrNull;
  int get rankIndex => kRanks.indexWhere((r) => r.$1 == rankNow.$1);
}
