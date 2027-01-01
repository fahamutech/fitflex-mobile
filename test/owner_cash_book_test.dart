// The gym owner's book of money in and out (GYM_CASH_BOOK, off by default):
// the month, writing down a daily, weekly, monthly or custom pass, expenses,
// corrections and days with no income. On a fake API, so no network.

import 'dart:io';

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/screens/owner/cash_book/owner_cash_book_page.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/cash_book/cash_book_models.dart';
import 'package:fitflexmobile/shared/design_tokens.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _month([Map<String, dynamic> over = const {}]) => {
  'gym': {'id': 'g1', 'name': 'Gym ya Mfano'},
  'month': '2026-12',
  'today': '2026-12-28',
  'in': {
    'totalTzs': 3590000,
    'fitflexPaidTzs': 1240000,
    'desk': {'totalTzs': 2305000, 'count': 16},
    'recorded': [
      {'category': 'pass', 'totalTzs': 45000, 'count': 1},
    ],
  },
  'out': {
    'totalTzs': 1520000,
    'recorded': [
      {'category': 'rent', 'totalTzs': 1200000, 'count': 1},
      {'category': 'electricity', 'totalTzs': 320000, 'count': 1},
    ],
  },
  'leftTzs': 2070000,
  'previous': {'month': '2026-11', 'inTzs': 10, 'outTzs': 3985000},
  'waitingTzs': 300000,
  'appSales': {'count': 2, 'paidByMembersTzs': 150000},
  'missingDays': ['2026-12-26', '2026-12-27'],
  'passes': [
    {'kind': 'daily', 'planId': null, 'name': null, 'priceTzs': 15000},
    {'kind': 'weekly', 'planId': null, 'name': null, 'priceTzs': 50000},
    {'kind': 'monthly', 'planId': null, 'name': null, 'priceTzs': 150000},
    {'kind': 'custom', 'planId': 'p1', 'name': 'Siku 10', 'priceTzs': 90000},
  ],
  'entries': [
    {
      'id': 'e1',
      'direction': 'in',
      'category': 'pass',
      'amountTzs': 45000,
      'onDate': '2026-12-25',
      'method': 'cash',
      'note': null,
      'pass': {
        'kind': 'daily',
        'planId': null,
        'name': null,
        'unitPriceTzs': 15000,
        'quantity': 3,
      },
    },
    {
      'id': 'e2',
      'direction': 'out',
      'category': 'electricity',
      'amountTzs': 320000,
      'onDate': '2026-12-20',
      'method': 'mobile_money',
      'note': 'LUKU',
      'pass': null,
    },
  ],
  'removed': <Object>[],
  'moreEntries': false,
  ...over,
};

class _Api extends ApiClient {
  Map<String, dynamic> month = _month();
  final asked = <String?>[];
  final sent = <(String, Map<String, dynamic>)>[];
  ApiException? refuse;
  bool already = false;

  @override
  Future<CashBookMonth> ownerCashBook(String gymId, {String? month}) async {
    asked.add(month);
    if (refuse case final e?) throw e;
    return CashBookMonth.fromJson({...this.month, 'month': ?month});
  }

  @override
  Future<Map<String, dynamic>> ownerCashBookAdd(
    String gymId,
    Map<String, dynamic> body,
  ) async {
    sent.add(('add', body));
    if (refuse case final e?) throw e;
    return {
      'entry': {'id': 'e9'},
      'already': already,
    };
  }

  @override
  Future<void> ownerCashBookCorrect(
    String gymId,
    String id,
    Map<String, dynamic> body,
  ) async => sent.add(('correct $id', body));

  @override
  Future<void> ownerCashBookRemove(String gymId, String id) async =>
      sent.add(('remove $id', const {}));

  @override
  Future<List<CashEntryChange>> ownerCashBookHistory(
    String gymId,
    String id,
  ) async => [
    CashEntryChange.fromJson(const {
      'action': 'corrected',
      'at': '2026-12-25T10:00:00.000Z',
      'by': 'Asha',
      'before': {'amountTzs': 60000},
      'after': {'amountTzs': 45000},
    }),
  ];

