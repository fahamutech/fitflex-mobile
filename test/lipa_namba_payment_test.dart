// Paying FitFlex's Lipa Namba by hand (server switch LIPA_NAMBA_PAYMENTS):
// the number, name and QR, then ONE proof: the SMS, a receipt or the
// transaction ID. Nothing here ever says "paid": staff approve.
// Contract: fitflex-functions docs/lipa-namba-payments.md. All made up.

import 'package:fitflexmobile/screens/member/member_payment_page.dart';
import 'package:fitflexmobile/screens/member/member_shell.dart';
import 'package:fitflexmobile/screens/member/widgets/lipa_namba_pay.dart';
import 'package:fitflexmobile/screens/member/widgets/mobile_money_pay.dart';
import 'package:fitflexmobile/shared/models.dart';
import 'package:fitflexmobile/shared/rest_log.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/recording_api.dart';

const _member = {'id': 'm1', 'userType': 'member'};
const _sms =
    'QGH7XK2L9P Imethibitishwa. TSh 120,000.00 imelipwa kwa FITFLEX MFANO.';
const _block = {
  'number': '5123456',
  'accountName': 'FITFLEX MFANO',
  'network': 'M-Pesa',
  'qr': '000201-made-up-qr',
  'proofs': ['sms', 'receipt', 'transaction_id'],
  'products': ['FITFLEX_PASS', 'GYM_SUBSCRIPTION'],
};
const _options = {'enabled': false, 'lipaNamba': _block};
final _lipa = LipaNamba.from(_options, MomoProduct.fitflexPass)!;

Finder _key(String k) => find.byKey(Key(k));

Map<String, dynamic> _answer(
  String kind, {
  String? reference,
  num? amount,
  bool? matches,
}) => {
  'paymentRequest': {'id': 'p1', 'status': 'pending', 'proofKind': kind},
  'found': {
    'reference': reference,
    'amountTzs': amount,
    'amountMatches': matches,
  },
};

PaymentRequest _request({
  String? proofKind,
  String? memberReference,
  String productType = 'FITFLEX_PASS',
}) => PaymentRequest.fromJson({
  'id': 'p1',
  'tier': 'pro',
  'productType': productType,
  'amountTzs': 120000,
  'status': 'pending',
  'proofKind': ?proofKind,
  'memberReference': ?memberReference,
});

Future<PageHost> _open(
  WidgetTester t,
  RecordingApi api, {
  String lang = 'en',
  Size size = const Size(360, 1500),
  double textScale = 1,
  PaymentRequest? sent,
}) => pumpPage(
  t,
  api,
  LipaNambaPage(
    lipa: _lipa,
    paymentRequestId: 'p1',
    amountTzs: 120000,
    sent: sent,
  ),
  user: _member,
  lang: lang,
  size: size,
  textScale: textScale,
);

/// What the phone's clipboard holds; the last thing the app copied.
String? _clipboard;
void _mockClipboard(WidgetTester t, String? text) {
  _clipboard = text;
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        _clipboard = (call.arguments as Map)['text'] as String?;
      }
      if (call.method == 'Clipboard.getData') {
        return _clipboard == null ? null : {'text': _clipboard};
      }
      return null;
    },
  );
  addTearDown(
    () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
}

const _proof = '/me/payments/p1/proof';

