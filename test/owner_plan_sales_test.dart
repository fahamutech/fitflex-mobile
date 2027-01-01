// The gym's own plans sold in the app, for its owner (GYM_PLAN_SALES, off by
// default): the month, each sale with the commission, refunds and the first
// day that counts. On a fake API, so no network.

import 'dart:io';

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/screens/owner/plan_sales/owner_plan_sales_page.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/components/components.dart';
import 'package:fitflexmobile/shared/design_tokens.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/plan_sales/plan_sales_flag.dart';
import 'package:fitflexmobile/shared/plan_sales/plan_sales_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _sale(
  String id,
  String kind,
  int price, {
  String? name,
  String? buyer = 'Asha Mfano',
  bool trainer = false,
  int refunded = 0,
  num pct = 17,
  int? commission,
  String state = 'waiting',
}) {
  final cut = commission ?? ((price - refunded) * pct / 100).round();
  return {
    'id': id,
    'buyer': buyer,
    'plan': {'kind': kind, 'name': name, 'forTrainer': trainer},
    'paidAt': '2027-01-10T07:00:00.000Z',
    'onDate': '2027-01-10',
    'priceTzs': price,
    'refundedTzs': refunded,
    'commissionPct': pct,
    'commissionTzs': cut,
    'gymTzs': price - refunded - cut,
    'state': state,
  };
}

Map<String, dynamic> _month([Map<String, dynamic> over = const {}]) => {
  'gym': {'id': 'g1', 'name': 'Gym ya Mfano'},
  'month': '2027-02',
  'today': '2027-02-20',
  'startsOn': '2027-01-05',
  'currency': 'TZS',
  'commissionPct': 17,
  'totals': {
    'count': 3,
    'soldTzs': 470000,
    'refundedTzs': 50000,
    'commissionTzs': 71400,
    'gymTzs': 348600,
  },
  'sales': [
    _sale('p1', 'weekly', 50000),
    _sale('p2', 'custom', 240000, name: 'Couple', buyer: 'Neema Sampuli'),
    _sale('p3', 'monthly', 150000, refunded: 20000, state: 'part_refunded'),
    _sale(
      'p4',
      'daily',
      30000,
      trainer: true,
      refunded: 30000,
      state: 'refunded',
      buyer: null,
    ),
  ],
  'moreSales': false,
  ...over,
};

class _Api extends ApiClient {
  Map<String, dynamic> month = _month();
  final asked = <String?>[];
  ApiException? refuse;

  @override
  Future<PlanSalesMonth> ownerPlanSales(String gymId, {String? month}) async {
    asked.add(month);
    if (refuse case final e?) throw e;
    return PlanSalesMonth.fromJson({...this.month, 'month': ?month});
  }
}

