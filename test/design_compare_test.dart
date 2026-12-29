// The same screens in today's look and in the light system (LIGHT_SYSTEM_UI),
// for a side-by-side comparison: light and dark, English and Swahili.
//
// Off by default. Run it twice, once per look:
//   flutter test test/design_compare_test.dart \
//     --dart-define=DESIGN_SHOTS=true --update-goldens
//   flutter test test/design_compare_test.dart \
//     --dart-define=DESIGN_SHOTS=true --update-goldens \
//     --dart-define=LIGHT_SYSTEM_UI=true
// The pictures land in test/design_compare/<look>/. They are not committed;
// they are review material, not goldens to compare against.
//
// Boots the real app like app_regression_test.dart. The data is made-up test
// data on top of the recorded fixtures, dated from today, and is the same for
// both looks.

import 'dart:convert';
import 'dart:io';

import 'package:fitflexmobile/main.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/feature_tour.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/light_system_flag.dart';
import 'package:fitflexmobile/shared/rewards/rewards_flag.dart';
import 'package:fitflexmobile/shared/shop_home.dart';
import 'package:fitflexmobile/shared/theme_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _shots = bool.fromEnvironment('DESIGN_SHOTS');
const _look = kLightSystemUi ? 'light-system' : 'today';

/// Pages per role; member pages first, as the member app is the comparison.
const _pages = <String, List<(String, String)>>{
  'member': [
    ('home', '/member'),
    ('checkin', '/member/qr'),
    ('activity', '/member/activity'),
    ('gyms', '/member/gyms'),
    ('trainers', '/member/trainers'),
    ('shop', '/member/shop'),
    ('profile', '/member/profile'),
    ('rewards', '/member/rewards'),
    ('reward-card', '/member/rewards/cards/e1'),
    ('community', '/member/community'),
  ],
  'trainer': [('trainer-home', '/trainer/home')],
  'gym_operator': [('owner-home', '/owner/home')],
  'vendor': [('seller-home', '/vendor/home')],
};

/// Taken again after a scroll, to show what is below the fold.
const _long = {'home', 'activity', 'profile'};

final Map<String, dynamic> _fixtures = _buildFixtures();

String _daysAgo(int days, {int hour = 7}) {
  final n = DateTime.now();
  return DateTime(
    n.year,
    n.month,
    n.day - days,
    hour,
  ).toUtc().toIso8601String();
}

Map<String, String> _bi(String en, String sw) => {'en': en, 'sw': sw};