void main() {
  group('what the server offers', () {
    LipaNamba? from(Map<String, dynamic>? o, {String role = 'member'}) =>
        LipaNamba.from(o, MomoProduct.fitflexPass, role: role);

    test('only a member, only the listed products, only when complete', () {
      expect(from(_options)?.number, '5123456');
      expect(from(_options)?.proofs.first, PaymentProofKind.sms);
      expect(from(_options, role: 'trainer'), isNull);
      expect(from(null), isNull);
      expect(from({'enabled': true}), isNull);
      expect(LipaNamba.from(_options, MomoProduct.shopOrder), isNull);
      expect(LipaNamba.from(_options, null), isNull);
      for (final k in ['number', 'accountName', 'proofs', 'products']) {
        expect(
          from({
            'lipaNamba': {..._block}..remove(k),
          }),
          isNull,
          reason: k,
        );
      }
    });
  });

  test('what was sent is never printed, in a debug build either', () {
    final line = redactBody(
      '{"kind":"sms","text":"$_sms","found":{"reference":"QGH7XK2L9P"}}',
      path: _proof,
    );
    expect(line, contains('"kind":"sms"'));
    expect(line, isNot(contains('QGH7XK2L9P')));
  });

  apiTest('the number can be copied; the name and the QR are shown', (
    t,
    api,
  ) async {
    _mockClipboard(t, null);
    final host = await _open(t, api);
    expect(find.text('5123456'), findsOneWidget);
    expect(find.text('FITFLEX MFANO'), findsOneWidget);
    expect(_key('lipa-qr'), findsOneWidget);
    expect(find.textContaining('120,000'), findsOneWidget);
    await tapVisible(t, _key('lipa-copy'));
    expect(_clipboard, '5123456');
    expect(host.snack(host.tr('lipa.copied')), findsOneWidget);
  });

  apiTest('the SMS is pasted and sent as it came', (t, api) async {
    _mockClipboard(t, '  $_sms\n');
    api.on(
      'POST $_proof',
      _answer('sms', reference: 'QGH7XK2L9P', amount: 120000, matches: true),
    );
    final host = await _open(t, api);
    await tapVisible(t, _key('lipa-paste'));
    await tapVisible(t, _key('lipa-send'));
    expect(api.only('POST', _proof).body, {'kind': 'sms', 'text': _sms});
    expect(_key('lipa-sent'), findsOneWidget);
    expect(find.text('QGH7XK2L9P'), findsOneWidget);
    expect(_key('lipa-amount-differs'), findsNothing);
    expect(find.text(host.tr('lipa.sentBody')), findsOneWidget);
  });

  apiTest('an SMS with another amount is taken, and says so', (t, api) async {
    api.on(
      'POST $_proof',
      _answer('sms', reference: 'QGH7XK2L9P', amount: 50000, matches: false),
    );
    await _open(t, api);
    await typeInto(t, _key('lipa-sms'), 'QGH7XK2L9P TSh 50,000 imelipwa');
    await tapVisible(t, _key('lipa-send'));
    expect(_key('lipa-amount-differs'), findsOneWidget);
    expect(find.textContaining('50,000'), findsOneWidget);
  });

  apiTest('nothing to paste, nothing written: says so and sends nothing', (
    t,
    api,
  ) async {
    _mockClipboard(t, null);
    final host = await _open(t, api);
    await tapVisible(t, _key('lipa-paste'));
    expect(find.text(host.tr('lipa.err.nothingToPaste')), findsOneWidget);
    await tapVisible(t, _key('lipa-send'));
    expect(find.text(host.tr('lipa.err.smsRequired')), findsOneWidget);
    await tapVisible(t, _key('lipa-proof-receipt'));
    await tapVisible(t, _key('lipa-send'));
    expect(find.text(host.tr('lipa.err.receiptRequired')), findsOneWidget);
    await tapVisible(t, _key('lipa-proof-transaction_id'));
    await tapVisible(t, _key('lipa-send'));
    expect(find.text(host.tr('lipa.err.idRequired')), findsOneWidget);
    expect(api.sent('POST', _proof), isFalse);
  });

  apiTest('a receipt is picked and uploaded', (t, api) async {
    final asked = <bool>[];
    pickPaymentReceipt = ({required bool pdf}) async {
      asked.add(pdf);
      return PickedReceipt(Uint8List.fromList([1, 2, 3]), 'receipt.pdf');
    };
    addTearDown(resetPaymentReceiptPicker);
    api.on('POST $_proof/receipt', _answer('receipt'));
    await _open(t, api);
    await tapVisible(t, _key('lipa-proof-receipt'));
    await tapVisible(t, _key('lipa-receipt-photo'));
    await tapVisible(t, _key('lipa-receipt-pdf'));
    expect(asked, [false, true]);
    expect(find.text('receipt.pdf'), findsOneWidget);
    await tapVisible(t, _key('lipa-send'));
    final body = api.only('POST', '$_proof/receipt').body as Map;
    expect(body['multipart'], isTrue);
    expect(_key('lipa-sent'), findsOneWidget);
    expect(_key('lipa-found-id'), findsNothing);
  });

  apiTest('the transaction ID can still be typed', (t, api) async {
    api.on(
      'POST $_proof',
      _answer('transaction_id', reference: 'QGH7XK2L9P'),
    );
    await _open(t, api);
    await tapVisible(t, _key('lipa-proof-transaction_id'));
    await typeInto(t, _key('lipa-id'), 'qgh7xk2l9p');
    await tapVisible(t, _key('lipa-send'));
    expect(api.only('POST', _proof).body, {
      'kind': 'transaction_id',
      'transactionId': 'qgh7xk2l9p',
    });
    expect(find.text('QGH7XK2L9P'), findsOneWidget);
  });

  apiTest('a refusal keeps what was pasted and explains it', (t, api) async {
    final host = await _open(t, api);
    await typeInto(t, _key('lipa-sms'), _sms);
    for (final (code, status, key) in const [
      ('sms_not_recognised', 400, 'lipa.err.smsUnknown'),
      ('payment_proof_used', 409, 'lipa.err.used'),
      ('payment_already_verified', 409, 'lipa.err.checked'),
      ('too_many_attempts', 429, 'lipa.err.tooMany'),
      ('feature_disabled', 404, 'lipa.err.off'),
    ]) {
      api.fail('POST $_proof', status, {'error': code});
      await tapVisible(t, _key('lipa-send'));
      expect(find.text(host.tr(key)), findsOneWidget, reason: code);
      expect(find.text(_sms), findsOneWidget);
    }
  });

  apiTest('what was sent can be replaced, or kept', (t, api) async {
    final host = await _open(
      t,
      api,
      sent: _request(proofKind: 'sms', memberReference: 'QGH7XK2L9P'),
    );
    expect(_key('lipa-sent'), findsOneWidget);
    expect(find.text('QGH7XK2L9P'), findsOneWidget);
    await tapVisible(t, _key('lipa-replace'));
    expect(_key('lipa-send'), findsOneWidget);
    await tapVisible(t, _key('lipa-keep'));
    expect(find.text(host.tr('lipa.sentTitle')), findsOneWidget);
    expect(api.requests, isEmpty);
  });

  for (final lang in ['en', 'sw']) {
    apiTest('fits a small phone with large text ($lang)', (t, api) async {
      await _open(
        t,
        api,
        lang: lang,
        size: const Size(320, 568),
        textScale: 2,
      );
      for (final kind in ['receipt', 'transaction_id', 'sms']) {
        await t.scrollUntilVisible(
          _key('lipa-proof-$kind'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tapVisible(t, _key('lipa-proof-$kind'));
        expect(t.takeException(), isNull, reason: kind);
      }
    });
  }

  group('where it is offered', () {
    Future<void> frames(WidgetTester t) async {
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    MemberData data() => MemberData()
      ..selectedTier = 'pro'
      ..passes = [PassTier(id: 'pro', price: 120000, visitCap: 12)]
      ..me = MemberMeResponse.fromJson({
        'user': {'id': 'm1', 'displayName': 'Amina'},
      });

    apiTest('buying a pass opens the Lipa Namba page, also with AzamPay on', (
      t,
      api,
    ) async {
      api.on('GET /payments/options', {..._options, 'enabled': true});
      api.on('POST /me/subscribe', {
        'subscription': {'id': 's1'},
        'paymentRequest': {'id': 'p1', 'amountTzs': 120000},
      });
      final host = await pumpPage(
        t,
        api,
        MemberDataScope(data: data(), child: const MemberPaymentPage()),
        user: _member,
        size: const Size(400, 1600),
      );
      expect(find.text(host.tr('lipa.pageBody')), findsOneWidget);
      expect(buttonLabelled(host.tr('momo.payNow')), findsNothing);
      expect(buttonLabelled(host.tr('lipa.pay')), findsOneWidget);
      await t.ensureVisible(_key('payment-submit'));
      await t.tap(_key('payment-submit'));
      await frames(t);
      expect(_key('lipa-pay-card'), findsOneWidget);
      expect(_key('momo-wallet-Mpesa'), findsNothing);
    });

    Future<PageHost> pending(
      WidgetTester t,
      RecordingApi api,
      PaymentRequest request,
      Map<String, dynamic> options, {
      VoidCallback? onPaid,
    }) {
      api.on('GET /payments/options', options);
      return pumpPage(
        t,
        api,
        ListView(
          children: [PayNowButton(request: request, onPaid: onPaid)],
        ),
        user: _member,
        size: const Size(400, 1500),
      );
    }

    apiTest('a payment left unfinished opens it again, then refreshes', (
      t,
      api,
    ) async {
      var refreshed = 0;
      api.on('POST $_proof', _answer('sms', reference: 'QGH7XK2L9P'));
      await pending(
        t,
        api,
        _request(),
        _options,
        onPaid: () => refreshed++,
      );
      await tapVisible(t, _key('lipa-namba-p1'));
      await typeInto(t, _key('lipa-sms'), _sms);
      await tapVisible(t, _key('lipa-send'));
      await tapVisible(t, _key('lipa-done'));
      expect(_key('lipa-sent'), findsNothing);
      expect(refreshed, 1);
    });

    apiTest('after a proof: see what was sent, never pay again', (
      t,
      api,
    ) async {
      final host = await pending(
        t,
        api,
        _request(proofKind: 'receipt'),
        _options,
      );
      expect(buttonLabelled(host.tr('lipa.seeSent')), findsOneWidget);
      await tapVisible(t, _key('lipa-namba-p1'));
      expect(_key('lipa-sent'), findsOneWidget);
    });

    apiTest('switched off after a proof: no way to pay twice', (t, api) async {
      await pending(t, api, _request(proofKind: 'sms'), {
        'enabled': true,
        'provider': 'azampay',
      });
      expect(_key('lipa-namba-p1'), findsNothing);
      expect(_key('pay-now-p1'), findsNothing);
    });

    apiTest('another product keeps what it had', (t, api) async {
      await pending(
        t,
        api,
        _request(productType: 'TRAINER_SERVICE'),
        _options,
      );
      expect(_key('lipa-namba-p1'), findsNothing);
      expect(_key('pay-now-p1'), findsNothing);
    });
  });
}
