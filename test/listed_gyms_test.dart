// Gyms listed for information only (docs/design/listed-gyms.md): hidden unless
// the build switch is on, clearly told apart from partner gyms, and with
// nothing to buy, book or check in with.

import 'dart:io';

import 'package:fitflexmobile/screens/member/listed_gyms/listed_gym_card.dart';
import 'package:fitflexmobile/screens/member/listed_gyms/member_listed_gym_page.dart';
import 'package:fitflexmobile/screens/member/member_shell.dart';
import 'package:fitflexmobile/shared/gym_directory/gym_directory_flag.dart';
import 'package:fitflexmobile/shared/gym_directory/listed_gym.dart';
import 'package:fitflexmobile/shared/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/recording_api.dart';

Map<String, dynamic> _listing(
  String id,
  String name, {
  Map<String, dynamic> extra = const {},
}) => {
  'id': id,
  'kind': 'listing',
  'name': name,
  'description': null,
  'area': {
    'region': 'Arusha',
    'district': 'Arusha City',
    'ward': null,
    'neighbourhood': 'Njiro',
  },
  'address': null,
  'coordinates': null,
  'phone': null,
  'email': null,
  'website': null,
  'socialLinks': <String, dynamic>{},
  'operatingHours': null,
  'amenities': <String>[],
  'temporarilyClosed': false,
  'photos': <Object>[],
  ...extra,
};

final _full = _listing(
  'l1',
  'Njiro Barbell House',
  extra: {
    'description': 'Free weights and a small cardio room',
    'address': 'Njiro Road',
    'coordinates': {'lat': -3.4, 'lng': 36.7},
    'phone': '+255712000111',
    'email': 'info@example.test',
    'website': 'https://example.test/gym',
    'socialLinks': {'instagram': 'https://www.instagram.com/examplegym'},
    'operatingHours': {
      'mon': {'open': '06:00', 'close': '22:00'},
    },
    'amenities': ['Showers'],
    'temporarilyClosed': true,
  },
);

MemberData _members() => MemberData()
  ..gyms = [
    Gym.fromJson({
      'id': 'g1',
      'name': 'Partner Gym',
      'tier': 'standard',
      'location': 'Masaki',
      'status': 'active',
      'amenities': <String>[],
    }),
  ]
  ..gymsLoaded = true
  ..trainersLoaded = true;

Future<PageHost> _tab(
  WidgetTester tester,
  RecordingApi api, {
  String lang = 'en',
  double scale = 1,
  Size size = const Size(390, 2400),
}) async {
  final host = await pumpPage(
    tester,
    api,
    MemberDataScope(data: _members(), child: const MemberGymsTab()),
    user: const {'id': 'm1', 'userType': 'member'},
    lang: lang,
    textScale: scale,
    size: size,
    // The tab may keep a location spinner running.
    settle: false,
    extraRoutes: [
      GoRoute(
        path: '/member/gyms/listed/:id',
        builder: (_, s) => Text('LISTED ${s.pathParameters['id']}'),
      ),
    ],
  );
  await _frames(tester);
  return host;
}

