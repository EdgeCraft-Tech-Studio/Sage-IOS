import 'package:flutter/foundation.dart';
import 'package:sage/core/native/native_models.dart' show nativeStringMap;
import 'package:sage/utils/constants/sage_theme.dart';

/// Limits shared with Swift (ios/Runner/Shared/AppLabels.swift) and the server
/// (supabase/step3_app_labels.sql). Keep all three equal.
class AppSelectionLimits {
  AppSelectionLimits._();

  /// Apple's App Store name rule: 2 to 30 characters. Counted in code points (`runes`),
  /// exactly like Swift (`unicodeScalars.count`) and Postgres (`char_length`).
  static const int minLabelLength = 2;
  static const int maxLabelLength = 30;
  static const int maxStarred = 3;

  /// Apple's shield accepts at most 50 apps.
  static const int maxApps = 50;
  static const int maxItems = 80;

  /// At most this many "names used before" are sent to the naming screen and stored on the server.
  static const int maxKnownNames = 80;
}

/// The name rules, the same as Swift's AppLabelRules: letters of any language, digits, spaces and
/// . + & ' - ! ; starts with a letter or digit; no double spaces or spaces at the ends; 2-30 characters.
class AppLabelRules {
  AppLabelRules._();

  static final RegExp _allowed =
      RegExp(r"^[\p{L}\p{Mn}\p{Mc}\p{Nd} .+&'!\-]+$", unicode: true);
  static final RegExp _startsWithLetterOrDigit =
      RegExp(r'^[\p{L}\p{Nd}]', unicode: true);
  static final RegExp _variationSelectors = RegExp('[\uFE00-\uFE0F]');

  /// True when [label] is a complete, storable name.
  static bool isValid(String label) {
    final n = label.runes.length;
    return n >= AppSelectionLimits.minLabelLength &&
        n <= AppSelectionLimits.maxLabelLength &&
        label == label.trim() &&
        !label.contains('  ') &&
        _allowed.hasMatch(label) &&
        !_variationSelectors.hasMatch(label) &&
        _startsWithLetterOrDigit.hasMatch(label);
  }

  /// Valid names only, duplicates (ignoring capitals) removed, order kept, at most [max].
  static List<String> cleanList(Iterable<Object?> raw,
      {int max = AppSelectionLimits.maxKnownNames}) {
    final seen = <String>{};
    final out = <String>[];
    for (final v in raw) {
      if (v is! String) continue;
      final label = v.trim();
      if (!isValid(label) || !seen.add(label.toLowerCase())) continue;
      out.add(label);
      if (out.length == max) break;
    }
    return out;
  }
}

/// What a picked row is. Mirrors Swift SageSelection.Kind.
enum PickedKind {
  app('app'),
  category('category'),
  site('site');

  const PickedKind(this.wire);
  final String wire;

  static PickedKind? parse(Object? raw) {
    for (final value in PickedKind.values) {
      if (value.wire == raw) return value;
    }
    return null;
  }
}

/// One app, category or website the user picked, with the name they gave it.
/// There is no token here: Apple's identifiers never leave Swift.
@immutable
class PickedItem {
  const PickedItem(
      {required this.kind, required this.label, required this.starred});

  final PickedKind kind;

  /// The user's name for it. Empty when it has no (valid) name yet.
  final String label;
  final bool starred;

  bool get isNamed => label.isNotEmpty;

  /// The text to show: the label, or a neutral word when it still needs a name.
  String get displayLabel {
    if (isNamed) return label;
    switch (kind) {
      case PickedKind.app:
        return 'App needs a name';
      case PickedKind.category:
        return 'Category needs a name';
      case PickedKind.site:
        return 'Website needs a name';
    }
  }

  static PickedItem? tryParse(Object? raw) {
    final m = nativeStringMap(raw);
    if (m == null) return null;
    final kind = PickedKind.parse(m['kind']);
    final label = m['label'];
    final starred = m['starred'];
    if (kind == null || label is! String || starred is! bool) return null;
    if (label.length > 400)
      return null; // far beyond any real name: damaged data
    // A name that breaks the rules is shown as "needs a name" instead of failing the whole list.
    final clean = label.trim();
    return PickedItem(
        kind: kind,
        label: AppLabelRules.isValid(clean) ? clean : '',
        starred: starred);
  }

