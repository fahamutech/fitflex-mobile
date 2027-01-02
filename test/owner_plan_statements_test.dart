// What FitFlex owes a gym for its own plans sold in the app, week by week, as
// its owner sees it: the weeks, one week with its sales, and where each sale's
// money is. Shown only when the server makes statements. On a fake API.

import 'dart:io';

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/screens/owner/plan_sales/owner_plan_sales_page.dart';
import 'package:fitflexmobile/screens/owner/plan_sales/owner_plan_statements_page.dart';
import 'package:fitflexmobile/screens/owner/plan_sales/plan_sales_widgets.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/components/components.dart';
import 'package:fitflexmobile/shared/design_tokens.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/plan_sales/plan_sales_models.dart';
import 'package:fitflexmobile/shared/plan_sales/plan_statement_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _statement(
  String id,
  String from,
  String to,
  String status, [
  Map<String, dynamic> over = const {},
]) => {
  'id': id,
  'periodStartDate': from,
  'periodEndDate': to,
  'saleCount': 2,
  'soldTzs': 340000,
  'refundedTzs': 150000,
  'commissionTzs': 32300,
  'finalNetTzs': 157700,
  'status': status,
  'onHold': false,
  'paidAt': null,
  'paymentReference': null,
  'paidTo': null,
  ...over,
};

final _paid = _statement('s1', '2027-01-11', '2027-01-17', 'paid', {
  'paidAt': '2027-01-19T22:30:00.000Z',
  'paymentReference': 'CRDB-77',
  'paidTo': {'method': 'bank', 'provider': 'CRDB', 'accountLast4': '1234'},
});

Map<String, dynamic> _line(
  String id,
  String kind,
  int sold,
  int refunded,
  int commission, {
  String plan = 'weekly',
  String? name,
  int part = 1,
  int parts = 1,
  String? buyer = 'Asha Mfano',
}) => {
  'id': id,
  'kind': kind,
  'part': part,
  'parts': parts,
  'soldOn': '2027-01-12',
  'plan': {'kind': plan, 'name': name, 'forTrainer': false},
  'buyer': buyer,
  'priceTzs': 50000,
  'commissionPct': 17,
  'soldTzs': sold,
  'refundedTzs': refunded,
  'commissionTzs': commission,
  'payoutTzs': sold - refunded - commission,
};

class _Api extends ApiClient {
  Map<String, dynamic> list = {
    'gym': {'id': 'g1', 'name': 'Gym ya Mfano'},
    'statements': [
      _statement('s4', '2027-02-01', '2027-02-07', 'submitted'),
      _statement('s3', '2027-01-25', '2027-01-31', 'approved', {
        'onHold': true,
      }),
      _statement('s2', '2027-01-18', '2027-01-24', 'payable'),
      _paid,
      _statement('s0', '2026-12-28', '2027-01-03', 'paid'),
    ],
    'payoutReady': true,
    'payoutBlockedBy': null,
  };
  Map<String, dynamic> detail = {
    'statement': _paid,
    'lines': [
      _line('l1', 'refund', 0, 150000, -25500, plan: 'monthly'),
      _line('l2', 'sale', 50000, 0, 8500),
      _line(
        'l3',
        'part',
        290000,
        0,
        49300,
        plan: 'custom',
        name: 'Nusu mwaka',
        part: 2,
        parts: 6,
      ),
      _line('l4', 'cancelled', -50000, 0, -8500, buyer: null),
      _line('l5', 'sale', 50000, 20000, 5100),
    ],
  };
  ApiException? refuse;

  @override
  Future<PlanStatements> ownerPlanStatements(String gymId) async {
    if (refuse case final e?) throw e;
    return PlanStatements.fromJson(list);
  }

  @override
  Future<PlanStatementDetail> ownerPlanStatement(
    String gymId,
    String id,
  ) async {
    if (refuse case final e?) throw e;
    return PlanStatementDetail.fromJson(detail);
  }

  Map<String, dynamic>? month;

  @override
  Future<PlanSalesMonth> ownerPlanSales(String gymId, {String? month}) async =>
      PlanSalesMonth.fromJson(this.month!);
}

