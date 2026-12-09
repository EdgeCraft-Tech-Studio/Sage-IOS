import 'dart:math' as math;
import 'dart:ui' show Color;

class AppUsage {
  const AppUsage(this.name, this.cat, this.d, this.w, this.m, this.memo,
      {this.necessity = false});
  final String name, cat, memo;
  final double d, w, m; // hours: today, week, month
  final bool necessity;

  /// Per-app daily cap (minutes) derived from the overall daily limit. Null = never capped.
  int? dailyCapMin(double dailyLimitH, List<String> struggleApps) {
    if (necessity) return null;
    final l = (dailyLimitH == 0 ? 2.0 : dailyLimitH) * 60;
    final frac = cat == 'Social'
        ? 0.12
        : cat == 'Entertainment'
            ? 0.18
            : cat == 'Productivity'
                ? 0.5
                : 0.25;
    var cap = l * frac;
    if (cat == 'Social') cap = math.min(cap, 40.0);
    if (cat == 'Entertainment') cap = math.min(cap, 60.0);
    if (struggleApps.contains(name)) cap *= 0.75;
    return math.max(15, cap.round());
  }
}

class UsageCat {
  const UsageCat(this.key, this.label, this.color);
  final String key, label;
  final Color color;
}

class CircleMember {
  const CircleMember(this.name, this.streak, this.under, this.hrs, this.limit,
      this.week, this.focus, this.pickups, this.apps);
  final String name, focus;
  final int streak, pickups;
  final bool under;
  final double hrs, limit;
  final List<double> week;
  final List<(String, double)> apps;
}

class BadgeItem {
  const BadgeItem(this.name, this.how, this.now, this.goal);
  final String name, how;
  final int now, goal;
  bool get done => now >= goal;
}

class ChatMsg {
  const ChatMsg(this.fromUser, this.text);
  final bool fromUser;
  final String text;
}

class SageAgeResult {
  const SageAgeResult(
      {this.yearsSaved,
      this.daysTracked = 0,
      this.ready = false,
      this.headline});
  final double? yearsSaved;
  final int daysTracked;
  final bool ready;
  final String? headline;

  factory SageAgeResult.fromJson(Map<String, dynamic> j) => SageAgeResult(
        yearsSaved: (j['years_saved'] as num?)?.toDouble(),
        daysTracked: (j['days_tracked'] as num?)?.toInt() ?? 0,
        ready: j['ready'] == true,
        headline: j['headline'] as String?,
      );
}

/// Raw metrics behind the three pillar scores.
class PillarRaw {
  const PillarRaw({
    required this.longestFocusMin,
    required this.sessions,
    required this.brokenBy,
    required this.bestWindow,
    required this.phoneDown,
    required this.lastScroll,
    required this.inBedMin,
    required this.firstPickup,
    required this.lastScrollLate,
    required this.pickups,
    required this.longestFreeMin,
    required this.screenFreeEves,
    required this.phoneFreeMeals,
  });
  final int longestFocusMin,
      sessions,
      inBedMin,
      pickups,
      longestFreeMin,
      screenFreeEves,
      phoneFreeMeals;
  final String brokenBy, bestWindow, phoneDown, lastScroll, firstPickup;
  final bool lastScrollLate;
}

class Pillar {
  const Pillar(this.label, this.score, this.accent, this.line, this.rows);
  final String label, line;
  final int score;
  final Color accent;
  final List<(String, String)> rows;
}

String _minToH(int m) {
  final h = m ~/ 60, mm = m % 60;
  return mm != 0 ? '${h}h ${mm}m' : '${h}h';
}

double _c01(double x) => x.clamp(0.0, 1.0).toDouble();

/// Scores are computed from the raw metrics so each score always matches its own breakdown.
Map<String, Pillar> buildPillars(PillarRaw r) {
  final focus =
      (60 * _c01(r.longestFocusMin / 180) + 40 * _c01(r.sessions / 6)).round();
  final sleep =
      math.max(0, 100 - r.inBedMin * 1.2 - (r.lastScrollLate ? 10 : 0)).round();
  final balance = (50 * _c01(1 - math.max(0, r.pickups - 20) / 40) +
          30 * _c01(r.screenFreeEves / 7) +
          20 * _c01(r.longestFreeMin / 180))
      .round();
  return {
    'focus': Pillar('Focus', focus, const Color(0xFFC7A24E),
        'Your deepest work windows today.', [
      ('Longest focus', _minToH(r.longestFocusMin)),
      ('Focus sessions', '${r.sessions}'),
      ('Most broken by', r.brokenBy),
      ('Best window', r.bestWindow),
    ]),
    'sleep': Pillar('Sleep', sleep, const Color(0xFF6FA8D6),
        'How the phone treated your night.', [
      ('Phone down', r.phoneDown),
      ('Last scroll', r.lastScroll),
      ('On phone in bed', '${r.inBedMin} min'),
      ('First pickup', r.firstPickup),
    ]),
    'balance': Pillar('Balance', balance, const Color(0xFF5FBF8A),
        'Life you lived off the screen.', [
      ('Pickups', '${r.pickups}'),
      ('Longest phone-free', _minToH(r.longestFreeMin)),
      ('Screen-free evenings', '${r.screenFreeEves} / 7'),
      ('Phone-free meals', '${r.phoneFreeMeals}'),
    ]),
  };
}

/// Everything the dashboard needs, delivered by the usage repository in one call.
class UsageSnapshot {
  const UsageSnapshot({
    required this.usedToday,
    required this.apps,
    required this.weeks,
    required this.weekHours,
    required this.circle,
    required this.badges,
    required this.pillars,
    required this.distracting,
    required this.puckBattery,
  });
  final double usedToday;
  final List<AppUsage> apps;
  final Map<int, List<Map<String, int>>>
      weeks; // 0 = this week, -1 = last week ...
  final List<double> weekHours;
  final List<CircleMember> circle;
  final List<BadgeItem> badges;
  final PillarRaw pillars;
  final List<(String, double)> distracting;
  final int puckBattery;
}