Future<void> _pump(WidgetTester tester, _Api api, {String lang = 'sw'}) async {
  tester.view.physicalSize = const Size(390 * 3, 1800 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final locale = FFLocale()..set(Locale(lang));
  await tester.pumpWidget(
    AppScope(
      api: api,
      auth: AuthState(api),
      child: FFLocaleScope(
        notifier: locale,
        child: MaterialApp(
          theme: buildTheme(),
          locale: Locale(lang),
          supportedLocales: const [Locale('en'), Locale('sw')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const OwnerPlanSalesPage(gymId: 'g1'),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _in(String id, String text) => find.descendant(
  of: find.byKey(Key('plan-sale-$id')),
  matching: find.textContaining(text),
);

bool _can(WidgetTester tester, String key) =>
    tester.widget<IconButton>(find.byKey(Key(key))).onPressed != null;

void main() {
  testWidgets('the month and each sale, as the server worked them out', (
    tester,
  ) async {
    await _pump(tester, _Api(), lang: 'en');
    expect(find.text('Gym ya Mfano'), findsOneWidget);
    expect(find.text('February 2027'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('plan-sales-yours'))).data,
      'TSh 348,600',
    );
    for (final t in ['470,000', '-50,000', '-71,400', 'Plans sold (3)']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(_in('p1', 'Asha Mfano'), findsOneWidget);
    expect(_in('p1', 'TSh 41,500'), findsOneWidget);
    expect(_in('p1', 'Weekly pass · 10 Jan'), findsOneWidget);
    expect(_in('p1', 'Price 50,000, commission 17% (8,500)'), findsOneWidget);
    expect(_in('p1', 'Refunded'), findsNothing);
    expect(_in('p2', 'Couple · 10 Jan'), findsOneWidget);
    expect(_in('p3', 'Refunded TSh 20,000'), findsOneWidget);
    expect(_in('p4', 'Member'), findsOneWidget);
    expect(_in('p4', 'Day pass for a trainer'), findsOneWidget);
    expect(_in('p4', 'TSh 0'), findsOneWidget);
    expect(find.textContaining('does not show whether'), findsOneWidget);
    expect(find.textContaining('Sales count from'), findsNothing);
  });

  testWidgets('a part rate keeps its decimals, and no refund shows no line', (
    tester,
  ) async {
    final api = _Api()
      ..month = _month({
        'sales': [_sale('p1', 'weekly', 50000, pct: 12.5)],
        'totals': {
          'count': 1,
          'soldTzs': 50000,
          'refundedTzs': 0,
          'commissionTzs': 6250,
          'gymTzs': 43750,
        },
        'moreSales': true,
      });
    await _pump(tester, api);
    expect(_in('p1', 'commission 12.5% (6,250)'), findsOneWidget);
    expect(find.text('Pesa zilizorudishwa'), findsNothing);
    expect(find.textContaining('500 mpya tu'), findsOneWidget);
  });

  testWidgets('months run from the first day that counts to this month', (
    tester,
  ) async {
    final api = _Api();
    await _pump(tester, api);
    expect(_can(tester, 'cash-month-before'), isTrue);
    expect(_can(tester, 'cash-month-after'), isFalse);
    await tester.tap(find.byKey(const Key('cash-month-before')));
    await tester.pumpAndSettle();
    expect(api.asked, [null, '2027-01']);
    expect(_can(tester, 'cash-month-before'), isFalse);
    expect(_can(tester, 'cash-month-after'), isTrue);
    expect(find.text('Mauzo yanahesabiwa kuanzia 5 Jan.'), findsOneWidget);
  });

  testWidgets('a month with no sale says so', (tester) async {
    final api = _Api()
      ..month = _month({'sales': <Object>[], 'totals': <String, Object>{}});
    await _pump(tester, api);
    expect(find.textContaining('Hakuna plan iliyonunuliwa'), findsOneWidget);
    expect(find.text('TSh 0'), findsOneWidget);
  });

  testWidgets('a failure keeps the month on the page, and can be tried again', (
    tester,
  ) async {
    final api = _Api()
      ..refuse = ApiException(404, {'error': 'feature_disabled'});
    await _pump(tester, api);
    expect(find.byType(OwnerPlanSalesPage), findsOneWidget);
    expect(find.byKey(const Key('plan-sales-yours')), findsNothing);
    api.refuse = null;
    await tester.tap(
      find.descendant(
        of: find.byType(FFErrorState),
        matching: find.byType(FFButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plan-sales-yours')), findsOneWidget);
    api.refuse = ApiException(500, {'error': 'gym_plan_sales_failed'});
    await tester.tap(find.byKey(const Key('cash-month-before')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plan-sales-yours')), findsOneWidget);
    expect(_can(tester, 'cash-month-before'), isTrue);
  });

  testWidgets('large text on a narrow phone fits', (tester) async {
    final api = _Api();
    await _pump(tester, api);
    tester.view.physicalSize = const Size(320 * 3, 3000 * 3);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('every text exists in both languages, with no long dash', () {
    final keys = RegExp(r"'(planSales\.[\w.]+)'")
        .allMatches(
          File(
            'lib/screens/owner/plan_sales/owner_plan_sales_page.dart',
          ).readAsStringSync(),
        )
        .map((m) => m[1]!)
        .followedBy(['planSales.open']);
    for (final k in keys) {
      for (final lang in ['en', 'sw']) {
        final text = FFLocale.textOf(lang, k);
        expect(text, isNotNull, reason: '$lang $k');
        expect(text, isNot(contains('\u2014')), reason: '$lang $k');
      }
    }
  });

  test('off unless a repository variable turns it on', () {
    expect(gymPlanSalesEnabled, isFalse);
    String read(String f) => File('.github/workflows/$f').readAsStringSync();
    for (final (f, v) in [
      ('distribute-android.yml', 'TESTERS'),
      ('release-play-store.yml', 'PLAY'),
    ]) {
      expect(
        read(f),
        allOf(
          contains(
            "GYM_PLAN_SALES: \${{ vars.${v}_GYM_PLAN_SALES || 'false' }}\n",
          ),
          contains('--dart-define=GYM_PLAN_SALES="\$GYM_PLAN_SALES"'),
        ),
      );
    }
    for (final f in ['deploy-web.yml', 'ios-testflight.yml']) {
      expect(read(f), isNot(contains('GYM_PLAN_SALES')), reason: f);
    }
  });
}
