// A FitFlex Pass that opens every gym level (server switch PASS_ALL_GYMS).
// fixtures/pass_all_gyms.json holds real answers of the backend's own services
// for a Basic pass: fresh, after one Luxury visit, and after one Standard more.
import 'dart:convert';
import 'dart:io';

import 'package:fitflexmobile/screens/member/member_shell.dart';
import 'package:fitflexmobile/screens/member/widgets/fitflex_pass_offer.dart';
import 'package:fitflexmobile/screens/member/widgets/pass_level_visits.dart';
import 'package:fitflexmobile/screens/member/widgets/pass_summary_card.dart';
import 'package:fitflexmobile/shared/design_tokens.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/models.dart';
import 'package:fitflexmobile/shared/pass_visits.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

final _server =
    jsonDecode(File('test/fixtures/pass_all_gyms.json').readAsStringSync())
        as Map<String, dynamic>;

Gym _gym(String id, String tier, {String? passLevel, String? status}) =>
    Gym.fromJson({
      'id': id,
      'name': 'Gym $id',
      'tier': tier,
      'location': 'Kinondoni',
      'perVisitRate': 5000,
      'commissionRate': 12,
      'status': status ?? 'active',
      'verified': true,
      'passLevel': passLevel ?? tier,
    });

final _std = _gym('s1', 'standard');
final _lux = _gym('l1', 'luxury_executive');

/// [visits] names the fixture answer; null is a member without a pass.
MemberData _data([String? visits]) {
  final pass = visits == null
      ? null
      : {
          'id': 'sub_1',
          'type': 'platform_pass',
          'tier': 'basic',
          'status': 'active',
          'expiresAt': DateTime.now()
              .add(const Duration(days: 20, hours: 3))
              .toUtc()
              .toIso8601String(),
        };
  return MemberData()
    ..gyms = [_std, _lux]
    ..passes = [
      for (final p in _server['passes'] as List)
        PassTier.fromJson(p as Map<String, dynamic>),
    ]
    ..passesLoaded = true
    ..me = MemberMeResponse.fromJson({
      'user': {'id': 'u1', 'userType': 'member', 'onboardingCompleted': true},
      'subscription': pass,
      'entitlements': {'fitflexPass': pass, 'gymSubscriptions': <Object>[]},
      'visitsUsed': 0,
      'visitCap': visits == null ? null : 16,
      if (visits != null) 'passVisits': _server[visits],
    });
}

