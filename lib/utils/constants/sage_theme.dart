import 'package:flutter/material.dart';

/// The four SAGE themes. Values are identical to the React Native THEMES object.
@immutable
class SageColors {
  const SageColors({
    required this.key,
    required this.label,
    required this.bg,
    required this.bg2,
    required this.card,
    required this.line,
    required this.text,
    required this.sub,
    required this.gold,
    required this.goldSoft,
    required this.good,
    required this.bad,
    required this.dark,
    this.lively = false,
  });

  final String key, label;
  final Color bg, bg2, card, line, text, sub, gold, goldSoft, good, bad;
  final bool dark, lively;

  static const SageColors sage = SageColors(
    key: 'sage',
    label: 'Sage',
    dark: true,
    bg: Color(0xFF1E201B),
    bg2: Color(0xFF171814),
    card: Color(0xFF26281F),
    line: Color(0xFF34372B),
    text: Color(0xFFF5F2EA),
    sub: Color(0xFFA29E90),
    gold: Color(0xFFC7A24E),
    goldSoft: Color(0xFFE0C079),
    good: Color(0xFF8FB27A),
    bad: Color(0xFFCE8159),
  );
  static const SageColors cream = SageColors(
    key: 'cream',
    label: 'Cream',
    dark: false,
    bg: Color(0xFFF5F2EA),
    bg2: Color(0xFFECE7D9),
    card: Color(0xFFFFFFFF),
    line: Color(0xFFE3DDCC),
    text: Color(0xFF1E201B),
    sub: Color(0xFF847E6E),
    gold: Color(0xFFA9812E),
    goldSoft: Color(0xFFC7A24E),
    good: Color(0xFF5E8A4E),
    bad: Color(0xFFB4623C),
  );
  static const SageColors night = SageColors(
    key: 'night',
    label: 'Midnight',
    dark: true,
    bg: Color(0xFF111210),
    bg2: Color(0xFF0B0C0A),
    card: Color(0xFF191A15),
    line: Color(0xFF282A21),
    text: Color(0xFFF5F2EA),
    sub: Color(0xFF989488),
    gold: Color(0xFFC7A24E),
    goldSoft: Color(0xFFE0C079),
    good: Color(0xFF8FB27A),
    bad: Color(0xFFCE8159),
  );
  static const SageColors life = SageColors(
    key: 'life',
    label: 'Life',
    dark: true,
    lively: true,
    bg: Color(0xFF12211A),
    bg2: Color(0xFF0C1712),
    card: Color(0xFF193025),
    line: Color(0xFF2A4534),
    text: Color(0xFFF0F7F1),
    sub: Color(0xFF93B6A1),
    gold: Color(0xFFF5B53C),
    goldSoft: Color(0xFFFFD277),
    good: Color(0xFF3FD98A),
    bad: Color(0xFFFF6F61),
  );

  static const Map<String, SageColors> all = {
    'sage': sage,
    'cream': cream,
    'night': night,
    'life': life
  };

  /// Active theme (mirrors the global `T` in the React Native app).
  static SageColors current = sage;
}

/// Short accessor, same name as in the original code.
SageColors get T => SageColors.current;

const Color kOver = Color(0xFFF0503C); // "over the limit" red
const Color kInk = Color(0xFF1E201B); // dark text used on gold surfaces
const Color kCream = Color(0xFFF5F2EA);
