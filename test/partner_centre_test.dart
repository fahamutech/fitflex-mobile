// Partner "Plans & billing" centre (partner monetisation P6): the 13 payment states, owner and staff
// views, the switched-off state, the preview that cannot go ahead, and paying without nudging the
// partner to pay twice. Screens are pumped with a fake repository: no network.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/screens/partner/centre/partner_centre_entry_tile.dart';
import 'package:fitflexmobile/screens/partner/centre/partner_centre_page.dart';
import 'package:fitflexmobile/screens/partner/centre/partner_centre_repository.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/partner_centre/partner_centre_flag.dart';
import 'package:fitflexmobile/shared/partner_centre/partner_pay_state.dart';

Map<String, dynamic> _overview({
  String role = 'billing_owner',
  Map<String, dynamic>? money,
  Map<String, dynamic>? sub,
}) => {
  'isTestData': true,
  'viewer': {'role': role, 'partnerType': 'trainer'},
  'plan': {'key': 'free', 'name': 'Free', 'nameSw': null, 'isDefault': true},
  'isDefaultPlan': true,
  'entitlementCounts': {'included': 3, 'unlimited': 2},
  'protectedBenefits': false,
  'sections': role == 'billing_owner'
      ? {
          'entitlements': true,
          'plans': true,
          'subscriptionActions': true,
          'billing': true,
          'addOns': true,
          'addOnOrdering': false,
          'usage': true,
          'providerCheckout': true,
        }
      : {'entitlements': true},
  'subscription': sub,
  'money': role == 'billing_owner' ? money : null,
};

class _FakeRepo extends PartnerCentreRepository {
  _FakeRepo({
    this.over,
    this.offline = false,
    this.preview_,
    this.invoices_,
    this.payments_,
    this.methods_,
  }) : super(ApiClient(baseUrl: 'http://localhost:0'));
  final Map<String, dynamic>? over;
  final bool offline;
  final Map<String, dynamic>? preview_;
  final Map<String, dynamic>? invoices_;
  final Map<String, dynamic>? payments_;
  final Map<String, dynamic>? methods_;
  final calls = <String>[];

  @override
  Future<Map<String, dynamic>> overview() async {
    if (offline) throw ApiException(404, {'error': 'not_found'});
    return over ?? _overview();
  }