Future<void> _pump(
  WidgetTester tester,
  MemberData data,
  Widget child, {
  String lang = 'sw',
  double width = 390,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    FFLocaleScope(
      notifier: FFLocale()..set(Locale(lang)),
      child: MemberDataScope(
        data: data,
        child: MaterialApp(
          theme: buildTheme(),
          locale: Locale(lang),
          supportedLocales: const [Locale('en'), Locale('sw')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, w) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: w!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Runs [body] with a context that has the language.
Future<void> _withContext(
  WidgetTester tester,
  String lang,
  void Function(BuildContext) body,
) => _pump(
  tester,
  _data(),
  Builder(
    builder: (context) {
      body(context);
      return const SizedBox();
    },
  ),
  lang: lang,
);

PassVisits _visits(String key) => PassVisits.fromJson(_server[key])!;

void main() {
  tearDown(() => FFLocale().set(const Locale('en')));

  test('each pass on sale says what it gives at each level', () {
    expect(
      {
        for (final p in _data().passes)
          p.id: [for (final l in p.byLevel) l.max],
      },
      {
        'basic': [1, 4, 8, 16],
        'pro': [3, 10, 20, 30],
        'premium': [6, 24, 30, 30],
        'executive': [28, 30, 30, 30],
      },
    );
  });

  test('a server without the switch changes nothing', () {
    expect(PassVisits.fromJson(null), isNull);
    expect(PassVisits.fromJson({'levels': <Object>[]}), isNull);
    final old = PassTier.fromJson({
      'key': 'basic',
      'monthlyPrice': 60000,
      'visits': 16,
      'gymAccess': 'standard',
    });
    expect(old.byLevel, isEmpty);
    expect(old.visitCap, 16);
  });

  test('a visit lower down warns only when a higher level loses one', () {
    final fresh = _visits('fresh');
    final drop = fresh.dropAt('standard')!;
    expect((drop.level, drop.from, drop.to), ('premium', 4, 3));
    expect(fresh.dropAt('luxury_executive'), isNull);
    expect(fresh.dropAt('unknown'), isNull);
    // After one Luxury and one Standard visit, a Standard visit takes nothing.
    expect(_visits('afterBoth').dropAt('standard'), isNull);
  });

  testWidgets('the sentences, in Swahili and English', (tester) async {
    await _withContext(tester, 'sw', (context) {
      expect(
        passLeftSentence(context, _visits('afterLuxury')),
        'Umebaki na Premium mara 2, au Mid-tier mara 4, au Standard mara 8.',
      );
      expect(
        passUsedUpSentence(context, _visits('afterBoth'), 'luxury_executive'),
        'Umemaliza visits za Luxury mwezi huu. Bado una Premium mara 1, au Mid-tier mara 3, au Standard mara 7.',
      );
      expect(
        passDropSentence(context, _visits('fresh').dropAt('standard')!),
        'Ukiingia hapa, utabaki na Premium mara 3 badala ya 4.',
      );
      expect(passTimes(context, 30), 'kila siku');
    });
    await _withContext(tester, 'en', (context) {
      expect(
        passLeftSentence(context, _visits('afterLuxury')),
        'You have left: Premium 2 times, or Mid-tier 4 times, or Standard 8 times.',
      );
      expect(
        passDropSentence(context, _visits('fresh').dropAt('standard')!),
        'If you check in here, your Premium visits drop from 4 to 3.',
      );
      expect(
        passDropSentence(
          context,
          const PassLevelDrop(level: 'luxury_executive', from: 1, to: 0),
        ),
        'If you check in here, you will have no Luxury visits left this month.',
      );
    });
  });

  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.0), (320.0, 1.6)]) {
    testWidgets('a pass on sale says "up to" at $width wide, text x$scale', (
      tester,
    ) async {
      final data = _data();
      await _pump(
        tester,
        data,
        PassLevelOffer(levels: data.passes.first.byLevel),
        width: width,
        textScale: scale,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Visits kwa mwezi:'), findsOneWidget);
      if (scale == 1) {
        expect(find.text('hadi'), findsNWidgets(4));
      } else {
        expect(find.text('Luxury hadi mara 1'), findsOneWidget);
        expect(find.text('au Standard hadi mara 16'), findsOneWidget);
      }
    });
  }

  testWidgets('the gym page tells a pass holder how often they can come', (
    tester,
  ) async {
    await _pump(tester, _data('fresh'), GymPassVisitsCard(gym: _lux));
    expect(
      find.text('Luxury. Kwa pass yako unaweza kuja mara 1 mwezi huu.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('gym-pass-drop')), findsNothing);

    await _pump(tester, _data('fresh'), GymPassVisitsCard(gym: _std));
    expect(find.byKey(const Key('gym-pass-drop')), findsOneWidget);

    await _pump(tester, _data('afterBoth'), GymPassVisitsCard(gym: _lux));
    expect(find.textContaining('Umemaliza visits za Luxury'), findsOneWidget);
  });

  testWidgets('a gym counted as another level is not named by it', (
    tester,
  ) async {
    await _pump(
      tester,
      _data('fresh'),
      GymPassVisitsCard(
        gym: _gym('x', 'standard', passLevel: 'luxury_executive'),
      ),
    );
    expect(
      find.text('Kwa pass yako unaweza kuja mara 1 mwezi huu.'),
      findsOneWidget,
    );
  });

  testWidgets('nothing on the gym page without a pass', (tester) async {
    await _pump(tester, _data(), GymPassVisitsCard(gym: _lux));
    expect(find.byKey(const Key('gym-pass-visits')), findsNothing);
  });

  test('beside a gym\'s own prices, Basic is offered at every gym', () {
    final offer = passOfferFor(_lux, _data())!;
    expect(offer.kind, PassOfferKind.subscribe);
    expect(offer.tier!.id, 'basic');
    expect(offer.visitsHere, 1);
    expect(passOfferFor(_std, _data())!.visitsHere, 16);

    final mine = passOfferFor(_lux, _data('fresh'))!;
    expect(mine.kind, PassOfferKind.covered);
    expect(mine.visitsHere, 1);
    expect(mine.noVisitsLeft, isFalse);
    expect(passOfferFor(_lux, _data('afterBoth'))!.noVisitsLeft, isTrue);
  });

  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.0), (320.0, 1.6)]) {
    testWidgets('the pass card fits at $width wide, text x$scale', (
      tester,
    ) async {
      final data = _data('afterLuxury');
      await _pump(
        tester,
        data,
        PassSummaryCard(data: data),
        width: width,
        textScale: scale,
      );
      expect(find.byKey(const Key('pass-level-cells')), findsOneWidget);
      expect(find.byKey(const Key('pass-visits-used')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('no point, weight or budget is ever shown', (tester) async {
    for (final lang in ['sw', 'en']) {
      final data = _data('fresh');
      await _pump(
        tester,
        data,
        Column(
          children: [
            PassSummaryCard(data: data),
            GymPassVisitsCard(gym: _std),
            PassLevelOffer(levels: data.passes.first.byLevel),
          ],
        ),
        lang: lang,
      );
      expect(
        find.textContaining(RegExp('point|weight|budget|pointi')),
        findsNothing,
      );
    }
  });
}
