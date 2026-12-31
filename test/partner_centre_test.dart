// Partner "Plans & billing" centre (partner monetisation P6): the 13 payment states, owner and staff
// views, the switched-off state, the preview that cannot go ahead, and paying without nudging the
// partner to pay twice. Screens are pumped with a fake repository: no network.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/shared/components/components.dart';
import 'package:fitflexmobile/screens/partner/centre/partner_centre_entry_tile.dart';
import 'package:fitflexmobile/screens/partner/centre/partner_centre_page.dart';
import 'package:fitflexmobile/screens/partner/centre/partner_centre_repository.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/design_tokens.dart';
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

final _shotKey = GlobalKey();

class _FakeRepo extends PartnerCentreRepository {
  _FakeRepo({
    this.over,
    this.offline = false,
    this.preview_,
    this.invoices_,
    this.payments_,
    this.ordering = false,
    this.pushOn = false,
    this.checkoutTimesOut = false,
    this.setup_,
  }) : super(ApiClient(baseUrl: 'http://localhost:0'));
  Map<String, dynamic>? setup_;
  final setupSent = <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> billingSetup() async =>
      setup_ ??
      {
        'state': 'not_started',
        'current': null,
        'approved': null,
        'taxConfigured': false,
        'jurisdictions': ['TZ-TEST'],
        'operationalAccess': 'unchanged',
        'canSubmit': true,
      };

  @override
  Future<Map<String, dynamic>> submitBillingSetup(
    Map<String, dynamic> body,
  ) async {
    setupSent.add(body);
    setup_ = {
      'state': 'pending_review',
      'current': {
        'id': 's1',
        'reference': 'SET-ABC1234',
        'state': 'pending_review',
        'legalName': body['legalName'],
        'addressLine': body['addressLine'],
        'region': body['region'],
        'requestedJurisdiction': body['requestedJurisdiction'],
        'submittedAt': '2026-12-23T10:00:00Z',
      },
      'approved': null,
      'taxConfigured': false,
      'jurisdictions': ['TZ-TEST'],
      'operationalAccess': 'unchanged',
      'canSubmit': false,
    };
    return {'setup': setup_!['current']};
  }

  final bool ordering;
  final bool pushOn;
  final bool checkoutTimesOut;
  final keys = <String>[];
  final Map<String, dynamic>? over;
  final bool offline;
  final Map<String, dynamic>? preview_;
  final Map<String, dynamic>? invoices_;
  final Map<String, dynamic>? payments_;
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
  Future<Map<String, dynamic>> usage() async => {
    'meters': [
      {
        'meter': {'key': 'sms.reminder', 'name': 'Reminder SMS (test)'},
        'billable': false,
        'unlimited': true,
        'unlimitedBecause': 'default_plan',
        'allowances': [],
      },
      {
        'meter': {'key': 'sms.promo', 'name': 'Promotional SMS (test)'},
        'billable': true,
        'unlimited': false,
        'allowances': [
          {'used': 40, 'total': 100, 'remaining': 60},
        ],
        'rate': {'unitPriceTzs': 30},
      },
    ],
    'disputes': [],
  };
  @override
  Future<Map<String, dynamic>> addOnOffers() async => {
    'selfServiceOrdering': ordering,
    'addOns': [
      {
        'addOn': {
          'id': 'ao1',
          'key': 'extra',
          'name': 'Extra capability (test)',
        },
        'version': {'id': 'av1', 'minQuantity': 1, 'maxQuantity': 1},
        'prices': [
          {'billingPeriod': 'monthly', 'priceTzs': 5000},
        ],
        'forSale': true,
        'eligible': true,
      },
    ],
  };
  @override
  Future<Map<String, dynamic>> addOnPreview(
    List<Map<String, dynamic>> items,
  ) async {
    calls.add('addOnPreview');
    return {
      'items': [
        {'ok': true},
      ],
      'entitlements': [],
      'pricing': {
        'tax': {'rateBps': 1800},
        'estimatedInvoice': {'totalTzs': 5900},
      },
    };
  }

