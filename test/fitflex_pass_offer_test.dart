// The FitFlex Pass under a gym's own daily / weekly / monthly prices: when it
// shows, what it says, and where it leads.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/router.dart';
import 'package:fitflexmobile/screens/member/member_shell.dart';
import 'package:fitflexmobile/screens/member/widgets/fitflex_pass_offer.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/design_tokens.dart';
import 'package:fitflexmobile/shared/formatters.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/models.dart';
import 'package:fitflexmobile/shared/pass_gyms.dart';

Gym _gym(
  String id,
  String tier, {
  bool verified = true,
  String status = 'active',
  String? accessMode,
}) => Gym.fromJson({
  'id': id,
  'name': 'Gym $id',
  'tier': tier,
  'location': 'Kinondoni',
  'perVisitRate': 5000,
  'ratePerDay': 7000,
  'ratePerWeek': 30000,
  'ratePerMonth': 90000,
  'commissionRate': 12,
  'status': status,
  'verified': verified,
  'accessMode': accessMode,
});

// Prices no build has typed in, so a test can only pass on what was sent.
final _passes = [
  for (final (key, price, visits, access) in [
    ('premium', 99100, 30, 'premium'),
    ('basic', 31100, 12, 'standard'),
    ('pro', 62200, -1, 'midtier'),
  ])
    PassTier.fromJson({
      'key': key,
      'label': key,
      'monthlyPrice': price,
      'visits': visits,
      'gymAccess': access,
    }),
];

final _std = _gym('s1', 'standard');
final _mid = _gym('m1', 'midtier');
final _lux = _gym('l1', 'luxury_executive');

Map<String, dynamic> _pass(String tier, {String id = 'sub_1'}) => {
  'id': id,
  'type': 'platform_pass',
  'tier': tier,
  'status': 'active',
};

MemberData _data({
  Map<String, dynamic>? pass,
  Map<String, dynamic>? subscription,
  bool pending = false,
  int visitsUsed = 0,
  int? visitCap,
}) => MemberData()
  ..gyms = [_std, _gym('s2', 'standard'), _mid, _lux]
  ..passes = _passes
  ..passesLoaded = true
  ..me = MemberMeResponse.fromJson({
    'user': {'id': 'u1', 'userType': 'member', 'onboardingCompleted': true},
    'subscription': subscription ?? pass,
    'entitlements': {'fitflexPass': pass, 'gymSubscriptions': <Object>[]},
    'visitsUsed': visitsUsed,
    'visitCap': visitCap,
    'pendingPayments': [
      if (pending)
        {
          'id': 'pay_1',
          'productType': 'FITFLEX_PASS',
          'tier': 'basic',
          'amountTzs': 31100,
          'status': 'pending',
          'requestedAt': '2026-12-29T10:00:00Z',
        },
    ],
  });