Future<void> _frames(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<PageHost> _page(
  WidgetTester tester,
  RecordingApi api, {
  String lang = 'en',
  double scale = 1,
  Size size = const Size(390, 2400),
}) => pumpPage(
  tester,
  api,
  const MemberListedGymPage(gymId: 'l1'),
  user: const {'id': 'm1', 'userType': 'member'},
  lang: lang,
  textScale: scale,
  size: size,
  keepRequests: true,
  extraRoutes: [
    GoRoute(
      path: '/member/gyms',
      builder: (_, _) => const Text('ROUTE-GYMS'),
      routes: [
        GoRoute(
          path: ':id',
          builder: (_, s) => Text('PARTNER ${s.pathParameters['id']}'),
        ),
        GoRoute(
          path: 'listed/:id',
          builder: (_, s) => Text('LISTED ${s.pathParameters['id']}'),
        ),
      ],
    ),
  ],
);

void main() {
  setUpAll(loadAppFonts);
  setUp(() => debugGymDirectoryMemberOverride = true);
  tearDown(() {
    debugGymDirectoryMemberOverride = null;
    debugGymDemandMemberOverride = null;
  });

  group('the switch', () {
    test('is off in an ordinary build', () {
      debugGymDirectoryMemberOverride = null;
      expect(gymDirectoryMemberEnabled, isFalse);
    });

    apiTest('off: the list is never asked for or shown', (tester, api) async {
      debugGymDirectoryMemberOverride = false;
      api.on('GET /directory/gyms', {
        'gyms': [_full],
      });
      await _tab(tester, api);
      expect(api.sent('GET', '/directory/gyms'), isFalse);
      expect(find.byKey(const Key('listed-gyms')), findsNothing);
      expect(find.text('Partner Gym'), findsWidgets);
    });

    apiTest('on, but the server says no: partner gyms as always', (
      tester,
      api,
    ) async {
      api.fail('GET /directory/gyms', 404, {'error': 'feature_disabled'});
      await _tab(tester, api);
      expect(find.byKey(const Key('listed-gyms')), findsNothing);
      expect(find.text('Partner Gym'), findsWidgets);
    });

    test('only the testers\' build and the Play release can turn it on', () {
      String read(String f) =>
          File('.github/workflows/$f').readAsStringSync();
      expect(
        read('distribute-android.yml'),
        allOf(
          contains(
            "GYM_DIRECTORY_MEMBER: \${{ vars.TESTERS_GYM_DIRECTORY_MEMBER || 'false' }}\n",
          ),
          contains(
            '--dart-define=GYM_DIRECTORY_MEMBER="\$GYM_DIRECTORY_MEMBER"',
          ),
          contains(
            "GYM_DEMAND_MEMBER: \${{ vars.TESTERS_GYM_DEMAND_MEMBER || 'false' }}\n",
          ),
          contains('--dart-define=GYM_DEMAND_MEMBER="\$GYM_DEMAND_MEMBER"'),
        ),
      );
      // Play users see the listed gyms; asking for one waits for its own
      // variable (owner, 2026-12-30).
      expect(
        read('release-play-store.yml'),
        allOf(
          contains(
            "GYM_DIRECTORY_MEMBER: \${{ vars.PLAY_GYM_DIRECTORY_MEMBER || 'true' }}\n",
          ),
          contains(
            '--dart-define=GYM_DIRECTORY_MEMBER="\$GYM_DIRECTORY_MEMBER"',
          ),
          contains(
            "GYM_DEMAND_MEMBER: \${{ vars.PLAY_GYM_DEMAND_MEMBER || 'false' }}\n",
          ),
          contains('--dart-define=GYM_DEMAND_MEMBER="\$GYM_DEMAND_MEMBER"'),
        ),
      );
      for (final f in [
        'deploy-web.yml',
        'ios-testflight.yml',
        'build-flutter.yml',
      ]) {
        expect(read(f), isNot(contains('GYM_DIRECTORY')), reason: f);
        expect(read(f), isNot(contains('GYM_DEMAND')), reason: f);
      }
    });
  });

  group('the Gyms tab', () {
    apiTest('shows them under the partner gyms, marked, and opens them', (
      tester,
      api,
    ) async {
      api.on('GET /directory/gyms', {
        'gyms': [_full, _listing('l2', 'Arusha Fit Room')],
      });
      final host = await _tab(tester, api);
      expect(find.text(host.tr('listedGym.section')), findsOneWidget);
      expect(find.text(host.tr('listedGym.badge')), findsNWidgets(2));
      expect(find.text(host.tr('listedGym.closedForNow')), findsOneWidget);
      final partner = tester.getTopLeft(find.byKey(const Key('gym-card-g1')));
      final first = tester.getTopLeft(
        find.byKey(const Key('listed-gym-card-l2')),
      );
      final second = tester.getTopLeft(
        find.byKey(const Key('listed-gym-card-l1')),
      );
      expect(partner.dy, lessThan(first.dy));
      expect(first.dy, lessThan(second.dy), reason: 'by name');
      await tester.tap(find.byKey(const Key('listed-gym-card-l1')));
      await _frames(tester);
      expect(find.text('LISTED l1'), findsOneWidget);
    });

    apiTest('the search finds them by name and area; a tier filter hides them', (
      tester,
      api,
    ) async {
      api.on('GET /directory/gyms', {
        'gyms': [_full, _listing('l2', 'Arusha Fit Room')],
      });
      await _tab(tester, api);
      await tester.enterText(find.byKey(const Key('gym-search')), 'barbell njiro');
      await _frames(tester);
      expect(find.byKey(const Key('listed-gym-card-l1')), findsOneWidget);
      expect(find.byKey(const Key('listed-gym-card-l2')), findsNothing);
      expect(find.byKey(const Key('gym-no-match')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('gym-search')), '');
      await tester.tap(find.byKey(const Key('gym-filter-standard')));
      await _frames(tester);
      expect(find.byKey(const Key('listed-gyms')), findsNothing);
    });

    for (final lang in ['en', 'sw']) {
      apiTest('fits a small phone with large text ($lang)', (
        tester,
        api,
      ) async {
        api.on('GET /directory/gyms', {
          'gyms': [_full],
        });
        await _tab(
          tester,
          api,
          lang: lang,
          scale: 2,
          size: const Size(320, 4000),
        );
        expect(find.byType(ListedGymCard), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('the page', () {
    apiTest('says what the gym is and offers nothing to buy or use', (
      tester,
      api,
    ) async {
      api.on('GET /directory/gyms/l1', {'gym': _full});
      final host = await _page(tester, api);
      for (final text in [
        'Njiro Barbell House',
        'Njiro, Arusha City',
        'Free weights and a small cardio room',
        '06:00 - 22:00',
        'Showers',
        '+255712000111',
        'info@example.test',
        'example.test',
        'Instagram',
        host.tr('listedGym.notice'),
        host.tr('listedGym.badge'),
        host.tr('listedGym.closedForNow'),
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text(host.tr('listedGym.closedDay')), findsNWidgets(6));
      expect(find.byKey(const Key('listed-gym-directions')), findsOneWidget);
      expect(find.byKey(const Key('listed-gym-call')), findsOneWidget);
      for (final key in [
        'member.subscribe',
        'member.visitWithPass',
        'member.gymPlansTitle',
        'gym.reviews',
        'gym.verified',
      ]) {
        expect(find.text(host.tr(key)), findsNothing, reason: key);
      }
      expect(
        api.requests.map((r) => r.key).toSet(),
        {'GET /directory/gyms/l1'},
        reason: 'no plan, pass, review or reward is asked for',
      );
    });

    apiTest('leaves out what is not known', (tester, api) async {
      api.on('GET /directory/gyms/l1', {'gym': _listing('l1', 'Bare Gym')});
      final host = await _page(tester, api);
      expect(find.text('Bare Gym'), findsOneWidget);
      expect(find.byKey(const Key('listed-gym-call')), findsNothing);
      expect(find.byKey(const Key('listed-gym-hours')), findsNothing);
      expect(find.text(host.tr('listedGym.contact')), findsNothing);
      expect(find.text(host.tr('member.about')), findsNothing);
    });

    apiTest('a gym taken down says so; a failed load can be tried again', (
      tester,
      api,
    ) async {
      api.fail('GET /directory/gyms/l1');
      final host = await _page(tester, api);
      expect(find.byKey(const Key('listed-gym-error')), findsOneWidget);
      api.heal('GET /directory/gyms/l1');
      await tester.tap(find.text(host.tr('common.retry')));
      await tester.pumpAndSettle();
      // Not seeded: the server answers 404.
      expect(find.byKey(const Key('listed-gym-gone')), findsOneWidget);
      await tester.tap(find.text(host.tr('listedGym.seeGyms')));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE-GYMS'), findsOneWidget);
    });

    for (final (kind, shown) in [
      ('listing', 'LISTED k9'),
      ('partner', 'PARTNER k9'),
    ]) {
      apiTest('a merged record opens the gym that was kept ($kind)', (
        tester,
        api,
      ) async {
        api.on('GET /directory/gyms/l1', {
          'movedTo': {'id': 'k9', 'kind': kind},
        });
        await _page(tester, api);
        expect(find.text(shown), findsOneWidget);
      });
    }

    for (final lang in ['en', 'sw']) {
      apiTest('fits a small phone with large text ($lang)', (
        tester,
        api,
      ) async {
        api.on('GET /directory/gyms/l1', {'gym': _full});
        await _page(
          tester,
          api,
          lang: lang,
          scale: 2,
          size: const Size(320, 5000),
        );
        expect(find.text('Njiro Barbell House'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('asking for a gym and reporting a mistake', () {
    const ask = 'PUT /directory/gyms/l1/request';

    apiTest('off in the build: nothing is asked or shown', (tester, api) async {
      api.on('GET /directory/gyms/l1', {'gym': _full});
      api.on('GET /me/gym-requests', {'requests': <Object>[]});
      await _page(tester, api);
      expect(api.sent('GET', '/me/gym-requests'), isFalse);
      expect(find.byKey(const Key('listed-gym-voice')), findsNothing);
    });

    apiTest('on, but the server says no: the page as before', (
      tester,
      api,
    ) async {
      debugGymDemandMemberOverride = true;
      api.on('GET /directory/gyms/l1', {'gym': _full});
      api.fail('GET /me/gym-requests', 404, {'error': 'feature_disabled'});
      await _page(tester, api);
      expect(find.text('Njiro Barbell House'), findsOneWidget);
      expect(find.byKey(const Key('listed-gym-voice')), findsNothing);
    });

    apiTest('asks with what they want, then can take it back', (
      tester,
      api,
    ) async {
      debugGymDemandMemberOverride = true;
      api.on('GET /directory/gyms/l1', {'gym': _full});
      api.on('GET /me/gym-requests', {'requests': <Object>[]});
      api.onCall(ask, (r) => {
        'request': {'gymId': 'l1', ...(r.body! as Map<String, dynamic>)},
      });
      final host = await _page(tester, api);
      await tester.tap(find.byKey(const Key('listed-gym-ask')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CheckboxListTile>(find.byKey(const Key('listed-gym-notify')))
            .value,
        isFalse,
        reason: 'being told is their choice',
      );
      await tester.tap(find.byKey(const Key('listed-gym-interest-classes')));
      await tester.tap(find.byKey(const Key('listed-gym-notify')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('listed-gym-ask-send')));
      await tester.pumpAndSettle();
      expect(api.only('PUT', '/directory/gyms/l1/request').body, {
        'interests': ['classes'],
        'notify': true,
      });
      expect(find.text(host.tr('listedGym.want.asked')), findsOneWidget);
      expect(find.text(host.tr('listedGym.want.willTell')), findsOneWidget);
      await tester.tap(find.byKey(const Key('listed-gym-take-back')));
      await tester.pumpAndSettle();
      expect(api.sent('DELETE', '/directory/gyms/l1/request'), isTrue);
      expect(find.text(host.tr('listedGym.want.title')), findsOneWidget);
    });

    apiTest('a request that fails says so and changes nothing', (
      tester,
      api,
    ) async {
      debugGymDemandMemberOverride = true;
      api.on('GET /directory/gyms/l1', {'gym': _full});
      api.on('GET /me/gym-requests', {'requests': <Object>[]});
      api.fail(ask);
      final host = await _page(tester, api);
      await tester.tap(find.byKey(const Key('listed-gym-ask')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('listed-gym-ask-send')));
      await tester.pumpAndSettle();
      expect(find.text(host.tr('listedGym.voice.failed')), findsOneWidget);
      expect(find.text(host.tr('listedGym.want.title')), findsOneWidget);
    });

    apiTest('reports a mistake; "something else" needs words', (
      tester,
      api,
    ) async {
      debugGymDemandMemberOverride = true;
      api.on('GET /directory/gyms/l1', {'gym': _full});
      api.on('GET /me/gym-requests', {'requests': <Object>[]});
      final host = await _page(tester, api);
      await tester.tap(find.byKey(const Key('listed-gym-report')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('listed-gym-report-other')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('listed-gym-report-send')));
      await tester.pumpAndSettle();
      expect(
        find.text(host.tr('listedGym.report.needsWords')),
        findsOneWidget,
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('listed-gym-report-message')),
          matching: find.byType(EditableText),
        ),
        'The photo shows another place',
      );
      await tester.tap(find.byKey(const Key('listed-gym-report-send')));
      await tester.pumpAndSettle();
      expect(api.only('POST', '/directory/gyms/l1/report').body, {
        'kind': 'other',
        'message': 'The photo shows another place',
      });
    });

    for (final lang in ['en', 'sw']) {
      apiTest('fits a small phone with large text ($lang)', (
        tester,
        api,
      ) async {
        debugGymDemandMemberOverride = true;
        api.on('GET /directory/gyms/l1', {'gym': _full});
        api.on('GET /me/gym-requests', {
          'requests': [
            {
              'gymId': 'l1',
              'interests': ['classes'],
              'notify': true,
            },
          ],
        });
        await _page(
          tester,
          api,
          lang: lang,
          scale: 2,
          size: const Size(320, 5000),
        );
        expect(find.byKey(const Key('listed-gym-take-back')), findsOneWidget);
        await tester.tap(find.byKey(const Key('listed-gym-ask')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('listed-gym-ask-send')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('reading the answer', () {
    test('drops anything that is not a listing, and unsafe links', () {
      expect(ListedGym.tryParse(null), isNull);
      expect(ListedGym.tryParse({'id': 'x', 'name': 'X'}), isNull);
      expect(
        ListedGym.tryParse({'id': 'x', 'kind': 'partner', 'name': 'X'}),
        isNull,
      );
      final g = ListedGym.tryParse(
        _listing(
          'l1',
          'X',
          extra: {
            'website': 'javascript:alert(1)',
            'socialLinks': {
              'instagram': 'http://instagram.com/x',
              'unknown': 'https://example.test/x',
            },
            'photos': [
              {'small': 'https://other.test/a', 'large': 'https://other.test/b'},
              {
                'small': '/directory/gyms/l1/photos/p?size=small',
                'large': '/directory/gyms/l1/photos/p?size=large',
              },
            ],
          },
        ),
      )!;
      expect(g.website, isNull);
      expect(g.socialLinks, isEmpty);
      expect(g.photos, hasLength(1));
      expect(
        ListedGymPhoto.url('https://api.test/', g.photos.single.small),
        'https://api.test/directory/gyms/l1/photos/p?size=small',
      );
    });

    test('directions use the pin, or the name and place without one', () {
      expect(
        ListedGym.tryParse(_full)!.directionsUri.queryParameters['destination'],
        '-3.4,36.7',
      );
      expect(
        ListedGym.tryParse(
          _listing('l1', 'X'),
        )!.directionsUri.queryParameters['destination'],
        'X, Njiro, Arusha City',
      );
    });
  });
}