  @override
  Future<Map<String, dynamic>> addOnOrder(Map<String, dynamic> body) async {
    calls.add('addOnOrder:${body['addOnVersionId']}');
    return {};
  }

  @override
  Future<Map<String, dynamic>> addOnsMine() async => {
    'addOns': [
      {
        'id': 'h1',
        'status': 'active',
        'quantity': 1,
        'currentPeriodEnd': '2027-01-23T00:00:00Z',
        'addOn': {'name': 'Extra staff seats (test)'},
      },
    ],
  };
  @override
  Future<Map<String, dynamic>> enquiries() async => {
    'enquiries': [
      {
        'id': 'e1',
        'reference': 'ENQ-7K2Q9XA',
        'category': 'invoice_discrepancy',
        'status': 'answered',
        'updatedAt': '2026-12-23T09:00:00Z',
      },
    ],
  };
  @override
  Future<Map<String, dynamic>> notifications() async => {
    'delivery': 'off',
    'notifications': [
      {
        'id': 'n1',
        'template': 'invoice_issued',
        'createdAt': '2026-12-22T08:00:00Z',
        'data': {},
      },
    ],
  };
  @override
  Future<Map<String, dynamic>> terms() async => {
    'legalStatus': 'draft_pending_counsel',
    'acceptanceRequired': false,
    'policy': {'trialDays': 14, 'invoiceDueDays': 7, 'graceDays': 7},
  };