Future<void> _open(
  WidgetTester tester,
  MemberData data,
  Gym gym, {
  String lang = 'en',
}) async {
  final api = ApiClient(baseUrl: 'http://localhost:0');
  final router = GoRouter(
    initialLocation: '/member/gyms/${gym.id}',
    routes: [
      GoRoute(
        path: '/member/gyms/:id',
        builder: (_, s) => MemberGymDetailPage(gymId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.memberPasses,
        builder: (_, _) => const MemberPassesPage(),
      ),
      GoRoute(
        path: AppRoutes.memberQr,
        builder: (_, _) => const Scaffold(body: Text('QR PAGE')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    AppScope(
      api: api,
      auth: AuthState(api),
      child: FFLocaleScope(
        notifier: FFLocale()..set(Locale(lang)),
        child: MemberDataScope(
          data: data,
          child: MaterialApp.router(
            theme: buildTheme(),
            supportedLocales: const [Locale('en'), Locale('sw')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            routerConfig: router,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

const _card = Key('gym-section-pass-offer');
const _button = Key('pass-offer-button');

void main() {
  tearDown(() => FFLocale().set(const Locale('en')));

  group('which pass is offered', () {
    test('no pass: the cheapest one that opens this gym', () {
      final std = passOfferFor(_std, _data())!;
      expect(std.kind, PassOfferKind.subscribe);
      expect(std.tier!.id, 'basic');
      expect(std.otherGyms, 1, reason: 'the other standard gym');
      final mid = passOfferFor(_mid, _data())!;
      expect(mid.tier!.id, 'pro');
      expect(mid.otherGyms, 2);
    });

    test('nothing when no pass on sale opens the gym', () {
      expect(passOfferFor(_lux, _data()), isNull);
      expect(passOfferFor(_gym('o', 'online'), _data()), isNull);
      expect(
        passOfferFor(_gym('f', 'standard', accessMode: 'free_online'), _data()),
        isNull,
      );
      expect(
        passOfferFor(_gym('x', 'standard', status: 'suspended'), _data()),
        isNull,
      );
    });

    test('nothing until the passes are loaded', () {
      expect(passOfferFor(_std, _data()..passesLoaded = false), isNull);
      expect(passOfferFor(_std, _data()..passes = []), isNull);
    });

    test('an unknown gym access is never said to open a gym', () {
      expect(passOpensGym(null, _std), isFalse);
      expect(passOpensGym('something_new', _std), isFalse);
      final odd = PassTier(id: 'odd', price: 10, gymAccess: null);
      expect(passOfferFor(_std, _data()..passes = [odd]), isNull);
    });

    test('a pass that opens the gym is not sold again', () {
      final o = passOfferFor(_std, _data(pass: _pass('pro')))!;
      expect(o.kind, PassOfferKind.covered);
      expect(o.tier, isNull);
    });

    test('a newer gym plan does not hide the member\'s pass', () {
      final o = passOfferFor(
        _std,
        _data(
          pass: _pass('pro'),
          subscription: {
            'id': 'sub_2',
            'type': 'direct_sub',
            'plan': 'daily',
            'status': 'active',
          },
          // These counts are the gym plan's, not the pass's.
          visitsUsed: 5,
          visitCap: 5,
        ),
      )!;
      expect(o.kind, PassOfferKind.covered);
      expect(o.noVisitsLeft, isFalse);
    });

    test('a gym plan is not a FitFlex Pass', () {
      final o = passOfferFor(
        _std,
        _data(
          subscription: {
            'id': 'sub_2',
            'type': 'direct_sub',
            'plan': 'monthly',
            'status': 'active',
          },
        ),
      )!;
      expect(o.kind, PassOfferKind.subscribe);
    });

    test('a lower pass: the next one up that opens the gym', () {
      final o = passOfferFor(_mid, _data(pass: _pass('basic')))!;
      expect(o.kind, PassOfferKind.upgrade);
      expect(o.tier!.id, 'pro');
      expect(o.currentTierId, 'basic');
    });

    test('a company pays: no upgrade and no new pass', () {
      expect(
        passOfferFor(_mid, _data(pass: _pass('basic', id: 'sub_b2be_1'))),
        isNull,
      );
      expect(passOfferFor(_std, _data()..sponsoredGymAccess = true), isNull);
    });

    test('a pass payment that waits is shown, not a second one', () {
      expect(
        passOfferFor(_std, _data(pending: true))!.kind,
        PassOfferKind.pending,
      );
      expect(
        passOfferFor(_mid, _data(pass: _pass('basic'), pending: true))!.kind,
        PassOfferKind.pending,
      );
      expect(
        passOfferFor(_std, _data(pass: _pass('basic'), pending: true))!.kind,
        PassOfferKind.covered,
      );
    });

    test('an older server without entitlements', () {
      final me = MemberMeResponse.fromJson({
        'user': {'id': 'u1'},
        'subscription': _pass('basic'),
      });
      expect(me.activeFitflexPass?.tier, 'basic');
    });
  });

  group('on the gym page', () {
    testWidgets('sits under the gym prices, with the price that was sent', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _open(tester, _data(), _std);
      expect(
        tester.getTopLeft(find.byKey(_card)).dy,
        greaterThan(
          tester.getBottomLeft(find.byKey(const Key('gym-plans-cta'))).dy,
        ),
      );
      expect(find.text('One pass, many gyms'), findsOneWidget);
      expect(
        find.text('From ${formatCurrency(31100)} a month'),
        findsOneWidget,
      );
      expect(find.text('Basic: 12 visits a month'), findsOneWidget);
      expect(find.textContaining('and 1 other gym.'), findsOneWidget);
      expect(find.byKey(const Key('pass-offer-unverified')), findsNothing);
    });

    testWidgets('leads to the pass page with that pass picked, and Back '
        'returns to the gym', (tester) async {
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final data = _data();
      await _open(tester, data, _mid);
      expect(find.text('Pro: unlimited visits'), findsOneWidget);
      await tester.tap(find.byKey(_button));
      await tester.pumpAndSettle();
      expect(find.byType(MemberPassesPage), findsOneWidget);
      expect(data.selectedTier, 'pro');
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(MemberPassesPage), findsNothing);
      expect(find.text('Gym m1'), findsOneWidget);
    });

    testWidgets('a covered member is sent to their QR', (tester) async {
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _open(tester, _data(pass: _pass('basic')), _std);
      expect(find.text('Your FitFlex Pass opens this gym'), findsOneWidget);
      expect(find.byKey(const Key('pass-offer-price')), findsNothing);
      await tester.tap(find.byKey(_button));
      await tester.pumpAndSettle();
      expect(find.text('QR PAGE'), findsOneWidget);
    });

    testWidgets('no visits left is said, with no QR button', (tester) async {
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _open(
        tester,
        _data(pass: _pass('basic'), visitsUsed: 12, visitCap: 12),
        _std,
      );
      expect(find.text('No visits left on this pass'), findsOneWidget);
      expect(find.byKey(_button), findsNothing);
    });

    testWidgets('a gym that is not verified says the pass may not work', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final gym = _gym('s1', 'standard', verified: false);
      for (final data in [_data(), _data(pass: _pass('basic'))]) {
        data.gyms = [gym, _mid];
        await _open(tester, data, gym);
        expect(find.byKey(const Key('pass-offer-unverified')), findsOneWidget);
        expect(find.textContaining('do not need to buy'), findsNothing);
      }
    });

    testWidgets('no card when no pass opens the gym', (tester) async {
      await _open(tester, _data(), _lux);
      expect(find.byKey(_card), findsNothing);
    });
  });

  testWidgets(
    'also in the sheet with the plans; choosing it closes the sheet',
    (tester) async {
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _open(tester, _data(), _std, lang: 'sw');
      await tester.tap(find.byKey(const Key('gym-plans-cta')));
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      final offer = find.descendant(of: sheet, matching: find.byKey(_button));
      expect(
        find.descendant(
          of: sheet,
          matching: find.text('Pasi moja, gym nyingi'),
        ),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(offer).dy,
        greaterThan(
          tester.getBottomLeft(find.byKey(const Key('gym-plan-monthly'))).dy,
        ),
      );
      await tester.tap(offer);
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(find.byType(MemberPassesPage), findsOneWidget);
    },
  );

  for (final lang in ['en', 'sw']) {
    testWidgets('fits a small phone with large text ($lang)', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(() {
        tester.view.reset();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
      final gym = _gym('m1', 'midtier', verified: false);
      for (final data in [
        _data(),
        _data(pass: _pass('basic')),
        _data(pass: _pass('pro')),
        _data(pending: true),
      ]) {
        await tester.pumpWidget(
          FFLocaleScope(
            notifier: FFLocale()..set(Locale(lang)),
            child: MaterialApp(
              theme: buildTheme(),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(FFTokens.spacingLg),
                  child: FitflexPassOfferCard(
                    offer: passOfferFor(gym, data)!,
                    onPressed: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.textContaining('{'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