  @override
  Future<void> ownerCashBookNoneDay(String gymId, String day) async =>
      sent.add(('none $day', const {}));
}

Future<void> _pump(WidgetTester tester, _Api api, {String lang = 'sw'}) async {
  tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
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
          home: const OwnerCashBookPage(gymId: 'g1'),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final at = find.byKey(Key(key));
  await tester.ensureVisible(at);
  await tester.pumpAndSettle();
  await tester.tap(at);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(Key(key)),
      matching: find.byType(EditableText),
    ),
    text,
  );
  await tester.pumpAndSettle();
}

String _value(WidgetTester tester, String key) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byType(EditableText),
      ),
    )
    .controller
    .text;

void main() {
  testWidgets('the month: in, out, left, and what is not counted', (
    tester,
  ) async {
    await _pump(tester, _Api(), lang: 'en');
    expect(find.text('Gym ya Mfano'), findsOneWidget);
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('TSh 2,070,000'), findsOneWidget);
    expect(find.text('TSh 3,590,000'), findsNWidgets(2));
    expect(find.text('1,240,000'), findsOneWidget);
    expect(find.text('Not counted in money in'), findsOneWidget);
    expect(find.text('Plans bought in the app (2)'), findsOneWidget);
    expect(find.text('November 2026: TSh 3,985,000'), findsOneWidget);
    expect(find.text('2 days have no income recorded'), findsOneWidget);
    expect(find.text('Day pass x 3'), findsOneWidget);
    expect(find.textContaining('LUKU'), findsOneWidget);
    expect(find.textContaining('This is not your profit'), findsOneWidget);
  });

  testWidgets('every pass the gym sells can be recorded, at its own price', (
    tester,
  ) async {
    final api = _Api();
    for (final (key, price, pass) in [
      ('daily', 15000, {'kind': 'daily', 'quantity': 3}),
      ('weekly', 50000, {'kind': 'weekly', 'quantity': 3}),
      ('monthly', 150000, {'kind': 'monthly', 'quantity': 3}),
      ('p1', 90000, {'kind': 'custom', 'planId': 'p1', 'quantity': 3}),
    ]) {
      await _pump(tester, api);
      await _tap(tester, 'cash-add-in');
      await _tap(tester, 'cash-pass-$key');
      expect(_value(tester, 'cash-amount'), '$price');
      await _type(tester, 'cash-quantity', '3');
      expect(_value(tester, 'cash-amount'), '${price * 3}');
      await _tap(tester, 'cash-save');
      final (what, body) = api.sent.last;
      expect(what, 'add');
      expect(body['pass'], pass);
      expect(body['amountTzs'], price * 3);
      expect(
        (body['direction'], body['category'], body['onDate'], body['method']),
        ('in', 'pass', '2026-12-28', 'cash'),
      );
      expect('${body['clientRef']}', matches(r'^[A-Za-z0-9._:-]{8,100}$'));
    }
    expect(api.sent, hasLength(4));
  });

  testWidgets('a discount stays, and a pass on no list is written by name', (
    tester,
  ) async {
    final api = _Api();
    await _pump(tester, api);
    await _tap(tester, 'cash-add-in');
    await _tap(tester, 'cash-pass-monthly');
    await _type(tester, 'cash-amount', '140000');
    await _type(tester, 'cash-quantity', '2');
    expect(_value(tester, 'cash-amount'), '140000');
    await _tap(tester, 'cash-pass-other');
    expect(_value(tester, 'cash-amount'), '');
    await _tap(tester, 'cash-save');
    expect(api.sent, isEmpty, reason: 'no name and no price yet');
    await _type(tester, 'cash-pass-name', 'Pass ya wanafunzi');
    await _type(tester, 'cash-amount', '60000');
    await _tap(tester, 'cash-save');
    expect(api.sent.single.$2['pass'], {
      'kind': 'other',
      'name': 'Pass ya wanafunzi',
      'quantity': 2,
    });
  });

  testWidgets('a gym with no prices can still write a pass by name', (
    tester,
  ) async {
    final api = _Api()..month = _month({'passes': <Object>[]});
    await _pump(tester, api);
    await _tap(tester, 'cash-add-in');
    expect(find.byKey(const Key('cash-pass-name')), findsOneWidget);
    expect(find.byKey(const Key('cash-pass-daily')), findsNothing);
  });

  testWidgets('an expense has no pass, and salaries ask for no names', (
    tester,
  ) async {
    final api = _Api();
    await _pump(tester, api);
    await _tap(tester, 'cash-add-out');
    expect(find.byKey(const Key('cash-quantity')), findsNothing);
    await _tap(tester, 'cash-category-salaries');
    expect(find.text('Andika jumla tu, bila majina.'), findsOneWidget);
    await _tap(tester, 'cash-save');
    expect(api.sent, isEmpty);
    await _type(tester, 'cash-amount', '1800000');
    await _tap(tester, 'cash-category-rent');
    expect(find.text('TSh 1,800,000'), findsOneWidget);
    await _tap(tester, 'cash-category-salaries');
    await tester.tap(find.text('Benki'));
    await _tap(tester, 'cash-save');
    final body = api.sent.single.$2;
    expect(body.containsKey('pass'), isFalse);
    expect(
      (body['direction'], body['category'], body['amountTzs'], body['method']),
      ('out', 'salaries', 1800000, 'bank'),
    );
    expect(api.asked, hasLength(2), reason: 'the month is read again');
  });

  testWidgets('leaving a pass for drinks drops the price of the pass', (
    tester,
  ) async {
    await _pump(tester, _Api());
    await _tap(tester, 'cash-add-in');
    expect(_value(tester, 'cash-amount'), '15000');
    await _tap(tester, 'cash-category-drinks');
    expect(_value(tester, 'cash-amount'), '');
    expect(find.byKey(const Key('cash-quantity')), findsNothing);
  });

  testWidgets('a retry that had reached the server keeps the newest values', (
    tester,
  ) async {
    final api = _Api()..already = true;
    await _pump(tester, api);
    await _tap(tester, 'cash-add-out');
    await _type(tester, 'cash-amount', '5000');
    await _tap(tester, 'cash-save');
    expect(api.sent.map((s) => s.$1), ['add', 'correct e9']);
    expect(api.sent.last.$2['amountTzs'], 5000);
  });

  testWidgets('correct an entry at the price of that day, see what it was, '
      'remove it', (tester) async {
    final api = _Api()
      ..month = _month({
        'passes': [
          {'kind': 'daily', 'planId': null, 'name': null, 'priceTzs': 20000},
        ],
      });
    await _pump(tester, api);
    await _tap(tester, 'cash-entry-e1');
    await _type(tester, 'cash-quantity', '2');
    expect(_value(tester, 'cash-amount'), '30000');
    await _tap(tester, 'cash-history');
    expect(find.textContaining('ilikuwa TSh 60,000'), findsOneWidget);
    await _tap(tester, 'cash-save');
    expect(api.sent.single.$1, 'correct e1');
    expect(api.sent.single.$2['amountTzs'], 30000);
    await _tap(tester, 'cash-entry-e2');
    await _tap(tester, 'cash-remove');
    expect(api.sent, hasLength(1), reason: 'asks first');
    await _tap(tester, 'cash-remove-confirm');
    expect(api.sent.last.$1, 'remove e2');
  });

  testWidgets('a day with no income: say so, or fill it in', (tester) async {
    final api = _Api();
    await _pump(tester, api);
    await _tap(tester, 'cash-missing');
    await _tap(tester, 'cash-none-2026-12-26');
    expect(api.sent.single.$1, 'none 2026-12-26');
    expect(find.byKey(const Key('cash-none-2026-12-26')), findsNothing);
    await _tap(tester, 'cash-fill-2026-12-27');
    await _tap(tester, 'cash-save');
    expect(api.sent.last.$2['onDate'], '2026-12-27');
  });

  testWidgets('months go back, and never past this one', (tester) async {
    final api = _Api();
    await _pump(tester, api);
    IconButton button(String k) => tester.widget(find.byKey(Key(k)));
    expect(button('cash-month-after').onPressed, isNull);
    await _tap(tester, 'cash-month-before');
    expect(api.asked.last, '2026-11');
    expect(find.text('Novemba 2026'), findsWidgets);
    expect(button('cash-month-after').onPressed, isNotNull);
  });

  testWidgets('a refusal is said, and nothing typed is lost', (tester) async {
    final api = _Api();
    await _pump(tester, api);
    await _tap(tester, 'cash-add-in');
    api.refuse = ApiException(409, {'error': 'plan_not_offered'});
    await _tap(tester, 'cash-save');
    expect(find.textContaining('haiuzi tena pass hii'), findsOneWidget);
    expect(_value(tester, 'cash-amount'), '15000');
  });

  testWidgets('switched off on the server: the page says it cannot load', (
    tester,
  ) async {
    await _pump(
      tester,
      _Api()..refuse = ApiException(404, {'error': 'feature_disabled'}),
    );
    expect(find.byType(OwnerCashBookPage), findsOneWidget);
    expect(find.byKey(const Key('cash-add-in')), findsNothing);
    expect(find.byKey(const Key('cash-left')), findsNothing);
  });

  testWidgets('fits a small phone with large text, in both languages', (
    tester,
  ) async {
    for (final lang in ['en', 'sw']) {
      await _pump(tester, _Api(), lang: lang);
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final key in ['cash-missing', 'cash-add-in', 'cash-add-out']) {
        await _tap(tester, key);
        expect(tester.takeException(), isNull, reason: '$lang $key');
        await tester.tap(find.byKey(const Key('ff-sheet-close')));
        await tester.pumpAndSettle();
      }
    }
  });

  test('a calendar day and month stay the same in every time zone', () {
    expect(cashDayText(cashDay('2026-12-31')), '2026-12-31');
    expect(cashMonthPlus('2026-12', 1), '2027-01');
    expect(cashMonthPlus('2027-01', -1), '2026-12');
  });

  test('every text is there in both languages', () {
    final used = <String>{
      for (final c in cashInCategories) 'in.$c',
      for (final c in cashOutCategories) 'out.$c',
      for (final m in cashMethods) 'method.$m',
      for (final k in ['daily', 'weekly', 'monthly', 'custom', 'other'])
        'pass.$k',
      for (final a in ['added', 'corrected', 'removed']) 'history.$a',
      for (final k in ['record', 'correct'])
        for (final d in ['in', 'out']) '$k.$d',
    };
    for (final f in Directory('lib/screens/owner/cash_book').listSync()) {
      for (final m in RegExp(
        r"cashText\(\s*context,\s*'([\w.]+)'",
      ).allMatches((f as File).readAsStringSync())) {
        used.add(m[1]!);
      }
    }
    expect(used.length, greaterThan(50));
    for (final k in used) {
      for (final lang in ['en', 'sw']) {
        expect(
          FFLocale.textOf(lang, 'cashBook.$k'),
          isNotNull,
          reason: '$lang $k',
        );
      }
    }
  });

  test('off unless a repository variable turns it on', () {
    String read(String f) => File('.github/workflows/$f').readAsStringSync();
    for (final (f, v) in [
      ('distribute-android.yml', 'TESTERS'),
      ('release-play-store.yml', 'PLAY'),
    ]) {
      expect(
        read(f),
        allOf(
          contains(
            "GYM_CASH_BOOK: \${{ vars.${v}_GYM_CASH_BOOK || 'false' }}\n",
          ),
          contains('--dart-define=GYM_CASH_BOOK="\$GYM_CASH_BOOK"'),
        ),
      );
    }
    for (final f in ['deploy-web.yml', 'ios-testflight.yml']) {
      expect(read(f), isNot(contains('GYM_CASH_BOOK')), reason: f);
    }
  });
}