Future<void> _pump(
  WidgetTester tester,
  _Api api,
  Widget page, {
  String lang = 'en',
}) async {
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
          home: page,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const _list = OwnerPlanStatementsPage(gymId: 'g1');
const _one = OwnerPlanStatementPage(gymId: 'g1', statementId: 's1');

Finder _in(String key, String text) => find.descendant(
  of: find.byKey(Key(key)),
  matching: find.textContaining(text),
);

Map<String, dynamic> _month({required bool statements}) {
  Map<String, dynamic> sale(
    String id,
    int gym,
    int paid,
    String payout, [
    Map<String, dynamic> over = const {},
  ]) => {
    'id': id,
    'buyer': 'Asha Mfano',
    'plan': {'kind': 'weekly', 'name': null, 'forTrainer': false},
    'onDate': '2027-01-10',
    'priceTzs': 50000,
    'refundedTzs': 0,
    'commissionPct': 17,
    'commissionTzs': 8500,
    'gymTzs': gym,
    'state': 'waiting',
    if (statements) ...{'payout': payout, 'paidTzs': paid, 'parts': 1},
    ...over,
  };
  return {
    'gym': {'id': 'g1', 'name': 'Gym ya Mfano'},
    'month': '2027-01',
    'today': '2027-01-20',
    'startsOn': '2027-01-05',
    'totals': {
      'count': 4,
      'soldTzs': 200000,
      'refundedTzs': 0,
      'commissionTzs': 34000,
      'gymTzs': 166000,
      if (statements) ...{'paidTzs': 83000, 'inStatementTzs': 41500},
    },
    'sales': [
      sale('p1', 41500, 41500, 'paid'),
      sale('p2', 41500, 0, 'in_statement'),
      sale('p3', 41500, 0, 'waiting'),
      sale('p4', 498000, 83000, 'part_paid', {if (statements) 'parts': 6}),
      sale('p5', 0, 0, 'waiting', {'state': 'refunded', 'refundedTzs': 50000}),
    ],
  };
}

void main() {
  testWidgets('the weeks, newest first, and where each one stands', (
    tester,
  ) async {
    await _pump(tester, _Api(), _list);
    expect(find.text('Gym ya Mfano'), findsOneWidget);
    for (final (id, week, status) in [
      ('s4', '1 – 7 Feb 2027', 'Being checked'),
      ('s3', '25 – 31 Jan 2027', 'Approved'),
      ('s2', '18 – 24 Jan 2027', 'Ready to be paid'),
      ('s1', '11 – 17 Jan 2027', 'Paid'),
      ('s0', '28 Dec – 3 Jan 2027', 'Paid'),
    ]) {
      expect(_in('plan-pay-$id', week), findsOneWidget, reason: id);
      expect(_in('plan-pay-$id', status), findsOneWidget, reason: id);
      expect(_in('plan-pay-$id', 'TSh 157,700'), findsOneWidget, reason: id);
    }
    expect(_in('plan-pay-s3', 'On hold'), findsOneWidget);
    expect(_in('plan-pay-s2', 'On hold'), findsNothing);
    expect(find.byKey(const Key('plan-pay-blocked')), findsNothing);
  });

  testWidgets('an owner who cannot be paid yet is told why', (tester) async {
    for (final (reason, text) in [
      ('kyc_not_started', 'verification is approved'),
      ('payout_account_not_verified', 'verified payout account'),
      ('payout_account_cooling_off', 'changed recently'),
      ('payout_owner_required', 'more than one owner'),
      ('not_payout_owner', 'Another owner'),
      ('something_new', 'not ready to be paid'),
    ]) {
      final api = _Api()
        ..list = {
          'gym': {'id': 'g1', 'name': 'Gym'},
          'statements': <Object>[],
          'payoutReady': false,
          'payoutBlockedBy': reason,
        };
      await _pump(
        tester,
        api,
        OwnerPlanStatementsPage(key: Key(reason), gymId: 'g1'),
      );
      expect(_in('plan-pay-blocked', text), findsOneWidget, reason: reason);
      expect(find.text('No weekly payment yet'), findsOneWidget);
    }
  });

  testWidgets('one week: what was paid, how it was reached, and every sale', (
    tester,
  ) async {
    await _pump(tester, _Api(), _one);
    expect(find.text('11 – 17 Jan 2027'), findsOneWidget);
    expect(find.text('You were paid'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('plan-pay-net'))).data,
      'TSh 157,700',
    );
    for (final t in ['340,000', '-150,000', '-32,300']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    // 10:30 PM UTC is already the next day in Tanzania.
    for (final t in ['20 Jan 2027', 'CRDB ····1234', 'CRDB-77']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(_in('plan-pay-line-l1', '−TSh 124,500'), findsOneWidget);
    expect(
      _in('plan-pay-line-l1', 'Refund after you were paid'),
      findsOneWidget,
    );
    expect(_in('plan-pay-line-l1', 'commission'), findsNothing);
    expect(_in('plan-pay-line-l2', 'TSh 41,500'), findsOneWidget);
    expect(_in('plan-pay-line-l2', 'Weekly pass · 12 Jan'), findsOneWidget);
    expect(
      _in('plan-pay-line-l2', 'Price 50,000, commission 17% (8,500)'),
      findsOneWidget,
    );
    expect(_in('plan-pay-line-l2', 'Month'), findsNothing);
    expect(_in('plan-pay-line-l3', 'Nusu mwaka'), findsOneWidget);
    expect(_in('plan-pay-line-l3', 'Month 2 of 6'), findsOneWidget);
    expect(_in('plan-pay-line-l4', 'Payment cancelled'), findsOneWidget);
    expect(_in('plan-pay-line-l4', 'Member'), findsOneWidget);
    expect(_in('plan-pay-line-l5', 'Refunded TSh 20,000'), findsOneWidget);
  });

  testWidgets('a week not paid yet says what will come, and no account', (
    tester,
  ) async {
    final api = _Api()
      ..detail = {
        'statement': _statement('s1', '2027-01-11', '2027-01-17', 'approved', {
          'onHold': true,
          'refundedTzs': 0,
        }),
        'lines': [_line('l2', 'sale', 50000, 0, 8500)],
      };
    await _pump(tester, api, _one, lang: 'sw');
    expect(find.text('Utalipwa'), findsOneWidget);
    expect(find.textContaining('FitFlex imesimamisha'), findsOneWidget);
    expect(find.text('Reference'), findsNothing);
    expect(find.text('Pesa zilizorudishwa'), findsNothing);
  });

  testWidgets('a failure can be tried again', (tester) async {
    final api = _Api()
      ..refuse = ApiException(404, {'error': 'feature_disabled'});
    await _pump(tester, api, _list);
    expect(find.byKey(const Key('plan-pay-s1')), findsNothing);
    api.refuse = null;
    await tester.tap(
      find.descendant(
        of: find.byType(FFErrorState),
        matching: find.byType(FFButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plan-pay-s1')), findsOneWidget);
  });

  testWidgets('the page of sales says where each sale\'s money is', (
    tester,
  ) async {
    const page = OwnerPlanSalesPage(gymId: 'g1');
    await _pump(tester, _Api()..month = _month(statements: true), page);
    expect(find.byKey(const Key('plan-statements-open')), findsOneWidget);
    expect(_in('plan-sale-p1', 'Paid to you'), findsOneWidget);
    expect(_in('plan-sale-p2', 'In a weekly payment'), findsOneWidget);
    expect(_in('plan-sale-p3', 'Waiting'), findsOneWidget);
    expect(_in('plan-sale-p4', 'TSh 83,000 paid so far'), findsOneWidget);
    expect(_in('plan-sale-p4', 'over 6 months'), findsOneWidget);
    expect(_in('plan-sale-p5', 'Waiting'), findsNothing);
    expect(_in('plan-sale-p5', 'Refunded TSh 50,000'), findsOneWidget);
    expect(find.textContaining('pays your share every week'), findsOneWidget);
  });

  testWidgets('without statements on the server the page says none of it', (
    tester,
  ) async {
    const page = OwnerPlanSalesPage(gymId: 'g1');
    await _pump(tester, _Api()..month = _month(statements: false), page);
    expect(find.byKey(const Key('plan-statements-open')), findsNothing);
    for (final t in ['Paid to you', 'Waiting', 'In a weekly payment']) {
      expect(find.text(t), findsNothing, reason: t);
    }
    expect(find.textContaining('does not show whether'), findsOneWidget);
  });

  testWidgets('large text on a narrow phone fits', (tester) async {
    for (final page in [_list, _one]) {
      await _pump(tester, _Api(), page, lang: 'sw');
      tester.view.physicalSize = const Size(320 * 3, 4000 * 3);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    }
  });

  test('a week reads the same whether or not it crosses a month', () {
    expect(planWeek('2027-01-11', '2027-01-17'), '11 – 17 Jan 2027');
    expect(planWeek('2028-01-31', '2028-02-06'), '31 Jan – 6 Feb 2028');
  });

  test('every text exists in both languages, with no long dash', () {
    final keys = {
      for (final f in [
        'owner_plan_statements_page.dart',
        'owner_plan_sales_page.dart',
        'plan_sales_widgets.dart',
      ])
        for (final m in RegExp(r"'((?:planPay|planSales)\.[\w.]+)'").allMatches(
          File('lib/screens/owner/plan_sales/$f').readAsStringSync(),
        ))
          m[1]!,
    };
    expect(keys.length, greaterThan(30));
    for (final k in keys) {
      for (final lang in ['en', 'sw']) {
        final text = FFLocale.textOf(lang, k);
        expect(text, isNotNull, reason: '$lang $k');
        expect(text, isNot(contains('\u2014')), reason: '$lang $k');
      }
    }
  });
}