  @override
  Future<Map<String, dynamic>> invoices() async =>
      invoices_ ?? {'creditTzs': 0, 'invoices': []};
  @override
  Future<Map<String, dynamic>> payments() async =>
      payments_ ?? {'attempts': []};
  @override
  Future<Map<String, dynamic>> invoice(String id) async => {
    'invoice': {
      'number': 'TEST-1',
      'status': 'paid',
      'netTzs': 25000,
      'taxTzs': 4500,
      'totalTzs': 29500,
      'paidTzs': 29500,
      'creditedTzs': 0,
      'balanceTzs': 0,
    },
    'lines': [
      {'id': 'l1', 'description': 'Growth (TEST) monthly', 'grossTzs': 29500},
    ],
    'notices': [],
  };
  @override
  Future<Map<String, dynamic>> receipt(String attemptId) async => {
    'receipt': {
      'invoiceNumber': 'TEST-1',
      'operator': 'Airtel',
      'phoneLast3': '789',
      'paidTzs': 30000,
      'appliedToInvoiceTzs': 29500,
      'accountCreditTzs': 500,
      'reversed': false,
    },
  };
  @override
  Future<Map<String, dynamic>> paymentMethods() async => {
    'methods': [
      {
        'method': 'mobile_money_push',
        'available': pushOn,
        'operators': pushOn ? ['Airtel'] : [],
      },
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
    keys.add(idempotencyKey);
    if (checkoutTimesOut) throw TimeoutException('no answer');
    return {};
  }
}

Future<Widget> _app(
  Widget home, {
  String userType = 'trainer',
  String lang = 'en',
  bool themed = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  final api = ApiClient(baseUrl: 'http://localhost:0');
  final auth = AuthState(api);
  await auth.signIn('t', {
    'id': 'u1',
    'userType': userType,
    'status': 'active',
  });
  final locale = FFLocale()..set(Locale(lang));
  return AppScope(
    api: api,
    auth: auth,
    child: FFLocaleScope(
      notifier: locale,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: themed ? buildTheme() : null,
        home: RepaintBoundary(key: _shotKey, child: home),
      ),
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
      'every state has partner wording in both languages; Swahili is a written draft',
      () {
        // Drafted 28 Dec 2026 and tagged TODO(sw-review) in i18n.dart; a
        // native speaker has not reviewed these yet.
        for (final s in PartnerPayState.values) {
          for (final k in ['pcc.pay.${s.key}', 'pcc.pay.${s.key}.d']) {
            final en = FFLocale.textOf('en', k);
            final sw = FFLocale.textOf('sw', k);
            expect(en, isNotNull, reason: k);
            expect(sw, isNotNull, reason: k);
            expect(sw!.trim(), isNotEmpty, reason: k);
            expect(sw, isNot(contains('[SW')), reason: k);
            expect(sw, isNot(en), reason: k);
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

  test('no Plans & billing Swahili is a marker, and placeholders match', () {
    final slot = RegExp(r'\{[A-Za-z]+\}');
    Set<String?> slots(String s) => slot.allMatches(s).map((m) => m[0]).toSet();
    // P7.0 closure (OD-1 usage scope, 24 Dec 2026): these keys were added after the 28 Dec Swahili drafts and stay
    // English placeholders ([SW-PENDING]) until a native speaker drafts them (engineering rule 11: no generated
    // Swahili). Every other Plans & billing key must carry a draft. The placeholder check applies to all keys.
    const awaitingDraft = {
      'pcc.ao.usageOnlyBadge',
      'pcc.ao.accountWideBadge',
      'pcc.ao.needsAllGyms',
      'pcc.ao.scopeTitle',
      'pcc.ao.scopeIntro',
      'pcc.ao.scopeEligible',
      'pcc.ao.scopeExcluded',
      'pcc.ao.scopeReason.billing_owner_not_designated',
      'pcc.ao.scopeReason.billed_to_another_owner',
      'pcc.ao.scopeConfirm',
      'pcc.ao.scopeNone',
      'pcc.ao.unnamedGym',
    };
    for (final k in FFLocale.keysOf('en').where((k) => k.startsWith('pcc.'))) {
      final sw = FFLocale.textOf('sw', k);
      expect(sw, isNotNull, reason: k);
      expect(sw!.trim(), isNotEmpty, reason: k);
      if (awaitingDraft.contains(k)) {
        expect(sw, startsWith('[SW-PENDING] '), reason: k);
      } else {
        expect(sw, isNot(contains('[SW')), reason: k);
      }
      expect(
        slots(sw.replaceFirst('[SW-PENDING] ', '')),
        slots(FFLocale.textOf('en', k)!),
        reason: k,
      );
    }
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
        Map<String, dynamic> inv(String id, String n) => {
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

  group('billing details (P6.1)', () {
    testWidgets(
      'owner sends details; state moves to being reviewed; correction shows the reason',
      (tester) async {
        _tall(tester);
        final repo = _FakeRepo();
        await tester.pumpWidget(
          await _app(
            PartnerCentrePage(repository: repo, initialTab: 'billing'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pcc-setup')), findsOneWidget);
        expect(find.text('Not sent'), findsOneWidget);
        await tester.enterText(
          find.descendant(
            of: find.byKey(const Key('pcc-setup-legal')),
            matching: find.byType(TextField),
          ),
          'Spec Coaching Ltd',
        );
        await tester.enterText(
          find.descendant(
            of: find.byKey(const Key('pcc-setup-address')),
            matching: find.byType(TextField),
          ),
          'Plot 2, Test Road',
        );
        await tester.enterText(
          find.descendant(
            of: find.byKey(const Key('pcc-setup-region')),
            matching: find.byType(TextField),
          ),
          'Arusha',
        );
        await tester.pumpAndSettle();
        final send = find.byKey(const Key('pcc-setup-send'));
        await tester.ensureVisible(send);
        await tester.pumpAndSettle();
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
        await tester.pumpAndSettle();
        await tester.tap(send);
        await tester.pumpAndSettle();
        expect(repo.setupSent.single['legalName'], 'Spec Coaching Ltd');
        expect(
          repo.setupSent.single.containsKey('requestedJurisdiction'),
          isFalse,
          reason: 'not sure is sent as nothing',
        );
        expect(find.text('Being reviewed'), findsOneWidget);
        expect(find.byKey(const Key('pcc-setup-form')), findsNothing);
      },
    );

    testWidgets('correction asked: reason shown and form open again', (
      tester,
    ) async {
      _tall(tester);
      final repo = _FakeRepo(
        setup_: {
          'state': 'correction_required',
          'current': {
            'id': 's1',
            'reference': 'SET-ABC1234',
            'state': 'correction_required',
            'legalName': 'Old Name',
            'addressLine': 'Plot 2',
            'region': 'Arusha',
            'submittedAt': '2026-12-23T10:00:00Z',
            'correctionReason': 'Use the name on the TIN certificate.',
          },
          'taxConfigured': false,
          'jurisdictions': <String>[],
          'canSubmit': true,
        },
      );
      await tester.pumpWidget(
        await _app(PartnerCentrePage(repository: repo, initialTab: 'billing')),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Use the name on the TIN certificate.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('pcc-setup-form')), findsOneWidget);
      expect(find.text('Send corrected details'), findsOneWidget);
    });
  });

  group('invoice filter', () {
    testWidgets('All / To pay / Paid / Cancelled', (tester) async {
      _tall(tester);
      Map<String, dynamic> inv(String id, String n, String status, int bal) => {
        'id': id,
        'number': n,
        'status': status,
        'totalTzs': 29500,
        'balanceTzs': bal,
        'overdue': false,
        'lapsedAt': null,
      };
      final repo = _FakeRepo(
        invoices_: {
          'creditTzs': 0,
          'invoices': [
            inv('i1', 'TEST-OPEN', 'issued', 29500),
            inv('i2', 'TEST-PAID', 'paid', 0),
            inv('i3', 'TEST-VOID', 'void', 0),
          ],
        },
      );
      await tester.pumpWidget(
        await _app(PartnerCentrePage(repository: repo, initialTab: 'billing')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('TEST-PAID'), findsWidgets);
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('pcc-inv-filter')),
          matching: find.text('To pay'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('TEST-OPEN'), findsWidgets);
      expect(find.textContaining('TEST-PAID'), findsNothing);
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('pcc-inv-filter')),
          matching: find.text('Cancelled'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('TEST-VOID'), findsWidgets);
      expect(find.textContaining('TEST-OPEN'), findsNothing);
    });
  });

  group('checkout with no answer', () {
    testWidgets(
      'a timeout is "no answer yet, do not pay again", never "did not work"; no resend from here',
      (tester) async {
        _tall(tester);
        final repo = _FakeRepo(
          pushOn: true,
          checkoutTimesOut: true,
          invoices_: {
            'creditTzs': 0,
            'invoices': [
              {
                'id': 'i1',
                'number': 'TEST-1',
                'status': 'issued',
                'totalTzs': 29500,
                'balanceTzs': 29500,
                'overdue': false,
                'lapsedAt': null,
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
        await tester.tap(find.byKey(const Key('pcc-pay-TEST-1')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('pcc-phone')),
          '0712345678',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('pcc-send-push')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pcc-push-unknown')), findsOneWidget);
        expect(find.text('That did not work. Try again.'), findsNothing);
        final send = tester.widget<FFButton>(
          find.byKey(const Key('pcc-send-push')),
        );
        expect(
          send.onPressed,
          isNull,
          reason: 'no second prompt while the first has no answer',
        );
        expect(repo.keys.length, 1);
      },
    );
  });

  group('invoice and confirmation', () {
    testWidgets(
      'an invoice opens with its lines and totals; a verified payment shows its confirmation and credit',
      (tester) async {
        _tall(tester);
        final repo = _FakeRepo(
          invoices_: {
            'creditTzs': 500,
            'invoices': [
              {
                'id': 'i1',
                'number': 'TEST-1',
                'status': 'paid',
                'totalTzs': 29500,
                'balanceTzs': 0,
                'overdue': false,
              },
            ],
          },
          payments_: {
            'attempts': [
              {
                'id': 'a1',
                'reference': 'r1',
                'invoiceId': 'i1',
                'invoiceNumber': 'TEST-1',
                'amountTzs': 30000,
                'stage': 'fulfilled',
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
        await tester.tap(find.byKey(const Key('pcc-inv-open-TEST-1')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pcc-invoice')), findsOneWidget);
        expect(find.text('Growth (TEST) monthly'), findsOneWidget);
        expect(find.byKey(const Key('pcc-inv-ask')), findsOneWidget);
        Navigator.of(
          tester.element(find.byKey(const Key('pcc-invoice'))),
        ).pop();
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('pcc-receipt-r1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('pcc-receipt-r1')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pcc-receipt')), findsOneWidget);
        expect(find.textContaining('TSh 500'), findsWidgets);
        expect(find.textContaining('•••789'), findsOneWidget);
      },
    );
  });

  group('add-ons', () {
    testWidgets('ordering off: the notice, and no order button', (
      tester,
    ) async {
      _tall(tester);
      await tester.pumpWidget(
        await _app(
          PartnerCentrePage(repository: _FakeRepo(), initialTab: 'addons'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pcc-ao-order-extra')), findsNothing);
      expect(find.textContaining('FitFlex'), findsWidgets);
    });

    testWidgets(
      'ordering on: preview first (estimate, nothing written), then the order',
      (tester) async {
        _tall(tester);
        final repo = _FakeRepo(ordering: true);
        await tester.pumpWidget(
          await _app(PartnerCentrePage(repository: repo, initialTab: 'addons')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('pcc-ao-order-extra')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pcc-ao-estimate')), findsOneWidget);
        expect(find.textContaining('TSh 5,900'), findsOneWidget);
        expect(repo.calls, ['addOnPreview']);
        await tester.tap(find.byKey(const Key('pcc-ao-confirm')));
        await tester.pumpAndSettle();
        expect(repo.calls, ['addOnPreview', 'addOnOrder:av1']);
      },
    );
  });

  group('OD-1 usage-only owner (P7.0 closure §3)', () {
    Map<String, dynamic> od1Overview() {
      final o = _overview();
      o['viewer'] = {
        'role': 'billing_owner',
        'partnerType': 'gym',
        'billingAuthority': 'billing_owner_not_designated',
        'billingOwnerNotDesignated': true,
        'usagePurchasingOnly': true,
        'usageScope': {
          'eligibleGyms': [
            {'id': 'g1', 'name': 'Kariakoo Fit (test)'},
          ],
          'excludedGyms': [
            {
              'id': 'g2',
              'name': 'Mbezi Gym (test)',
              'reason': 'billing_owner_not_designated',
            },
          ],
        },
      };
      o['sections'] = {
        ...Map<String, dynamic>.from(o['sections'] as Map),
        'subscriptionActions': false,
        'addOnOrdering': false,
        'usagePackOrdering': true,
      };
      return o;
    }

    testWidgets(
      'names the eligible and excluded gyms, marks each offer usage-only or account-wide, orders only the usage pack, and states the scope before confirming',
      (tester) async {
        _tall(tester);
        final repo = _UsageRepo(over: od1Overview(), ordering: true);
        await tester.pumpWidget(
          await _app(PartnerCentrePage(repository: repo, initialTab: 'addons')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pcc-usage-scope')), findsOneWidget);
        expect(find.byKey(const Key('pcc-usage-eligible-g1')), findsOneWidget);
        expect(find.byKey(const Key('pcc-usage-excluded-g2')), findsOneWidget);
        expect(find.textContaining('Mbezi Gym (test)'), findsOneWidget);
        expect(
          find.textContaining('no billing owner decided yet'),
          findsOneWidget,
        );
        // The account-wide add-on cannot be ordered; the usage pack can.
        expect(find.byKey(const Key('pcc-ao-order-extra')), findsNothing);
        expect(find.textContaining('every gym on this account'), findsWidgets);
        expect(find.byKey(const Key('pcc-ao-order-pack')), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key('pcc-ao-order-pack')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('pcc-ao-order-pack')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('pcc-ao-order-pack')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pcc-addon-order')), findsOneWidget);
        final scope = find.byKey(const Key('pcc-ao-usage-scope'));
        expect(scope, findsOneWidget);
        expect(
          find.descendant(
            of: scope,
            matching: find.textContaining('Kariakoo Fit (test)'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: scope,
            matching: find.textContaining('Mbezi Gym (test)'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('pcc-ao-confirm')));
        await tester.pumpAndSettle();
        expect(repo.calls, ['addOnPreview', 'addOnOrder:pv1']);
      },
    );

    testWidgets(
      'a fully designated owner sees no scope card or scope statement',
      (tester) async {
        _tall(tester);
        final o = _overview();
        o['sections'] = {
          ...Map<String, dynamic>.from(o['sections'] as Map),
          'addOnOrdering': true,
          'usagePackOrdering': true,
        };
        final repo = _UsageRepo(over: o, ordering: true);
        await tester.pumpWidget(
          await _app(PartnerCentrePage(repository: repo, initialTab: 'addons')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pcc-usage-scope')), findsNothing);
        expect(find.byKey(const Key('pcc-ao-order-extra')), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key('pcc-ao-order-pack')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('pcc-ao-order-pack')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('pcc-ao-order-pack')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pcc-ao-usage-scope')), findsNothing);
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

  // Screenshots of the mocked screens for the P6 report: run with PC_SHOTS=<folder>. MOCKED data only.
  group(
    'screenshots',
    () {
      final dir = Platform.environment['PC_SHOTS'];
      setUpAll(() async {
        if (dir == null) return;
        Future<ByteData> f(String p) async =>
            ByteData.sublistView(File(p).readAsBytesSync());
        final inter = FontLoader('Inter');
        for (final w in [400, 500, 600, 700]) {
          inter.addFont(f('assets/fonts/Inter-$w.ttf'));
        }
        await inter.load();
        final root = Platform.environment['FLUTTER_ROOT'];
        final icons = File(
          '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        );
        if (root != null && icons.existsSync()) {
          await (FontLoader('MaterialIcons')..addFont(f(icons.path))).load();
        }
      });

      Future<void> shot(WidgetTester tester, String name) async {
        final boundary =
            _shotKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final img = await boundary.toImage(pixelRatio: 2);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/mobile-$name.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }

      void phone(WidgetTester tester) {
        tester.view.physicalSize = const Size(780, 1688);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
      }

      final money = {
        'payableNowTzs': 29500,
        'openInvoices': 1,
        'overdueInvoices': 0,
        'nextDueAt': '2026-12-30T00:00:00Z',
        'accountCreditTzs': 0,
        'underReview': {'count': 1, 'tzs': 29500},
        'outcomeUnknown': 0,
        'paidNotApplied': {'count': 0, 'tzs': 0},
        'nextRenewalAt': null,
      };
      final inv = {
        'id': 'i1',
        'number': 'TEST-GYM-0001',
        'status': 'issued',
        'totalTzs': 29500,
        'balanceTzs': 29500,
        'overdue': false,
        'lapsedAt': null,
        'dueAt': '2026-12-30T00:00:00Z',
      };
      String at(int m) => DateTime.utc(2026, 12, 23, 9, m).toIso8601String();
      final attempts = [
        for (final (i, st, rc) in [
          (1, 'pending', 'none'),
          (2, 'success_reported', 'none'),
          (3, 'verified', 'under_review'),
          (4, 'expired', 'none'),
          (5, 'fulfilled', 'none'),
          (6, 'failed', 'none'),
        ])
          {
            'id': 'a$i',
            'reference': 'mock$i',
            'invoiceId': 'i9',
            'invoiceNumber': 'TEST-MOCK-$i',
            'amountTzs': 29500,
            'operator': 'Airtel',
            'phoneLast3': '123',
            'stage': st,
            'reconciliation': rc,
            'createdAt': at(i),
            'expiresAt': DateTime.now()
                .add(const Duration(minutes: 5))
                .toIso8601String(),
          },
      ];

      for (final (name, tab, role, lang) in [
        ('01-owner-overview', 'overview', 'billing_owner', 'en'),
        ('02-owner-plan', 'plan', 'billing_owner', 'en'),
        ('03-owner-billing-mocked-states', 'billing', 'billing_owner', 'en'),
        ('04-owner-usage', 'usage', 'billing_owner', 'en'),
        ('05-owner-addons', 'addons', 'billing_owner', 'en'),
        ('06-owner-help', 'help', 'billing_owner', 'en'),
        ('07-staff-plan', 'plan', 'staff', 'en'),
        ('08-owner-overview-sw', 'overview', 'billing_owner', 'sw'),
      ]) {
        testWidgets(name, (tester) async {
          phone(tester);
          final repo = _FakeRepo(
            over: _overview(role: role, money: money),
            invoices_: {
              'creditTzs': 0,
              'invoices': [inv],
            },
            payments_: {'attempts': attempts},
          );
          await tester.pumpWidget(
            await _app(
              PartnerCentrePage(repository: repo, initialTab: tab),
              lang: lang,
              themed: true,
            ),
          );
          await tester.pumpAndSettle();
          await shot(tester, name);
        });
      }

      testWidgets('09-owner-preview-setup-needed', (tester) async {
        phone(tester);
        final repo = _FakeRepo(
          preview_: {
            'action': 'subscribe',
            'allowed': false,
            'effective': 'not_possible',
            'reason': 'account_setup_needed',
          },
        );
        await tester.pumpWidget(
          await _app(
            PartnerCentrePage(repository: repo, initialTab: 'plan'),
            themed: true,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('pcc-choose-pro')));
        await tester.pumpAndSettle();
        await shot(tester, '09-owner-preview-setup-needed');
      });

      testWidgets('10-owner-pay-sheet-manual-only', (tester) async {
        phone(tester);
        final repo = _FakeRepo(
          invoices_: {
            'creditTzs': 0,
            'invoices': [inv],
          },
        );
        await tester.pumpWidget(
          await _app(
            PartnerCentrePage(repository: repo, initialTab: 'billing'),
            themed: true,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('pcc-pay-TEST-GYM-0001')));
        await tester.pumpAndSettle();
        await shot(tester, '10-owner-pay-sheet-manual-only');
      });
    },
    skip: Platform.environment['PC_SHOTS'] == null
        ? 'set PC_SHOTS=<folder> to save screenshots'
        : false,
  );
}

/// OD-1: the fake offers an account-wide add-on and a usage-only prepaid pack.
class _UsageRepo extends _FakeRepo {
  _UsageRepo({super.over, super.ordering});
  @override
  Future<Map<String, dynamic>> addOnOffers() async {
    final base = await super.addOnOffers();
    final offers = [
      for (final o in base['addOns'] as List)
        {...Map<String, dynamic>.from(o as Map), 'usageOnly': false},
      {
        'addOn': {'id': 'ao2', 'key': 'pack', 'name': 'Check-in pack (test)'},
        'version': {'id': 'pv1', 'minQuantity': 1, 'maxQuantity': 1},
        'prices': [
          {'billingPeriod': 'one_time', 'priceTzs': 10000},
        ],
        'forSale': true,
        'eligible': true,
        'usageOnly': true,
      },
    ];
    return {...base, 'addOns': offers};
  }
}
