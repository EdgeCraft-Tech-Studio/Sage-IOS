import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

enum Haptic { light, select, success }

/// Subtle Apple-style taps (never throws).
void hap(Haptic type) {
  try {
    switch (type) {
      case Haptic.select:
        HapticFeedback.selectionClick();
      case Haptic.success:
        HapticFeedback.mediumImpact();
      case Haptic.light:
        HapticFeedback.lightImpact();
    }
  } catch (_) {}
}

/// 1.5 -> "1h 30m", 2 -> "2h"
String fmtH(num hours) {
  final h = hours.toDouble();
  final m = ((h % 1) * 60).round();
  return m == 0 ? '${h.floor()}h' : '${h.floor()}h ${m}m';
}

/// 95 -> "1h 35m", 45 -> "45m"
String fmtMin(num mins) {
  final m = mins.round();
  if (m < 60) return '${m}m';
  final h = m ~/ 60, mm = m % 60;
  return mm != 0 ? '${h}h ${mm}m' : '${h}h';
}

/// 12345 -> "12,345"
String groupDigits(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

/// 3.0 -> "3", 3.4 -> "3.4"
String fmtNum(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

int get dayIndex => DateTime.now().millisecondsSinceEpoch ~/ 86400000;
E pickDaily<E>(List<E> list, [int salt = 0]) =>
    list[(dayIndex + salt) % list.length];

String greet() {
  final h = DateTime.now().hour;
  return h < 12
      ? 'Good morning'
      : h < 18
          ? 'Good afternoon'
          : 'Good evening';
}

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday'
];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec'
];

/// "Wednesday, Nov 25" (long) or "Wed, Nov 25"
String fmtDay(DateTime d, {bool long = true}) {
  final w = _weekdays[d.weekday - 1];
  return '${long ? w : w.substring(0, 3)}, ${_months[d.month - 1]} ${d.day}';
}

Future<void> openSageSite() async {
  try {
    await launchUrl(Uri.parse('https://sageband.co'),
        mode: LaunchMode.externalApplication);
  } catch (_) {}
}
