// Shop orders collected at a gym (GYM_PARCELS, off by default): the gym's
// Parcels page, the buyer's code and the seller's note. On a fake API.

import 'dart:io';

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/screens/owner/parcels/owner_parcels_page.dart';
import 'package:fitflexmobile/screens/vendor/orders/vendor_order_card.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/design_tokens.dart';
import 'package:fitflexmobile/shared/gym_parcels/gym_parcels.dart';
import 'package:fitflexmobile/shared/gym_parcels/gym_parcels_flag.dart';
import 'package:fitflexmobile/shared/gym_parcels/order_pickup_info.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/inbox/inbox_controller.dart';
import 'package:fitflexmobile/shared/shop_checkout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

const _at = '2027-01-02T07:30:00.000Z';
Map<String, dynamic> _parcel(
  String id,
  String status, [
  Map<String, dynamic> over = const {},
]) => {
  'id': id,
  'orderRef': '09CE31',
  'status': status,
  'memberName': 'Neema S.',
  'sellerName': 'Dar Fitness Gear',
  'items': [
    {'name': 'Whey protein 1 kg', 'variant': 'Vanilla', 'qty': 1},
    {'name': 'Shaker', 'variant': null, 'qty': 2},
  ],
  if (status == 'expected') 'stage': 'on_the_way',
  if (status != 'expected') ...{'receivedAt': _at, 'receivedBy': 'Rehema'},
  ...over,
};

class _Api extends ApiClient {
  bool accepts = true;
  bool canChange = true;
  List<Map<String, dynamic>> here = [_parcel('p1', 'at_gym')];
  List<Map<String, dynamic>> coming = [_parcel('p2', 'expected')];
  List<Map<String, dynamic>> collected = [
    _parcel('p3', 'collected', {
      'collectedAt': _at,
      'handedBy': 'Rehema',
      'proof': 'phone',
      'noCodeReason': 'phone_off',
    }),
  ];
  final sent = <(String, Map<String, dynamic>)>[];
  ApiException? refuse;
  int stillComing = 0;

  void _send(String what, Map<String, dynamic> body) {
    sent.add((what, body));
    if (refuse case final e?) throw e;
  }

  @override
  Future<ParcelDesk> gymParcels(String gymId) async => ParcelDesk.fromJson({
    'gym': {'id': gymId, 'name': 'Gym ya Mfano'},
    'accepts': accepts,
    'canChange': canChange,
    'atGym': here,
    'coming': coming,
    'collected': collected,
  });

  @override
  Future<void> gymParcelsAccept(String gymId, bool accepts) async {
    _send('accept', {'accepts': accepts});
    this.accepts = accepts;
  }

  @override
  Future<void> gymParcelReceive(String gymId, String parcelId) async {
    _send('receive', {'parcelId': parcelId});
    coming = [];
    here = [...here, _parcel(parcelId, 'at_gym')];
  }

  @override
  Future<ParcelMatch> gymParcelCheck(
    String gymId,
    Map<String, String> proof,
  ) async {
    _send('check', proof);
    return ParcelMatch.fromJson({
      'proof': proof.containsKey('code') ? 'code' : 'phone',
      'orderRef': '09CE31',
      'memberName': 'Neema S.',
      'parcels': here,
      'stillComing': stillComing,
    });
  }

  @override
  Future<void> gymParcelHandOver(
    String gymId,
    Map<String, dynamic> body,
  ) async {
    _send('give', body);
    here = [];
  }

  @override
  Future<void> gymParcelProblem(
    String gymId,
    Map<String, dynamic> body,
  ) async => _send('problem', body);
}

