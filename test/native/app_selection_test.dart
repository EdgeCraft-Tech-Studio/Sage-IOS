import 'package:flutter_test/flutter_test.dart';
import 'package:sage/core/native/models/app_selection.dart';
import 'package:sage/data/models/user_profile.dart';
import 'package:sage/utils/constants/sage_theme.dart';

Map<String, Object?> _item(String kind, String label, {bool starred = false}) =>
    <String, Object?>{'kind': kind, 'label': label, 'starred': starred};

Map<String, Object?> _summary({
  int apps = 1,
  int categories = 0,
  int sites = 0,
  List<Object?>? items,
  Object? schema = 1,
}) =>
    <String, Object?>{
      'schema': schema,
      'apps': apps,
      'categories': categories,
      'sites': sites,
      'items': items ?? <Object?>[_item('app', 'TikTok', starred: true)],
    };

void main() {
  group('AppSelectionSummary.tryParse', () {
    test('parses a valid summary and keeps the order', () {
      final s = AppSelectionSummary.tryParse(_summary(
        apps: 2,
        sites: 1,
        items: <Object?>[
          _item('app', 'Instagram'),
          _item('site', 'reddit', starred: true),
          _item('app', 'TikTok', starred: true),
        ],
      ))!;
      expect(s.total, 3);
      expect(s.items.map((i) => i.label),
          <String>['Instagram', 'reddit', 'TikTok']);
      expect(s.starredLabels, <String>['reddit', 'TikTok']);
      expect(s.countText, '2 apps · 1 website');
    });

    test('an unnamed row is allowed and gets a neutral display name', () {
      final s = AppSelectionSummary.tryParse(_summary(
        apps: 1,
        categories: 1,
        items: <Object?>[_item('app', ''), _item('category', '  ')],
      ))!;
      expect(s.items[0].displayLabel, 'App needs a name');
      expect(s.items[1].displayLabel, 'Category needs a name');
      expect(s.namedLabels, isEmpty);
      expect(s.unnamedCount, 2);
      expect(s.isComplete, isFalse);
    });

    test('a starred row without a name is not a starred label', () {
      final s = AppSelectionSummary.tryParse(
          _summary(items: <Object?>[_item('app', '', starred: true)]))!;
      expect(s.starredLabels, isEmpty);
    });

    test('rejects anything inconsistent instead of guessing', () {
      final bad = <Object?>[
        null,
        'text',
        <String, Object?>{},
        _summary(schema: 2),
        _summary(schema: '1'),
        _summary(apps: 2), // count does not match the rows
        _summary(apps: 0, categories: 1), // kind does not match the counts
        _summary(apps: -1, items: <Object?>[]),
        _summary(apps: 0, items: <Object?>[]), // empty is never sent
        _summary(items: <Object?>[
          _item('app', 'X', starred: true)..['starred'] = 'yes'
        ]),
        _summary(items: <Object?>[_item('folder', 'X')]),
        _summary(items: <Object?>[
          <String, Object?>{'kind': 'app', 'label': 3, 'starred': false}
        ]),
        _summary(items: <Object?>[_item('app', 'x' * 500)]),
        _summary(
            apps: 51,
            items: List<Object?>.generate(51, (_) => _item('app', 'A'))),
        _summary(
            apps: 4,
            items: List<Object?>.generate(
                4, (i) => _item('app', 'A$i', starred: true))), // 4 stars
        <String, Object?>{..._summary(), 'apps': 1.0},
      ];
      for (final raw in bad) {
        expect(AppSelectionSummary.tryParse(raw), isNull, reason: '$raw');
      }
    });

    test('extra unknown fields are ignored', () {
      final raw = <String, Object?>{..._summary(), 'future': true};
      expect(AppSelectionSummary.tryParse(raw), isNotNull);
    });

    test('a summary never contains anything but kind, label and starred', () {
      final s = AppSelectionSummary.tryParse(_summary(items: <Object?>[
        <String, Object?>{
          'kind': 'app',
          'label': 'TikTok',
          'starred': false,
          'token': 'SECRET'
        },
      ]))!;
      expect(
          s.items.single,
          const PickedItem(
              kind: PickedKind.app, label: 'TikTok', starred: false));
    });
  });

  group('AppLabelRules (same cases as Swift AppLabelsTests)', () {
    test('real app names are valid', () {
      for (final name in <String>[
        'TikTok',
        '1Password',
        'Disney+',
        'Booking.com',
        'Yahoo!',
        'AT&T',
        'Coca-Cola',
        "McDonald's",
        '9GAG',
        'ቴሌብር',
        'Café',
        'WeChat',
        'X App',
        'Clash of Clans',
      ]) {
        expect(AppLabelRules.isValid(name), isTrue, reason: name);
      }
    });

    test('invalid names', () {
      for (final name in <String>[
        '',
        'a',
        ' ab',
        'ab ',
        'a  b',
        r'$$',
        '--',
        '😀😀',
        'a\u0007b',
        r'Tik$Tok',
        'Insta😀gram',
        '1\uFE0F',
        'x' * 31,
        '!Hello',
        'Bad\u202EName',
      ]) {
        expect(AppLabelRules.isValid(name), isFalse, reason: name);
      }
      expect(AppLabelRules.isValid('x' * 30), isTrue);
    });

    test('cleanList drops invalid and duplicate names and keeps order', () {
      expect(
          AppLabelRules.cleanList(<Object?>[
            'TikTok',
            'tiktok',
            'a',
            r'$',
            'Disney+',
            ' YouTube ',
            3,
            null
          ]),
          <String>['TikTok', 'Disney+', 'YouTube']);
      expect(
          AppLabelRules.cleanList(List<String>.generate(200, (i) => 'App $i'))
              .length,
          AppSelectionLimits.maxKnownNames);
    });

    test(
        'a summary with an invalid name shows it as "needs a name" instead of failing',
        () {
      final s = AppSelectionSummary.tryParse(_summary(apps: 2, items: <Object?>[
        _item('app', r'Tik$Tok', starred: true),
        _item('app', 'YouTube'),
      ]))!;
      expect(s.items.first.isNamed, isFalse);
      expect(s.namedLabels, <String>['YouTube']);
      expect(s.starredLabels, isEmpty);
      expect(s.unnamedCount, 1);
    });

    test('duplicate names count as needing a name', () {
      final s = AppSelectionSummary.tryParse(_summary(apps: 2, items: <Object?>[
        _item('app', 'TikTok'),
        _item('app', 'tiktok'),
      ]))!;
      expect(s.namedLabels, <String>['TikTok']);
      expect(s.isComplete, isFalse);
    });
  });

  group('nativeThemeArgs', () {
    test('sends ARGB ints for every color and a dark flag', () {
      for (final theme in <SageColors>[SageColors.sage, SageColors.night]) {
        final args = nativeThemeArgs(theme);
        expect(args['bg'], theme.bg.toARGB32());
        expect(args['gold'], theme.gold.toARGB32());
        expect(args['ink'], kInk.toARGB32());
        expect(args['dark'], theme.dark);
        expect(args.length, 8);
      }
    });
  });

  group('UserProfile.appLabels', () {
    test('round-trips through JSON', () {
      final p =
          const UserProfile().copyWith(appLabels: <String>['TikTok', 'Games']);
      final back = UserProfile.fromJson(p.toJson());
      expect(back.appLabels, <String>['TikTok', 'Games']);
    });

    test('an older saved profile without appLabels still loads', () {
      final json = const UserProfile().toJson()..remove('appLabels');
      expect(UserProfile.fromJson(json).appLabels, isEmpty);
    });

    test('damaged lists are cleaned, not fatal', () {
      final json = const UserProfile().toJson()
        ..['appLabels'] = <Object?>['TikTok', 3, null]
        ..['struggleApps'] = 'not a list';
      final p = UserProfile.fromJson(json);
      expect(p.appLabels, <String>['TikTok']);
      expect(p.struggleApps, isEmpty);
    });
  });
}
