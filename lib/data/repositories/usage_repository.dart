import 'dart:math' as math;
import 'package:sage/data/mock/mock_data.dart';
import 'package:sage/data/models/sage_models.dart';

abstract class UsageRepository {
  Future<UsageSnapshot> loadSnapshot();
}

/// Fake usage data. The native implementation replaces this later.
class FakeUsageRepository implements UsageRepository {
  @override
  Future<UsageSnapshot> loadSnapshot() async {
    // TODO(native): per-app screen time totals (today / week / month) from the native usage report.
    // TODO(native): hourly breakdown, pickups, focus sessions and sleep metrics for the pillar scores.
    // TODO(native): puck battery level over the puck channel.
    // TODO(backend): circle members and badges come from Supabase tables.
    return UsageSnapshot(
      usedToday: 1.6,
      apps: kAppUsage,
      weeks: {for (var o = 0; o >= -13; o--) o: _week(o)},
      weekHours: kWeekHours,
      circle: kCircle,
      badges: kBadges,
      pillars: kPillarRaw,
      distracting: kDistracting,
      puckBattery: 84,
    );
  }

  /// Deterministic variation so swiping back through weeks shows plausible history.
  List<Map<String, int>> _week(int offset) {
    if (offset == 0) return kBaseWeek;
    return [
      for (var i = 0; i < 7; i++)
        {
          for (var ci = 0; ci < kCats.length; ci++)
            kCats[ci].key: () {
              final s = math.sin(offset * 12.9898 + i * 78.233 + ci * 37.719) *
                  43758.5453;
              final frac = s - s.floorToDouble();
              return math.max(
                  0,
                  ((kBaseWeek[i][kCats[ci].key] ?? 0) * (0.6 + frac * 0.7))
                      .round());
            }(),
        },
    ];
  }
}