  @override
  Future<Map<String, dynamic>> entitlements() async => {
    'features': [
      {
        'key': 'trainer.clients',
        'name': 'Clients',
        'status': 'unlimited',
        'unlimited': true,
        'origin': 'default',
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> plans() async => {
    'plans': [
      {
        'key': 'pro',
        'name': 'Pro (test)',
        'versionId': 'v1',
        'current': false,
        'action': 'subscribe',
        'trialDays': 0,
        'reason': null,
        'prices': [
          {
            'billingPeriod': 'monthly',
            'priceTzs': 25000,
            'taxTzs': 0,
            'totalTzs': 25000,
          },
        ],
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> preview(Map<String, dynamic> body) async {
    calls.add('preview');
    return preview_ ??
        {'action': body['action'], 'effective': 'after_verified_payment'};
  }

  @override
  Future<Map<String, dynamic>> act(
    String action,
    Map<String, dynamic> body,
  ) async {
    calls.add('act:$action');
    return {};
  }

  @override
  Future<Map<String, dynamic>> invoices() async =>
      invoices_ ?? {'creditTzs': 0, 'invoices': []};
  @override
  Future<Map<String, dynamic>> payments() async =>
      payments_ ?? {'attempts': []};
  @override
  Future<Map<String, dynamic>> paymentMethods() async =>
      methods_ ??
      {
        'methods': [
          {'method': 'mobile_money_push', 'available': false, 'operators': []},
        ],
      };
  @override
  Future<Map<String, dynamic>> checkout(
    String invoiceId, {
    required String phone,
    String? operator,
    required String idempotencyKey,
  }) async {
    calls.add('checkout');
    return {};
  }
}

Future<Widget> _app(Widget home, {String userType = 'trainer'}) async {
  SharedPreferences.setMockInitialValues({});
  final api = ApiClient(baseUrl: 'http://localhost:0');
  final auth = AuthState(api);
  await auth.signIn('t', {
    'id': 'u1',
    'userType': userType,
    'status': 'active',
  });
  final locale = FFLocale()..set(const Locale('en'));
  return AppScope(
    api: api,
    auth: auth,
    child: FFLocaleScope(
      notifier: locale,
      child: MaterialApp(home: home),
    ),
  );
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2600);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
}

Map<String, dynamic> _a(
  String stage, {
  String recon = 'none',
  String? expiresAt,
}) => {'stage': stage, 'reconciliation': recon, 'expiresAt': expiresAt};

void main() {
  group('payment states', () {
    final now = DateTime.utc(2026, 12, 23, 12);
    test('each attempt maps to the partner state', () {
      expect(payStateOf(_a('accepted'), now: now), PartnerPayState.initiating);
      expect(
        payStateOf(_a('pending', expiresAt: '2026-12-23T12:10:00Z'), now: now),
        PartnerPayState.waitingAuthorisation,
      );
      expect(
        payStateOf(_a('pending', expiresAt: '2026-12-23T11:00:00Z'), now: now),
        PartnerPayState.pendingConfirmation,
      );
      expect(
        payStateOf(_a('success_reported'), now: now),
        PartnerPayState.verificationPending,
      );
      expect(
        payStateOf(_a('verified', recon: 'under_review'), now: now),
        PartnerPayState.underReview,
      );
      expect(payStateOf(_a('verified'), now: now), PartnerPayState.confirmed);
      expect(payStateOf(_a('fulfilled'), now: now), PartnerPayState.fulfilled);
      expect(
        payStateOf(_a('paid_not_applied'), now: now),
        PartnerPayState.paidNotApplied,
      );
      expect(payStateOf(_a('failed'), now: now), PartnerPayState.failed);
      expect(payStateOf(_a('reversed'), now: now), PartnerPayState.reversed);
    });

    test('an unknown outcome is never "failed" and is never resolved', () {
      for (final a in [
        _a('expired'),
        _a('failed', recon: 'outcome_unknown'),
        _a('something_new'),
        _a('expired', recon: 'outcome_unknown'),
      ]) {
        expect(payStateOf(a), PartnerPayState.outcomeUnknown);
        expect(payStateOf(a).unresolved, isTrue);
      }
    });

    test(
      'every state has partner wording in both languages; Swahili is a marked placeholder',
      () {
        for (final s in PartnerPayState.values) {
          for (final k in ['pcc.pay.${s.key}', 'pcc.pay.${s.key}.d']) {
            expect(FFLocale.textOf('en', k), isNotNull, reason: k);
            expect(
              FFLocale.textOf('sw', k),
              startsWith('[SW-PENDING]'),
              reason: k,
            );
          }
        }
        expect(PartnerPayState.values.length, 13);
      },
    );

    test('status checks are bounded and each tap gets its own key', () {
      expect(partnerStatusBackoff.map((d) => d.inSeconds), [5, 10, 20, 40]);
      expect(newPartnerCheckoutKey(), isNot(newPartnerCheckoutKey()));
    });
  });

  test('every Plans & billing key exists in English and Swahili', () {
    final en = FFLocale.keysOf('en').where((k) => k.startsWith('pcc.')).toSet();
    final sw = FFLocale.keysOf('sw').where((k) => k.startsWith('pcc.')).toSet();
    expect(en, isNotEmpty);
    expect(sw, en);
  });

  group('page', () {
    testWidgets('switched off on the server: says so, nothing else', (
      tester,
    ) async {
      await tester.pumpWidget(
        await _app(PartnerCentrePage(repository: _FakeRepo(offline: true))),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pcc-off')), findsOneWidget);
      expect(find.byKey(const Key('pcc-centre')), findsNothing);
    });

    testWidgets(
      'owner: TEST banner, Free plan, all six sections and the money strip',
      (tester) async {
        _tall(tester);
        final repo = _FakeRepo(
          over: _overview(
            money: {
              'payableNowTzs': 0,
              'openInvoices': 0,
              'accountCreditTzs': 0,
              'underReview': {'count': 0, 'tzs': 0},
              'outcomeUnknown': 1,
              'paidNotApplied': {'count': 0, 'tzs': 0},
            },
          ),
        );
        await tester.pumpWidget(
          await _app(PartnerCentrePage(repository: repo)),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pcc-test-banner')), findsOneWidget);
        expect(find.text('FitFlex Free (operational plan)'), findsOneWidget);
        for (final t in [
          'overview',
          'plan',
          'addons',
          'billing',
          'usage',
          'help',
        ]) {
          expect(find.byKey(Key('pcc-tab-$t')), findsOneWidget, reason: t);
        }
        expect(find.byKey(const Key('pcc-payable')), findsOneWidget);
        // An unresolved payment: the owner is told not to pay again.
        expect(find.byKey(const Key('pcc-unknown')), findsOneWidget);
      },
    );

    testWidgets(
      'staff: what the plan includes only; no money, no billing, no help',
      (tester) async {
        _tall(tester);
        await tester.pumpWidget(
          await _app(
            PartnerCentrePage(
              repository: _FakeRepo(over: _overview(role: 'staff')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pcc-tab-overview')), findsOneWidget);
        expect(find.byKey(const Key('pcc-tab-plan')), findsOneWidget);
        for (final t in ['addons', 'billing', 'usage', 'help']) {
          expect(find.byKey(Key('pcc-tab-$t')), findsNothing, reason: t);
        }
        expect(find.byKey(const Key('pcc-payable')), findsNothing);
        await tester.tap(find.byKey(const Key('pcc-tab-plan')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pcc-entitlements')), findsOneWidget);
        expect(find.byKey(const Key('pcc-catalogue')), findsNothing);
      },
    );

    testWidgets(
      'a paid plan that FitFlex has not set up yet: the preview says so and confirm stays off',
      (tester) async {
        _tall(tester);
        final repo = _FakeRepo(
          preview_: {
            'action': 'subscribe',
            'allowed': false,
            'effective': 'not_possible',
            'reason': 'account_setup_needed',
          },
        );
        await tester.pumpWidget(
          await _app(PartnerCentrePage(repository: repo, initialTab: 'plan')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('pcc-choose-pro')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pcc-pv-setup')), findsOneWidget);
        final btn = tester.widget<Widget>(
          find.byKey(const Key('pcc-confirm-send')),
        );
        expect((btn as dynamic).onPressed, isNull);
        expect(repo.calls, ['preview']);
      },
    );

    testWidgets(
      'paying: the whole balance, no prompt when unavailable, and no pay button while a payment is unresolved',
      (tester) async {
        _tall(tester);
        final inv = (String id, String n) => {
          'id': id,
          'number': n,
          'status': 'issued',
          'totalTzs': 29500,
          'balanceTzs': 29500,
          'overdue': false,
          'lapsedAt': null,
        };
        final repo = _FakeRepo(
          invoices_: {
            'creditTzs': 0,
            'invoices': [inv('i1', 'TEST-1'), inv('i2', 'TEST-2')],
          },
          payments_: {
            'attempts': [
              {
                'id': 'a1',
                'reference': 'r1',
                'invoiceId': 'i2',
                'invoiceNumber': 'TEST-2',
                'amountTzs': 29500,
                'stage': 'expired',
                'reconciliation': 'none',
                'createdAt': '2026-12-23T10:00:00Z',
              },
            ],
          },
        );
        await tester.pumpWidget(
          await _app(
            PartnerCentrePage(repository: repo, initialTab: 'billing'),
          ),
        );
        await tester.pumpAndSettle();
        // TEST-2 has a payment with no answer yet: shown as "no answer yet", never "failed", and no pay button.
        expect(find.byKey(const Key('pcc-pay-TEST-2')), findsNothing);
        expect(
          find.byKey(const Key('pay-state-outcome_unknown')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('pay-state-failed')), findsNothing);
        await tester.tap(find.byKey(const Key('pcc-pay-TEST-1')));
        await tester.pumpAndSettle();
        expect(find.textContaining('TSh 29,500'), findsWidgets);
        expect(find.byKey(const Key('pcc-push-off')), findsOneWidget);
        expect(find.byKey(const Key('pcc-phone')), findsNothing);
        expect(repo.calls.contains('checkout'), isFalse);
      },
    );
  });

  group('entry tile', () {
    tearDown(() => debugPartnerCommercialCentreOverride = null);
    testWidgets('nothing with the switch off; shown with it on', (
      tester,
    ) async {
      debugPartnerCommercialCentreOverride = false;
      await tester.pumpWidget(
        await _app(
          const Scaffold(
            body: PartnerCentreEntryTile(route: '/trainer/billing'),
          ),
        ),
      );
      expect(find.byKey(const Key('partner-centre-entry')), findsNothing);
      debugPartnerCommercialCentreOverride = true;
      await tester.pumpWidget(
        await _app(
          const Scaffold(
            body: PartnerCentreEntryTile(route: '/trainer/billing'),
          ),
        ),
      );
      expect(find.byKey(const Key('partner-centre-entry')), findsOneWidget);
    });
  });
}