Future<void> _show(
  WidgetTester tester,
  ApiClient api,
  Widget home, {
  String lang = 'sw',
  double scale = 1,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    AppScope(
      api: api,
      auth: AuthState(api),
      child: FFLocaleScope(
        notifier: FFLocale()..set(Locale(lang)),
        child: MaterialApp(
          theme: buildTheme(),
          locale: Locale(lang),
          supportedLocales: const [Locale('en'), Locale('sw')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: home,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _desk(
  WidgetTester tester,
  _Api api, {
  String lang = 'en',
  double scale = 1,
}) => _show(
  tester,
  api,
  OwnerParcelsPage(key: UniqueKey(), gymId: 'g1'),
  lang: lang,
  scale: scale,
);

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

Finder _in(String key, String text) => find.descendant(
  of: find.byKey(Key(key)),
  matching: find.textContaining(text),
);

void main() {
  tearDown(() => debugGymParcelsOverride = null);

  testWidgets('the code: whose it is, what is in it, handed over', (
    tester,
  ) async {
    final api = _Api();
    await _desk(tester, api);
    expect(find.text('Gym ya Mfano'), findsOneWidget);
    await _type(tester, 'parcels-code', '482');
    await _tap(tester, 'parcels-check');
    expect(_in('parcels-error', '6 digits'), findsOneWidget);
    expect(api.sent, isEmpty);
    await _type(tester, 'parcels-code', '482 913');
    await _tap(tester, 'parcels-check');
    expect(find.text('This is Neema S.’s parcel'), findsOneWidget);
    expect(find.text('2 × Shaker'), findsWidgets);
    await _tap(tester, 'parcels-give');
    expect(
      _in('parcels-notice', 'Done. Neema S. has the parcel.'),
      findsOneWidget,
    );
    expect(api.sent.map((s) => s.$1), ['check', 'give']);
    expect(api.sent.last.$2, {
      'parcelIds': ['p1'],
      'collector': 'self',
      'code': '482913',
    });
    expect(find.byKey(const Key('parcels-none-here')), findsOneWidget);
  });

  testWidgets('someone else: with the code, and their name', (tester) async {
    final api = _Api()..stillComing = 1;
    await _desk(tester, api);
    await _type(tester, 'parcels-code', '482913');
    await _tap(tester, 'parcels-check');
    expect(find.textContaining('has not arrived yet'), findsOneWidget);
    await _tap(tester, 'parcels-other');
    await _tap(tester, 'parcels-give');
    expect(_in('parcels-error', 'name of the person'), findsOneWidget);
    await _type(tester, 'parcels-other-name', 'Juma Omari');
    await _tap(tester, 'parcels-give');
    expect(api.sent.last.$2, {
      'parcelIds': ['p1'],
      'collector': 'other',
      'collectorName': 'Juma Omari',
      'code': '482913',
    });
  });

  testWidgets('no phone: order number, number and a reason; only the member', (
    tester,
  ) async {
    final api = _Api();
    await _desk(tester, api);
    await _tap(tester, 'parcels-no-phone');
    await _type(tester, 'parcels-ref', '09CE31');
    await _type(tester, 'parcels-phone', '0712000111');
    await _tap(tester, 'parcels-check');
    expect(_in('parcels-error', 'why there is no code'), findsOneWidget);
    await _tap(tester, 'parcels-reason');
    await tester.tap(find.text('The phone is off').last);
    await tester.pumpAndSettle();
    await _tap(tester, 'parcels-check');
    expect(find.byKey(const Key('parcels-phone-only')), findsOneWidget);
    expect(find.byKey(const Key('parcels-other')), findsNothing);
    await _tap(tester, 'parcels-give');
    expect(api.sent.last.$2, {
      'parcelIds': ['p1'],
      'collector': 'self',
      'noCodeReason': 'phone_off',
      'orderRef': '09CE31',
      'phone': '0712000111',
    });
  });

  testWidgets('a problem: nothing is handed over, the seller is told', (
    tester,
  ) async {
    final api = _Api();
    await _desk(tester, api);
    await _type(tester, 'parcels-code', '482913');
    await _tap(tester, 'parcels-check');
    await _tap(tester, 'parcels-wrong');
    await _tap(tester, 'parcels-problem-other');
    await _tap(tester, 'parcels-report');
    expect(api.sent.map((s) => s.$1), ['check']);
    await _tap(tester, 'parcels-problem-damaged');
    await _type(tester, 'parcels-note', 'Kopo limepasuka');
    await _tap(tester, 'parcels-report');
    expect(api.sent.last.$1, 'problem');
    expect(api.sent.last.$2, {
      'parcelId': 'p1',
      'reason': 'damaged',
      'note': 'Kopo limepasuka',
    });
    expect(_in('parcels-notice', 'The seller has been told'), findsOneWidget);
  });

  testWidgets('taken in, and what was handed over without a code', (
    tester,
  ) async {
    final api = _Api()
      ..here = [
        _parcel('p9', 'at_gym', {'handOver': false}),
      ];
    await _desk(tester, api);
    expect(find.byKey(const Key('parcel-back-p9')), findsOneWidget);
    await tester.tap(find.text('Coming (1)'));
    await tester.pumpAndSettle();
    expect(_in('parcel-p2', 'On the way'), findsOneWidget);
    await _tap(tester, 'parcel-receive-p2');
    expect(api.sent.single.$1, 'receive');
    expect(api.sent.single.$2, {'parcelId': 'p2'});
    expect(_in('parcels-notice', 'sent their code'), findsOneWidget);
    await tester.tap(find.text('Collected'));
    await tester.pumpAndSettle();
    expect(_in('parcel-p3', 'No code: The phone is off'), findsOneWidget);
  });

  testWidgets('the owner turns it on; staff read that it is off', (
    tester,
  ) async {
    final api = _Api()
      ..accepts = false
      ..here = []
      ..coming = []
      ..collected = [];
    await _desk(tester, api);
    expect(find.byKey(const Key('parcels-check')), findsNothing);
    await _tap(tester, 'parcels-accept');
    expect(api.sent.single.$1, 'accept');
    expect(api.sent.single.$2, {'accepts': true});
    expect(find.byKey(const Key('parcels-none-here')), findsOneWidget);
    api
      ..accepts = false
      ..canChange = false;
    await _desk(tester, api);
    expect(find.byKey(const Key('parcels-accept')), findsNothing);
    expect(find.byKey(const Key('parcels-off')), findsOneWidget);
  });

  testWidgets('refusals say what to do', (tester) async {
    final api = _Api()
      ..refuse = ApiException(429, {
        'error': 'too_many_tries',
        'retryAfterSeconds': 540,
      });
    await _desk(tester, api);
    await _type(tester, 'parcels-code', '111111');
    await _tap(tester, 'parcels-check');
    expect(_in('parcels-error', 'Try again in 9 min'), findsOneWidget);
    api.refuse = ApiException(404, {'error': 'wrong_code'});
    await _tap(tester, 'parcels-check');
    expect(_in('parcels-error', 'No parcel here has that code'), findsOne);
  });

  testWidgets('Swahili, and large text, fit the screen', (tester) async {
    for (final scale in [1.0, 2.0]) {
      await _desk(tester, _Api(), lang: 'sw', scale: scale);
      expect(tester.takeException(), isNull);
      await _type(tester, 'parcels-code', '482913');
      await _tap(tester, 'parcels-check');
      expect(find.text('Hii ni parcel ya Neema S.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the buyer sees the code only when the server sends one', (
    tester,
  ) async {
    Map<String, dynamic> order(Object? pickup) => {
      'id': 'ord_x09ce31',
      'status': 'ready_for_pickup',
      'pickup': ?pickup,
    };
    Map<String, dynamic> pickup(String? code) => {
      'gym': {'id': 'g1', 'name': 'Gym ya Mfano', 'location': 'Masaki'},
      'code': code,
      'parcels': [
        {
          'items': [
            {'name': 'Whey', 'qty': 1},
          ],
          'status': code == null ? 'collected' : 'at_gym',
          'collectorName': code == null ? 'Juma Omari' : null,
        },
        {
          'items': [
            {'name': 'Shaker', 'qty': 2},
          ],
          'status': 'expected',
        },
      ],
    };
    Future<void> show(Object? p) => _show(
      tester,
      _Api(),
      Scaffold(body: OrderPickupInfo(order: order(p))),
      lang: 'en',
    );
    await show(pickup('482913'));
    expect(find.text('482 913'), findsOneWidget);
    expect(find.text('Collect at Gym ya Mfano, Masaki'), findsOneWidget);
    expect(find.textContaining('Order 09CE31'), findsOneWidget);
    expect(find.text('2 × Shaker: not at the gym yet'), findsOneWidget);
    await show(pickup(null));
    expect(find.byKey(const Key('order-code-ord_x09ce31')), findsNothing);
    expect(find.text('Collected by Juma Omari'), findsOneWidget);
    await show(null);
    expect(find.byKey(const Key('order-pickup-ord_x09ce31')), findsNothing);
  });

  testWidgets('the seller is told that the gym confirms', (tester) async {
    Map<String, dynamic> order(bool confirms) => {
      'id': 'ord_1',
      'status': 'dispatched',
      'paymentStatus': 'paid',
      'deliveryMethod': 'gym_pickup',
      'nextStatuses': confirms ? <String>[] : ['ready_for_pickup'],
      if (confirms) 'gymConfirms': true,
      'items': <Object>[],
    };
    for (final confirms in [true, false]) {
      await _show(
        tester,
        _Api(),
        Scaffold(body: VendorOrderCard(order: order(confirms))),
      );
      expect(
        find.byKey(const Key('vendor-order-gym-confirms-ord_1')),
        confirms ? findsOneWidget : findsNothing,
      );
      expect(
        vendorNextOrderStatus(order(confirms)),
        confirms ? isNull : 'ready_for_pickup',
      );
    }
  });

  test('notices lead to the page only in a build that has it', () {
    String? to(String side, String type, {String? gymId = 'g1'}) =>
        partnerRouteFor(side: side, type: type, gymId: gymId);
    expect(to('gym', 'gym_parcel_on_the_way'), isNull);
    debugGymParcelsOverride = true;
    expect(to('gym', 'gym_parcel_on_the_way'), '/owner/gyms/g1/parcels');
    expect(to('gym', 'gym_parcel_on_the_way', gymId: '../x'), isNull);
    expect(to('vendor', 'vendor_parcel_problem'), '/vendor/home?open=orders');
  });

  test('a gym that holds no parcels is said plainly at checkout', () {
    final e = ApiException(409, {'error': 'gym_no_parcels'});
    expect(shopCheckoutErrorKey(e), 'shop.errGymNoParcels');
    for (final lang in ['en', 'sw']) {
      expect(FFLocale.textOf(lang, 'shop.errGymNoParcels'), isNotNull);
    }
  });

  test('every text is there in both languages, with the same names in it', () {
    final used = <String>{
      for (final r in parcelNoCodeReasons) 'reason.$r',
      for (final p in parcelProblems) 'problem.$p',
      for (final t in ['here', 'coming', 'collected']) ...[
        'tab.$t',
        'none.$t',
        'buyer.$t',
      ],
      for (final e in [
        'code',
        'phone',
        'orderRef',
        'collectorName',
        'reason',
        'problem',
        'wrong_code',
        'no_match',
        'use_order_number',
        'too_many_tries',
        'order_cancelled',
        'parcel_not_found',
        'parcel_not_here',
        'seller_not_accepted',
        'code_needed_for_other',
        'feature_disabled',
      ])
        'err.$e',
      'tile',
      'vendor.confirms',
      'hand.haveCode',
      'match.self',
      'preparing',
    };
    for (final f in [
      'lib/screens/owner/parcels/owner_parcels_page.dart',
      'lib/shared/gym_parcels/order_pickup_info.dart',
    ]) {
      for (final m in RegExp(
        r"parcelText\(\s*context,\s*'([\w.]+)'",
      ).allMatches(File(f).readAsStringSync())) {
        used.add(m[1]!);
      }
    }
    expect(used.length, greaterThan(70));
    List<String?> names(String? text) =>
        [for (final m in RegExp(r'\{\w+\}').allMatches(text!)) m[0]]
          ..sort((a, b) => a!.compareTo(b!));
    for (final k in used) {
      final en = FFLocale.textOf('en', 'parcels.$k');
      final sw = FFLocale.textOf('sw', 'parcels.$k');
      expect(en, isNotNull, reason: 'en $k');
      expect(sw, isNotNull, reason: 'sw $k');
      expect(names(sw), names(en), reason: k);
      expect(sw, isNot(contains('[SW')), reason: k);
    }
  });

  test('off unless a repository variable turns it on', () {
    expect(gymParcelsEnabled, isFalse);
    String read(String f) => File('.github/workflows/$f').readAsStringSync();
    for (final (f, v) in [
      ('distribute-android.yml', 'TESTERS'),
      ('release-play-store.yml', 'PLAY'),
    ]) {
      expect(
        read(f),
        allOf(
          contains("GYM_PARCELS: \${{ vars.${v}_GYM_PARCELS || 'false' }}\n"),
          contains('--dart-define=GYM_PARCELS="\$GYM_PARCELS"'),
        ),
      );
    }
    for (final f in ['deploy-web.yml', 'ios-testflight.yml']) {
      expect(read(f), isNot(contains('GYM_PARCELS')), reason: f);
    }
  });
}
