// Checking in with the payment QR a gym already has (PAYMENT_QR_CHECKIN):
// the switch above the camera, "Are you at this gym?", the QR we don't
// recognise, and the build flag.
// Contract: fitflex-functions docs/gym-payment-qr.md.

import 'dart:convert';
import 'dart:io';

import 'package:fitflexmobile/screens/member/member_scan_gym_page.dart';
import 'package:fitflexmobile/shared/check_in/payment_qr.dart';
import 'package:fitflexmobile/shared/components/components.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'support/recording_api.dart';

const _member = {'id': 'm1', 'userType': 'member'};
const _scan = 'POST /me/checkins/scan';

/// A made-up merchant; only its opening matters to the app.
const _payQr = '00020101021126made-up';
const _ffQr = 'fitflex:gym:gym_1:sig';
const _gym = {'id': 'gym_1', 'name': 'Gym ya Mfano', 'tier': 'standard'};

void main() {
  setUp(() => debugPaymentQrCheckinOverride = true);
  tearDown(() => debugPaymentQrCheckinOverride = null);

  /// A server that knows [_payQr] as gym_1.
  void knows(RecordingApi api) => api.onCall(_scan, (r) {
    final body = r.body as Map;
    if (body['preview'] == true) {
      return {
        'ok': true,
        'preview': true,
        'gym': {
          ..._gym,
          'location': 'Masaki',
          'coordinates': {'lat': -6.75, 'lng': 39.27},
        },
      };
    }
    return {
      'ok': true,
      'checkin': {'id': 'c1'},
      'gym': _gym,
    };
  });

  Future<PageHost> open(
    WidgetTester t,
    RecordingApi api, {
    ({double lat, double lng})? at,
    String lang = 'en',
    double textScale = 1,
  }) async {
    final host = await pumpPage(
      t,
      api,
      MemberScanGymPage(locate: () async => at),
      user: _member,
      lang: lang,
      textScale: textScale,
      settle: false,
    );
    await t.pump();
    return host;
  }

  Future<void> wait(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 400));
    }
  }

  Future<void> scan(WidgetTester t, String code) async {
    t.widget<MobileScanner>(find.byType(MobileScanner)).onDetect!(
      BarcodeCapture(barcodes: [Barcode(rawValue: code)]),
    );
    await wait(t);
  }

  Future<void> tap(WidgetTester t, String key) async {
    await t.tap(find.byKey(Key(key)));
    await wait(t);
  }

  String kind(WidgetTester t) =>
      t.widget<FFSegmented>(find.byKey(const Key('member-scan-kind'))).value;
  List<Object?> bodies(RecordingApi api) => [
    for (final r in api.where('POST', '/me/checkins/scan')) r.body,
  ];

  apiTest('the switch changes what the member is asked to scan', (
    t,
    api,
  ) async {
    final h = await open(t, api);
    expect(kind(t), 'fitflex');
    expect(find.text(h.tr('member.scanGymQrHint')), findsOneWidget);
    await t.tap(find.text('Payment QR'));
    await wait(t);
    expect(kind(t), 'payment');
    expect(find.text(h.tr('payQr.hint')), findsOneWidget);
  });

  apiTest('a payment QR asks first, and checks in only on yes', (t, api) async {
    knows(api);
    final h = await open(t, api);
    await scan(t, _payQr);
    expect(find.text('Are you at Gym ya Mfano?'), findsOneWidget);
    expect(find.textContaining('Masaki'), findsOneWidget);
    expect(find.textContaining(h.tr('payQr.confirm.body')), findsOneWidget);
    expect(bodies(api), [
      {'gymQr': _payQr, 'preview': true},
    ]);
    await tap(t, 'member-scan-gym-yes');
    expect(find.byKey(const Key('member-gym-checkin-ok')), findsOneWidget);
    expect(bodies(api).last, {'gymQr': _payQr, 'confirmGymId': 'gym_1'});
  });

  apiTest('no: nothing is recorded and the camera is back', (t, api) async {
    knows(api);
    await open(t, api);
    await scan(t, _payQr);
    await tap(t, 'member-scan-gym-no');
    expect(bodies(api), hasLength(1));
    expect(find.byType(MobileScanner), findsOneWidget);
    // Scanned under "FitFlex QR": the switch follows what was scanned.
    expect(kind(t), 'payment');
  });

  apiTest('a phone far from the gym is told how far; near it is not', (
    t,
    api,
  ) async {
    knows(api);
    await open(t, api, at: (lat: -6.79, lng: 39.27));
    await scan(t, _payQr);
    expect(find.textContaining('about 4.4 km away'), findsOneWidget);
    await tap(t, 'member-scan-gym-yes');
    expect(find.byKey(const Key('member-gym-checkin-ok')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await open(t, api, at: (lat: -6.752, lng: 39.271));
    await scan(t, _payQr);
    expect(find.textContaining('km away'), findsNothing);
    expect(find.textContaining('Nothing is paid'), findsOneWidget);
  });

  for (final (name, code) in [
    ('not linked', 'payment_qr_unknown'),
    ('a server without this', 'invalid_gym_qr'),
  ]) {
    apiTest('unknown payment QR ($name): offers the FitFlex QR', (
      t,
      api,
    ) async {
      api.onCall(
        _scan,
        (_) => RawResponse(404, jsonEncode({'ok': false, 'failure': code})),
      );
      await open(t, api);
      await scan(t, _payQr);
      expect(find.byKey(const Key('member-scan-unknown')), findsOneWidget);
      expect(find.byKey(const Key('member-gym-checkin-error')), findsNothing);
      await tap(t, 'member-scan-fitflex-instead');
      expect(find.byKey(const Key('member-scan-unknown')), findsNothing);
      expect(kind(t), 'fitflex');
    });
  }

  apiTest('under "Payment QR": any other code is unknown, sent nowhere', (
    t,
    api,
  ) async {
    await open(t, api);
    await t.tap(find.text('Payment QR'));
    await wait(t);
    await scan(t, 'https://example.test/menu');
    expect(find.byKey(const Key('member-scan-unknown')), findsOneWidget);
    expect(bodies(api), isEmpty);
  });

  apiTest('under "Payment QR": a FitFlex QR still checks in as always', (
    t,
    api,
  ) async {
    knows(api);
    await open(t, api);
    await t.tap(find.text('Payment QR'));
    await wait(t);
    await scan(t, _ffQr);
    expect(find.byKey(const Key('member-gym-checkin-ok')), findsOneWidget);
    expect(bodies(api), [
      {'gymQr': _ffQr},
    ]);
  });

  apiTest('a refusal keeps its own reason', (t, api) async {
    api.onCall(
      _scan,
      (_) => RawResponse(
        409,
        jsonEncode({'ok': false, 'failure': 'gym_closed', 'gym': _gym}),
      ),
    );
    final h = await open(t, api);
    await scan(t, _payQr);
    expect(find.textContaining(h.tr('error.reason.gymClosed')), findsOneWidget);
    expect(find.byKey(const Key('member-scan-unknown')), findsNothing);
  });

  apiTest('switched off: no switch, and a payment QR goes the old way', (
    t,
    api,
  ) async {
    debugPaymentQrCheckinOverride = false;
    api.onCall(
      _scan,
      (_) => RawResponse(
        400,
        jsonEncode({'ok': false, 'failure': 'invalid_gym_qr'}),
      ),
    );
    final h = await open(t, api);
    expect(find.byKey(const Key('member-scan-kind')), findsNothing);
    await scan(t, _payQr);
    expect(
      find.textContaining(h.tr('error.reason.invalidGymQr')),
      findsOneWidget,
    );
    expect(bodies(api), [
      {'gymQr': _payQr},
    ]);
  });

  for (final lang in ['en', 'sw']) {
    apiTest('fits a small phone at large text ($lang)', (t, api) async {
      knows(api);
      await open(t, api, lang: lang, textScale: 2, at: (lat: -7, lng: 39.27));
      expect(t.takeException(), isNull);
      await scan(t, _payQr);
      expect(t.takeException(), isNull);
      expect(find.byKey(const Key('member-scan-gym-yes')), findsOneWidget);
    });
  }

  test('what counts as a payment QR and as a FitFlex QR', () {
    expect(isPaymentQrPayload(' $_payQr'), isTrue);
    expect(isPaymentQrPayload(_ffQr), isFalse);
    expect(isFitFlexGymQrPayload(_ffQr), isTrue);
    expect(
      isFitFlexGymQrPayload(
        'https://portal.test/g/?q=${Uri.encodeComponent(_ffQr)}',
      ),
      isTrue,
    );
    for (final no in ['', _payQr, 'https://example.test/?q=x', '::not a uri']) {
      expect(isFitFlexGymQrPayload(no), isFalse, reason: no);
    }
  });

  test('every text is there in both languages', () {
    for (final k in [
      'payQr.kind.fitflex',
      'payQr.kind.payment',
      'payQr.hint',
      'payQr.confirm.title',
      'payQr.confirm.body',
      'payQr.confirm.far',
      'payQr.confirm.yes',
      'payQr.confirm.no',
      'payQr.unknown.title',
      'payQr.unknown.body',
      'payQr.unknown.scanFitflex',
    ]) {
      expect(FFLocale.textOf('en', k), isNotNull, reason: k);
      expect(FFLocale.textOf('sw', k), isNotNull, reason: k);
      expect(FFLocale.textOf('sw', k), isNot(FFLocale.textOf('en', k)));
    }
  });

  test('on for Android testers, off in the Play release', () {
    String read(String f) => File('.github/workflows/$f').readAsStringSync();
    for (final (f, v, on) in [
      ('distribute-android.yml', 'TESTERS', true),
      ('release-play-store.yml', 'PLAY', false),
    ]) {
      expect(
        read(f),
        allOf(
          contains(
            "PAYMENT_QR_CHECKIN: \${{ vars.${v}_PAYMENT_QR_CHECKIN || '$on' }}\n",
          ),
          contains('--dart-define=PAYMENT_QR_CHECKIN="\$PAYMENT_QR_CHECKIN"'),
        ),
      );
    }
    for (final f in ['deploy-web.yml', 'ios-testflight.yml']) {
      expect(read(f), isNot(contains('PAYMENT_QR_CHECKIN')), reason: f);
    }
  });
}
