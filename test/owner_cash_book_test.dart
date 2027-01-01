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
    {
      'kind': 'custom',
      'planId': 'p2',
      'name': 'Couple',
      'priceTzs': 240000,
      'people': 2,
    },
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
      },
      'member': {'id': 'm1', 'name': 'Asha Mfano', 'state': 'member'},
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
  String? inviteToken;
  String? onFitflex;
  String? membership;
  final searched = <String?>[];

  @override
  Future<Map<String, dynamic>> ownerMembers({
    String? gymId,
    String? memberType,
    String? status,
    String? search,
  }) async {
    searched.add(search);
    final found = [
      for (var i = 1; i <= 7; i++)
        {
          'id': 'm$i',
          'displayName': i == 1 ? 'Asha Mfano' : 'Member wa $i',
          'phone': '+25571234567$i',
          'memberType': i == 2 ? 'fitflex' : 'direct',
          'status': i == 3 ? 'expired' : 'active',
          'expiresAt': i == 2
              ? null
              : i == 3
              ? '2020-01-05T00:00:00.000Z'
              : '2099-01-22T00:00:00.000Z',
        },
    ].where((m) => '${m['displayName']}'.contains(search?.trim() ?? ''));
    return {'members': found.toList(), 'stats': const <String, dynamic>{}};
  }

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
    if (onFitflex case final name?
        when (body['member'] as Map)['existing'] != true) {
      throw ApiException(409, {'error': 'on_fitflex', 'maskedName': name});
    }
    sent.add(('add', body));
    if (refuse case final e?) throw e;
    return {
      'entry': {'id': 'e9'},
      'already': already,
      if (inviteToken != null) 'invitation': {'id': 'i1', 'token': inviteToken},
    };
  }

  @override
  Future<void> ownerCashBookCorrect(
    String gymId,
    String id,
    Map<String, dynamic> body,
  ) async => sent.add(('correct $id', body));

  @override
  Future<String?> ownerCashBookRemove(String gymId, String id) async {
    sent.add(('remove $id', const {}));
    return membership;
  }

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
    expect(find.text('Day pass'), findsOneWidget);
    expect(find.textContaining('Asha Mfano'), findsOneWidget);
    expect(find.textContaining('LUKU'), findsOneWidget);
    expect(find.textContaining('This is not your profit'), findsOneWidget);
  });

  testWidgets('every pass the gym sells, at its own price, to a member', (
    tester,
  ) async {
    final api = _Api();
    for (final (key, price, pass) in [
      ('daily', 15000, {'kind': 'daily'}),
      ('weekly', 50000, {'kind': 'weekly'}),
      ('monthly', 150000, {'kind': 'monthly'}),
      ('p1', 90000, {'kind': 'custom', 'planId': 'p1'}),
    ]) {
      await _pump(tester, api);
      await _tap(tester, 'cash-add-in');
      await _tap(tester, 'cash-pass-$key');
      expect(_value(tester, 'cash-amount'), '$price');
      await _tap(tester, 'cash-member-m1');
      await _tap(tester, 'cash-save');
      final (what, body) = api.sent.last;
      expect(what, 'add');
      expect(body['pass'], pass);
      expect(body['member'], {'id': 'm1'});
      expect(body['amountTzs'], price);
      expect(
        (body['direction'], body['category'], body['onDate'], body['method']),
        ('in', 'pass', '2026-12-28', 'cash'),
      );
      expect('${body['clientRef']}', matches(r'^[A-Za-z0-9._:-]{8,100}$'));
    }
    expect(api.sent, hasLength(4));
  });

  testWidgets('a pass is never sold to nobody', (tester) async {
    final api = _Api();
    await _pump(tester, api);
    await _tap(tester, 'cash-add-in');
    await _tap(tester, 'cash-save');
    expect(api.sent, isEmpty);
    expect(find.text('Chagua member aliyenunua pass hii.'), findsOneWidget);
    // Other income belongs to nobody.
    await _tap(tester, 'cash-category-drinks');
    expect(find.byKey(const Key('cash-member-search')), findsNothing);
    await _type(tester, 'cash-amount', '2000');
    await _tap(tester, 'cash-save');
    expect(api.sent.single.$2.containsKey('member'), isFalse);
  });

  testWidgets('find a member by name, and change your mind', (tester) async {
    final api = _Api();
    await _pump(tester, api);
    await _tap(tester, 'cash-add-in');
    expect(find.byKey(const Key('cash-member-m5')), findsOneWidget);
    expect(find.byKey(const Key('cash-member-m6')), findsNothing);
    expect(find.text('Wengine 2. Tafuta ili uwaone.'), findsOneWidget);
    expect(find.textContaining('hadi 22 Jan'), findsWidgets);
    expect(find.textContaining('iliisha 5 Jan'), findsOneWidget);
    await _type(tester, 'cash-member-search', 'wa 7');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(api.searched.last, 'wa 7');
    await _tap(tester, 'cash-member-m7');
    expect(find.byKey(const Key('cash-member-search')), findsNothing);
    await _tap(tester, 'cash-member-chosen');
    await _type(tester, 'cash-member-search', 'hayupo');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hatujampata'), findsOneWidget);
  });

  testWidgets('someone new: their name and contact, then a link to send', (
    tester,
  ) async {
    final api = _Api()..inviteToken = 'tok1';
    await _pump(tester, api);
    await _tap(tester, 'cash-add-in');
    await _tap(tester, 'cash-member-new');
    await _tap(tester, 'cash-save');
    expect(api.sent, isEmpty, reason: 'no name and no contact yet');
    await _type(tester, 'cash-member-name', 'Juma Mpya');
    await _type(tester, 'cash-member-contact', '0712 345 678');
    await _tap(tester, 'cash-save');
    expect(api.sent.single.$2['member'], {
      'name': 'Juma Mpya',
      'phone': '0712 345 678',
    });
    expect(find.byKey(const Key('cash-invite-copy')), findsOneWidget);
    expect(find.textContaining('Juma Mpya afungue link'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ff-sheet-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cash-save')), findsNothing);
    expect(api.asked, hasLength(2), reason: 'the month is read again');
  });

  testWidgets('someone on FitFlex already: the owner says if it is them', (
    tester,
  ) async {
    final api = _Api()..onFitflex = 'N**** S*******';
    await _pump(tester, api);
    await _tap(tester, 'cash-add-in');
    await _tap(tester, 'cash-member-new');
    await _type(tester, 'cash-member-name', 'Neema');
    await _type(tester, 'cash-member-contact', '0712 345 678');
    await _tap(tester, 'cash-save');
    expect(find.textContaining('0712 345 678 ni ya N****'), findsOneWidget);
    await tester.tap(find.byKey(const Key('cash-on-fitflex-no')));
    await tester.pumpAndSettle();
    expect(api.sent, isEmpty);
    expect(_value(tester, 'cash-member-contact'), '0712 345 678');

    await _tap(tester, 'cash-save');
    await tester.tap(find.byKey(const Key('cash-on-fitflex-yes')));
    await tester.pumpAndSettle();
    expect(api.sent.single.$2['member'], {
      'name': 'Neema',
      'phone': '0712 345 678',
      'existing': true,
    });
    expect(api.sent.single.$2['clientRef'], isNotNull);
    expect(find.byKey(const Key('cash-save')), findsNothing);
  });

  testWidgets('a discount, a pass on no list, and a pass for two', (
    tester,
  ) async {
    final api = _Api();
    await _pump(tester, api);
    await _tap(tester, 'cash-add-in');
    await _tap(tester, 'cash-pass-p2');
    expect(find.textContaining('ya mtu zaidi ya mmoja'), findsOneWidget);
    await _tap(tester, 'cash-pass-monthly');
    await _type(tester, 'cash-amount', '140000');
    await _tap(tester, 'cash-pass-other');
    expect(_value(tester, 'cash-amount'), '');
    await _tap(tester, 'cash-member-new');
    await _type(tester, 'cash-member-name', 'Neema');
    await _type(tester, 'cash-member-contact', 'neema@example.com');
    await _tap(tester, 'cash-save');
    expect(api.sent, isEmpty, reason: 'no name and no price yet');
    await _type(tester, 'cash-pass-name', 'Pass ya wanafunzi');
    await _type(tester, 'cash-amount', '60000');
    await tester.tap(find.text('Wiki'));
    await _type(tester, 'cash-length', '105');
    await _tap(tester, 'cash-save');
    expect(api.sent, isEmpty, reason: 'at most 104 weeks');
    await _type(tester, 'cash-length', '3');
    await _tap(tester, 'cash-save');
    expect(api.sent.single.$2['pass'], {
      'kind': 'other',
      'name': 'Pass ya wanafunzi',
      'durationValue': 3,
      'durationUnit': 'weeks',
    });
    expect(api.sent.single.$2['member'], {
      'name': 'Neema',
      'email': 'neema@example.com',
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
    expect(find.byKey(const Key('cash-member-search')), findsNothing);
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
    expect(find.byKey(const Key('cash-member-search')), findsNothing);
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

  testWidgets('a sold pass keeps its pass, person and day; only what was paid '
      'changes, and removing it says what happens', (tester) async {
    final api = _Api()..membership = 'kept';
    await _pump(tester, api);
    await _tap(tester, 'cash-entry-e1');
    for (final key in [
      'cash-pass-daily',
      'cash-category-drinks',
      'cash-member-search',
      'cash-day',
    ]) {
      expect(find.byKey(Key(key)), findsNothing, reason: key);
    }
    expect(find.text('Asha Mfano, 25 Des'), findsOneWidget);
    expect(_value(tester, 'cash-amount'), '45000');
    await _type(tester, 'cash-amount', '30000');
    await _tap(tester, 'cash-history');
    expect(find.textContaining('ilikuwa TSh 60,000'), findsOneWidget);
    await _tap(tester, 'cash-save');
    expect(api.sent.single.$1, 'correct e1');
    expect(api.sent.single.$2['amountTzs'], 30000);
    expect(api.sent.single.$2.containsKey('member'), isFalse);
    await _tap(tester, 'cash-entry-e1');
    await _tap(tester, 'cash-remove');
    expect(find.textContaining('membership yake itarudi'), findsOneWidget);
    await _tap(tester, 'cash-remove-confirm');
    expect(api.sent.last.$1, 'remove e1');
    expect(find.textContaining('iangalie kwenye Members'), findsOneWidget);
  });

  testWidgets('another entry can become anything but a pass', (tester) async {
    final api = _Api();
    await _pump(tester, api);
    await _tap(tester, 'cash-entry-e2');
    await _tap(tester, 'cash-category-water');
    await _tap(tester, 'cash-save');
    expect(api.sent.single.$2['category'], 'water');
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
    await _tap(tester, 'cash-member-m1');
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
    await _tap(tester, 'cash-member-m1');
    for (final (code, text) in [
      ('plan_not_offered', 'haiuzi tena pass hii'),
      ('already_a_member', 'Mchague kwenye list'),
      ('already_invited', 'ana mwaliko wa gym yako'),
      ('member_suspended', 'imesimamishwa'),
    ]) {
      api.refuse = ApiException(409, {'error': code});
      await _tap(tester, 'cash-save');
      expect(find.textContaining(text), findsOneWidget, reason: code);
    }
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
      for (final u in cashMaxDuration.keys) 'unit.$u',
      for (final e in [
        'alreadyMember',
        'alreadyInvited',
        'suspended',
        'inProgress',
      ])
        'error.$e',
      for (final m in ['unknown', 'invited', 'lapsed']) 'member.$m',
      'passGone',
      'groupNote',
      'remove.saleBody',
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