Map<String, dynamic> _buildFixtures() {
  final f = File('test/fixtures/regression.json');
  if (!f.existsSync()) return <String, dynamic>{};
  final all = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  final member = all['member'] as Map<String, dynamic>;

  final me = member['GET /me'] as Map<String, dynamic>;
  (me['user'] as Map)['displayName'] = 'Amina Test';
  // A photo, for Profile and the round button in the app bar.
  (me['user'] as Map)['photoUrl'] = 'assets/photos/hero/hero_profile.webp';
  me['visitsUsed'] = 7;
  me['visitCap'] = 18;
  me['subscription'] = {
    ...me['subscription'] as Map,
    'tier': 'pro',
    'startedAt': _daysAgo(12),
    'cycleStartedAt': _daysAgo(12),
    'renewsAt': _daysAgo(-18),
    'expiresAt': _daysAgo(-18),
  };

  // Readable names in place of the recorded ids.
  const gymNames = ['Test Gym Mikocheni', 'Test Gym Masaki', 'Test Gym Mbezi'];
  final gyms = [
    for (final (i, g) in (member['GET /gyms'] as List).take(3).indexed)
      {
        ...g as Map<String, dynamic>,
        'name': gymNames[i],
        'location': 'Dar es Salaam',
        'verified': i != 2,
      },
  ];
  member['GET /gyms'] = gyms;
  const trainerNames = ['Neema Test', 'Juma Test', 'Asha Test'];
  member['GET /trainers'] = [
    for (final (i, t) in (member['GET /trainers'] as List).take(3).indexed)
      {
        ...t as Map<String, dynamic>,
        'displayName': trainerNames[i],
        'verified': i == 0,
      },
  ];
  const products = [
    ('Resistance bands', 25000),
    ('Yoga mat', 30000),
    ('Water bottle', 12000),
    ('Skipping rope', 9000),
  ];
  member['GET /shop/products'] = [
    for (final (i, p) in (member['GET /shop/products'] as List).take(4).indexed)
      {
        ...p as Map<String, dynamic>,
        'name': products[i].$1,
        'priceTzs': products[i].$2,
      },
  ];

  final visit = (member['GET /me/checkins'] as List).first as Map;
  member['GET /me/checkins'] = [
    for (final d in [1, 3, 6, 8, 10])
      {
        ...visit,
        'id': 'visit_$d',
        'timestamp': _daysAgo(d, hour: 18),
        'gym': {...visit['gym'] as Map, 'name': gymNames.first},
      },
  ];
  // Events are on for testers; none is listed here.
  member['GET /events/options'] = {'discovery': true};
  member['GET /me/activities'] = {
    'activities': [
      for (final (d, type, minutes) in [
        (0, 'running', 32),
        (1, 'strength', 55),
        (2, 'walking', 40),
        (3, 'strength', 50),
        (7, 'cycling', 45),
        (9, 'running', 28),
      ])
        {
          'id': 'act_$d',
          'userId': 'usr_dev_member',
          'type': type,
          'source': 'manual',
          'startedAt': _daysAgo(d, hour: 6),
          'durationMinutes': minutes,
          'activeMinutes': minutes,
          if (type == 'running') 'distanceKm': 4.6,
        },
    ],
  };
  final card = {
    'enrolmentId': 'e1',
    'campaignId': 'c1',
    'gymId': 'gym_1',
    'gymName': gymNames.first,
    'gymImage': null,
    'eligibility': null,
    'membershipNotice': null,
    'heldRewards': 0,
    'campaignStatus': 'active',
    'campaignStartsAt': _daysAgo(20),
    'campaignEndsAt': _daysAgo(-40),
    'name': _bi('Visit 10 times', 'Tembelea mara 10'),
    'rewardName': _bi('Complimentary smoothie', 'Smoothie ya bure'),
    'rewardDescription': _bi(
      'One smoothie at the gym bar',
      'Smoothie moja kwenye bar ya gym',
    ),
    'rewardImageUrl': null,
    'terms': _bi('One stamp a day.', 'Muhuri mmoja kwa siku.'),
    'termsVersion': 1,
    'status': 'active',
    'periodNo': 1,
    'joinedAt': _daysAgo(18),
    'endedAt': null,
    'endReason': null,
    'stamps': 7,
    'stampsRequired': 10,
    'remaining': 3,
    'lastQualifyingVisitAt': _daysAgo(1, hour: 18),
    'completed': false,
    'completedAt': null,
    'reward': {'status': 'reserved', 'issuedAt': null, 'expiresAt': null},
  };
  member['GET /me/loyalty/cards'] = {
    'cards': [card],
  };
  member['GET /me/loyalty/campaigns'] = {'campaigns': <Object>[]};
  member['GET /me/loyalty/rewards'] = {'rewards': <Object>[]};
  member['GET /me/loyalty/cards/e1/stamps'] = {
    'stamps': [
      for (final d in [1, 3, 6, 8, 10])
        {'id': 'st_$d', 'visitAt': _daysAgo(d, hour: 18), 'status': 'active'},
    ],
  };
  return all;
}

MockClient _client() => MockClient((req) async {
  final role = (req.headers['authorization'] ?? '').replaceFirst('Bearer ', '');
  final key = '${req.method} ${req.url.path}';
  if (req.method != 'GET') return http.Response('{}', 200);
  final body = ((_fixtures[role] as Map?) ?? const {})[key];
  if (body == null) {
    return http.Response(jsonEncode({'error': 'not_recorded'}), 404);
  }
  return http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
});

Future<void> _loadFonts() async {
  Future<ByteData> f(String p) async =>
      ByteData.sublistView(File(p).readAsBytesSync());
  Future<void> family(String name, String file, List<int> weights) async {
    final loader = FontLoader(name);
    for (final w in weights) {
      loader.addFont(f('assets/fonts/$file-$w.ttf'));
    }
    await loader.load();
  }

  await family('Inter', 'Inter', [400, 500, 600, 700, 800, 900]);
  await family('Plus Jakarta Sans', 'PlusJakartaSans', [
    400,
    500,
    600,
    700,
    800,
  ]);
  await family('JetBrains Mono', 'JetBrainsMono', [400, 500, 700]);
  final root = Platform.environment['FLUTTER_ROOT'];
  final icons = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(f(icons.path))).load();
  }
}