  @override
  bool operator ==(Object other) =>
      other is PickedItem &&
      other.kind == kind &&
      other.label == label &&
      other.starred == starred;

  @override
  int get hashCode => Object.hash(kind, label, starred);
}

/// The answer of presentActivityPicker / getSelectionSummary: counts and named rows, never tokens.
@immutable
class AppSelectionSummary {
  const AppSelectionSummary({
    required this.apps,
    required this.categories,
    required this.sites,
    required this.items,
  });

  static const int schema = 1;

  final int apps;
  final int categories;
  final int sites;

  /// In the order the user saw them.
  final List<PickedItem> items;

  int get total => apps + categories + sites;
  bool get isEmpty => total == 0;

  /// Rows that still need a name (empty, or the same name as an earlier row).
  int get unnamedCount => total - namedLabels.length;

  /// Every row has its own valid name.
  bool get isComplete => !isEmpty && unnamedCount == 0;

  /// Valid names, in order, without duplicates. These are the only names that may ever leave the phone.
  List<String> get namedLabels =>
      AppLabelRules.cleanList([for (final i in items) i.label]);

  /// Starred names (valid, no duplicates), in order.
  List<String> get starredLabels => AppLabelRules.cleanList([
        for (final i in items)
          if (i.starred) i.label
      ], max: AppSelectionLimits.maxStarred);

  /// Strict: anything inconsistent is rejected (null), never guessed.
  static AppSelectionSummary? tryParse(Object? raw) {
    try {
      final m = nativeStringMap(raw);
      if (m == null || m['schema'] != schema) return null;
      final apps = m['apps'];
      final categories = m['categories'];
      final sites = m['sites'];
      final rawItems = m['items'];
      if (apps is! int || categories is! int || sites is! int) return null;
      if (apps < 0 || categories < 0 || sites < 0) return null;
      if (apps > AppSelectionLimits.maxApps) return null;
      if (rawItems is! List ||
          rawItems.length > AppSelectionLimits.maxItems ||
          rawItems.length != apps + categories + sites ||
          rawItems.isEmpty) {
        return null;
      }
      final items = <PickedItem>[];
      var stars = 0;
      var appRows = 0, categoryRows = 0, siteRows = 0;
      for (final r in rawItems) {
        final item = PickedItem.tryParse(r);
        if (item == null) return null;
        if (item.starred) stars++;
        switch (item.kind) {
          case PickedKind.app:
            appRows++;
          case PickedKind.category:
            categoryRows++;
          case PickedKind.site:
            siteRows++;
        }
        items.add(item);
      }
      if (stars > AppSelectionLimits.maxStarred) return null;
      if (appRows != apps || categoryRows != categories || siteRows != sites) {
        return null;
      }
      return AppSelectionSummary(
        apps: apps,
        categories: categories,
        sites: sites,
        items: List<PickedItem>.unmodifiable(items),
      );
    } catch (_) {
      return null;
    }
  }

  /// "3 apps · 1 category"
  String get countText {
    final parts = <String>[
      if (apps > 0) apps == 1 ? '1 app' : '$apps apps',
      if (categories > 0)
        categories == 1 ? '1 category' : '$categories categories',
      if (sites > 0) sites == 1 ? '1 website' : '$sites websites',
    ];
    return parts.isEmpty ? 'Nothing picked' : parts.join(' · ');
  }
}

/// Where the native app-setup sheet is opened from (only the wording changes).
/// [repick]: Screen Time access was off, so Apple voided the saved apps; the user picks them again.
enum AppSetupMode {
  onboarding('onboarding'),
  settings('settings'),
  repick('repick');

  const AppSetupMode(this.wire);
  final String wire;
}

/// The theme colors for the native sheet, so it looks like the rest of SAGE.
Map<String, Object> nativeThemeArgs(SageColors c) => <String, Object>{
      'bg': c.bg.toARGB32(),
      'card': c.card.toARGB32(),
      'line': c.line.toARGB32(),
      'text': c.text.toARGB32(),
      'sub': c.sub.toARGB32(),
      'gold': c.gold.toARGB32(),
      'ink': kInk.toARGB32(),
      'dark': c.dark,
    };
