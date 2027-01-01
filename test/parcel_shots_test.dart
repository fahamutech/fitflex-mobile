// ignore_for_file: unused_import, unused_element
// Shop orders collected at a gym (GYM_PARCELS, off by default): the gym's
// Parcels page, the buyer's code and the seller's note. On a fake API.

import 'dart:convert';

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
import 'package:flutter/services.dart';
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
  tester.view.physicalSize = const Size(390 * 3, 860 * 3);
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
          debugShowCheckedModeBanner: false,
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

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('shots/$name.png'),
  );
}

void main() {
  setUpAll(() async {
    final m =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final f in m.cast<Map<String, dynamic>>()) {
      final l = FontLoader(f['family'] as String);
      for (final a in (f['fonts'] as List).cast<Map<String, dynamic>>()) {
        l.addFont(rootBundle.load(a['asset'] as String));
      }
      await l.load();
    }
  });
  testWidgets('shots', (tester) async {
    final api = _Api()..here = [];
    await _desk(tester, api, lang: 'sw');
    await tester.tap(find.textContaining('Zinakuja'));
    await _shot(tester, '1-zinakuja');
    await _tap(tester, 'parcel-receive-p2');
    await tester.tap(find.textContaining('Zipo gym'));
    await tester.pumpAndSettle();
    await _type(tester, 'parcels-code', '482 913');
    FocusManager.instance.primaryFocus?.unfocus();
    await _shot(tester, '2-code');
    await _tap(tester, 'parcels-check');
    await tester.drag(find.byType(ListView), const Offset(0, 900));
    await tester.drag(find.byType(ListView), const Offset(0, -150));
    await _shot(tester, '3-angalieni');
  });
  testWidgets('no phone', (tester) async {
    await _desk(tester, _Api(), lang: 'sw');
    await _tap(tester, 'parcels-no-phone');
    await _shot(tester, '4-hana-simu');
  });
  testWidgets('buyer', (tester) async {
    await _show(
      tester,
      _Api(),
      Scaffold(
        appBar: AppBar(title: const Text('Oda zangu')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: OrderPickupInfo(
                order: const {
                  'id': 'ord_x09ce31',
                  'status': 'ready_for_pickup',
                  'pickup': {
                    'gym': {
                      'id': 'g1',
                      'name': 'Mfano Gym',
                      'location': 'Masaki',
                    },
                    'code': '482913',
                    'parcels': [
                      {
                        'items': [
                          {'name': 'Whey', 'qty': 1},
                        ],
                        'status': 'at_gym',
                      },
                    ],
                  },
                },
              ),
            ),
          ),
        ),
      ),
    );
    await _shot(tester, '5-member');
  });
}