Future<void> _settle(WidgetTester tester, [int frames = 8]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  // Let asset images finish decoding, and fade in, first: a photo hero needs
  // more than one round (load, decode, fade).
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }
  await expectLater(
    find.byType(MaterialApp).first,
    matchesGoldenFile('design_compare/$_look/$name.png'),
  );
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    WidgetsApp.debugAllowBannerOverride = false;
    debugShopHomeV2Override = false;
    debugLoyaltyRewardsOverride = true;
  });
  tearDownAll(() {
    WidgetsApp.debugAllowBannerOverride = true;
    debugShopHomeV2Override = null;
    debugLoyaltyRewardsOverride = null;
  });

  for (final entry in _pages.entries) {
    final role = entry.key;
    for (final lang in ['en', 'sw']) {
      for (final mode in ['light', 'dark']) {
        testWidgets('$_look: $role ($lang, $mode)', skip: !_shots, (
          tester,
        ) async {
          tester.view.physicalSize = const Size(390 * 2, 844 * 2);
          tester.view.devicePixelRatio = 2;
          addTearDown(tester.view.reset);
          await http.runWithClient(() async {
            final me = ((_fixtures[role] as Map?)?['GET /me'] as Map?)?['user'];
            SharedPreferences.setMockInitialValues({
              'token': role,
              'role': role,
              'user': jsonEncode(me ?? {'id': 'u_$role', 'userType': role}),
              'locale': lang,
              'lang_selected': true,
              ThemeNotifier.prefsKey: mode,
            });
            final api = ApiClient(baseUrl: 'http://fixtures.local');
            final auth = AuthState(api);
            await auth.hydrate();
            final theme = ThemeNotifier();
            await theme.load();
            await tester.pumpWidget(
              FitFlexApp(
                api: api,
                auth: auth,
                locale: FFLocale()..set(Locale(lang)),
                themeNotifier: theme,
              ),
            );
            await _settle(tester, 14);
            for (final (name, path) in entry.value) {
              final ctx = tester.element(find.byType(Navigator).first);
              GoRouter.of(ctx).go(path);
              await _settle(tester);
              await _shot(tester, '$name-$lang-$mode');
              final list = find.byType(Scrollable);
              if (_long.contains(name) && list.evaluate().isNotEmpty) {
                await tester.drag(list.first, const Offset(0, -620));
                await _settle(tester, 2);
                await _shot(tester, '$name-more-$lang-$mode');
              }
            }
            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 31));
          }, _client);
        });
      }
    }
  }

  // The feature tour (FEATURE_TOUR) as it opens over each role's home, on an
  // ordinary phone and on a small one with large text.
  for (final role in _pages.keys) {
    for (final lang in ['en', 'sw']) {
      for (final (mode, size, scale) in [
        ('light', const Size(390, 844), 1.0),
        ('dark', const Size(390, 844), 1.0),
        ('small', const Size(320, 568), 1.3),
      ]) {
        testWidgets('$_look: tour, $role ($lang, $mode)', skip: !_shots, (
          tester,
        ) async {
          tester.view.physicalSize = size * 2;
          tester.view.devicePixelRatio = 2;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          debugFeatureTourOverride = true;
          addTearDown(() {
            debugFeatureTourOverride = null;
            tester.platformDispatcher.clearTextScaleFactorTestValue();
            tester.view.reset();
          });
          PackageInfo.setMockInitialValues(
            appName: 'FitFlex',
            packageName: 'test',
            version: '1',
            buildNumber: '1',
            buildSignature: '',
          );
          await http.runWithClient(() async {
            final me = ((_fixtures[role] as Map?)?['GET /me'] as Map?)?['user'];
            SharedPreferences.setMockInitialValues({
              'token': role,
              'role': role,
              'user': jsonEncode(me ?? {'id': 'u_$role', 'userType': role}),
              'locale': lang,
              'lang_selected': true,
              ThemeNotifier.prefsKey: mode == 'dark' ? 'dark' : 'light',
            });
            final api = ApiClient(baseUrl: 'http://fixtures.local');
            final auth = AuthState(api);
            await auth.hydrate();
            final theme = ThemeNotifier();
            await theme.load();
            await tester.pumpWidget(
              FitFlexApp(
                api: api,
                auth: auth,
                locale: FFLocale()..set(Locale(lang)),
                themeNotifier: theme,
              ),
            );
            await _settle(tester, 14);
            final next = find.byKey(const Key('feature-tour-next'));
            for (var i = 1; next.evaluate().isNotEmpty; i++) {
              await _shot(tester, 'tour-$role-$i-$lang-$mode');
              await tester.ensureVisible(next);
              await tester.tap(next);
              await _settle(tester, 2);
            }
            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 31));
          }, _client);
        });
      }
    }
  }
}
