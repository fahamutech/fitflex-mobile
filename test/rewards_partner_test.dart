// FitFlex Rewards M6d — partner redemption in the app (synthetic data only).
import 'dart:convert';
import 'dart:io';

import 'package:fitflexmobile/screens/owner/rewards/partner_redeem_page.dart';
import 'package:fitflexmobile/screens/owner/rewards/partner_reward_cases_page.dart';
import 'package:fitflexmobile/screens/owner/rewards/partner_reward_correction_page.dart';
import 'package:fitflexmobile/screens/owner/rewards/partner_reward_history_page.dart';
import 'package:fitflexmobile/screens/owner/rewards/partner_rewards_hub_page.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/rest_log.dart';
import 'package:fitflexmobile/shared/rewards/partner_redemption.dart';
import 'package:fitflexmobile/shared/rewards/rewards_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/recording_api.dart';

const _owner = {
  'id': 'usr_own',
  'userType': 'gym_operator',
  'displayName': 'Demo Owner',
};
const _staff = {
  'id': 'usr_stf',
  'userType': 'gym_staff',
  'aclPermissions': ['checkins', 'loyalty_redeem'],
};
const _manager = {
  'id': 'usr_mgr',
  'userType': 'gym_staff',
  'aclPermissions': ['members', 'loyalty_manage'],
};

const _g1 = 'gym_a';
const _g2 = 'gym_b';
const _p1 = '/owner/loyalty/gyms/gym_a';
const _p2 = '/owner/loyalty/gyms/gym_b';

Map<String, dynamic> _bi(String en, String sw) => {'en': en, 'sw': sw};

final _gyms = [
  {'id': _g1, 'name': 'Zanzibar Fitness Centre'},
  {'id': _g2, 'name': 'Stone Town Strength'},
];

Map<String, dynamic> _validation({int ttl = 120, String id = 'lrv_1'}) => {
  'validation': {
    'id': id,
    'expiresAt': '2027-01-15T07:02:00.000Z',
    'ttlSeconds': ttl,
    'reward': {
      'id': 'lrw_1',
      'name': _bi('Complimentary smoothie', 'Smoothie ya bure'),
      'description': _bi(
        'One smoothie at the bar.',
        'Smoothie moja kwenye baa.',
      ),
      'imageUrl': null,
      'validUntil': '2027-03-01T21:00:00.000Z',
      'issuingGym': 'Zanzibar Fitness Centre',
      'issuingGymId': _g1,
      'status': 'issued',
      'campaignName': _bi('Visit 3 times', 'Tembelea mara 3'),
      'conditions': _bi('One reward per card.', 'Zawadi moja kwa kila kadi.'),
    },
    'member': {'displayName': 'Esther M.'},
  },
};

Map<String, dynamic> _confirmed({bool idempotent = false}) => {
  'redemption': {
    'reference': 'FFR-7K2Q9M',
    'confirmedAt': '2027-01-15T07:01:00.000Z',
    'status': 'effective',
    'correctionWindowEndsAt': '2099-01-01T00:00:00.000Z',
    'reward': {'name': _bi('Complimentary smoothie', 'Smoothie ya bure')},
    'member': {'displayName': 'Esther M.'},
  },
  'idempotent': ?(idempotent ? true : null),
};

Map<String, dynamic> _row(
  String ref, {
  String status = 'effective',
  String? windowEnds = '2099-01-01T00:00:00.000Z',
}) => {
  'reference': ref,
  'confirmedAt': '2027-01-15T07:01:00.000Z',
  'status': status,
  'correctedAt': status == 'corrected' ? '2027-01-15T09:00:00.000Z' : null,
  'rewardName': _bi('Complimentary smoothie', 'Smoothie ya bure'),
  'member': 'Esther M.',
  'confirmedBy': 'Demo R.',
  'confirmedRole': 'staff',
  'correctionWindowEndsAt': windowEnds,
};

Map<String, dynamic> _case({
  String id = 'lrk_1',
  String status = 'received',
  String? outcome,
  Map<String, dynamic>? info,
  Map<String, dynamic>? appeal,
  String kind = 'standard',
  List<Map<String, dynamic>>? submissions,
}) => {
  'id': id,
  'gymId': _g1,
  'reference': 'FFR-7K2Q9M',
  'kind': kind,
  'status': status,
  'outcome': outcome,
  'openedAt': '2027-01-15T07:05:00.000Z',
  'decidedAt': status == 'resolved' ? '2027-01-16T08:00:00.000Z' : null,
  'reward': {
    'name': _bi('Complimentary smoothie', 'Smoothie ya bure'),
    'redeemedAt': '2027-01-15T07:01:00.000Z',
  },
  'member': {'displayName': 'Esther M.'},
  'submissions':
      submissions ??
      [
        {
          'kind': 'correction_request',
          'reason': 'wrong_member',
          'explanation': 'Confirmed for the wrong person',
          'at': '2027-01-15T07:05:00.000Z',
          'submittedRole': 'staff',
        },
      ],
  'informationRequest': info,
  'message': status == 'resolved' ? 'We checked the camera log.' : null,
  'appeal':
      appeal ??
      {
        'allowed': false,
        'deadline': null,
        'reason': 'not_decided',
        'appealCaseIds': [],
      },
};

extension on RecordedRequest {
  Map<String, dynamic> get b => (body as Map).cast<String, dynamic>();
  Map<String, String> get q => Uri.splitQueryString(query);
}

Finder _k(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pump();
  await t.pump(const Duration(milliseconds: 50));
}

/// A stand-in camera: tests call [scan] with what the camera "saw".
class _FakeCamera {
  void Function(String raw)? _onScan;
  Widget build(BuildContext context, void Function(String raw) onScan) {
    _onScan = onScan;
    return const ColoredBox(
      key: Key('fake-camera'),
      color: Colors.black,
      child: SizedBox.expand(),
    );
  }

  void scan(String raw) => _onScan!(raw);
}

List<RouteBase> _routes(List<String> seen) => [
  GoRoute(
    path: '/owner/rewards/:gymId/:rest',
    builder: (_, s) {
      seen.add(s.matchedLocation);
      return Scaffold(body: Text('ROUTE ${s.uri}'));
    },
  ),
  GoRoute(
    path: '/owner/rewards/:gymId/:rest/:more/:last',
    builder: (_, s) {
      seen.add(s.matchedLocation);
      return Scaffold(body: Text('ROUTE ${s.uri}'));
    },
  ),
  GoRoute(
    path: '/owner/rewards/:gymId/:rest/:id',
    builder: (_, s) {
      seen.add(s.matchedLocation);
      return Scaffold(body: Text('ROUTE ${s.uri}'));
    },
  ),
];

void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    debugLoyaltyRewardsOverride = true;
    debugLoyaltyPartnerRedemptionOverride = true;
  });
  tearDown(() {
    debugLoyaltyRewardsOverride = null;
    debugLoyaltyPartnerRedemptionOverride = null;
  });

  group('rules', () {
    test('M6D.1 who may redeem', () {
      expect(canRedeemRewards(_owner), isTrue);
      expect(canRedeemRewards(_staff), isTrue);
      expect(canRedeemRewards(_manager), isFalse, reason: 'manage only');
      expect(
        canRedeemRewards({
          'userType': 'gym_staff',
          'aclPermissions': ['checkins', 'members'],
        }),
        isFalse,
      );
      expect(canRedeemRewards({'userType': 'member'}), isFalse);
      expect(canRedeemRewards({'userType': 'vendor'}), isFalse);
      expect(canRedeemRewards(null), isFalse);
    });

    test('D-R65 only reward tokens are ever sent', () {
      expect(classifyScan('ffr1.abcDEF_123'), PartnerScanKind.reward);
      expect(
        classifyScan('usr_ab12.5678901.Zx9-_q1'),
        PartnerScanKind.membership,
      );
      expect(classifyScan('FFEV1:evt_1:ticket'), PartnerScanKind.eventTicket);
      expect(classifyScan('fitflex:gym:gym_a:sig'), PartnerScanKind.other);
      expect(classifyScan('https://example.com'), PartnerScanKind.other);
    });

    test(
      'errors are words, never codes; unknown confirm outcome is pending',
      () {
        final l = FFLocale();
        for (final (status, code) in [
          (422, 'invalid_code'),
          (422, 'not_a_reward_code'),
          (409, 'code_expired'),
          (409, 'already_redeemed'),
          (409, 'reward_held'),
          (409, 'redemption_paused'),
          (409, 'validation_expired'),
          (429, 'rate_limited'),
          (403, 'not_allowed'),
          (404, 'feature_disabled'),
          (503, 'redemption_not_configured'),
          (401, null),
          (500, null),
          (409, 'something_new'),
        ]) {
          final e = ApiException(status, code == null ? null : {'error': code});
          final text = partnerErrorMessage(l, e);
          expect(text, isNot(contains('_')), reason: '$code');
          expect(text, isNot(startsWith('prewards.')), reason: '$code');
        }
        expect(confirmOutcomeUnknown(Exception('socket')), isTrue);
        expect(confirmOutcomeUnknown(ApiException(502, null)), isTrue);
        expect(
          confirmOutcomeUnknown(
            ApiException(409, {'error': 'already_redeemed'}),
          ),
          isFalse,
        );
      },
    );

    test('the debug REST log redacts what staff type or scan', () {
      final lines = <String>[];
      final log = RestLogger(level: RestLogLevel.full, sink: lines.add);
      final uri = Uri.parse('http://x$_p1/redemptions/validate');
      log.request('POST', uri, const {}, '{"code":"482913"}');
      log.request('POST', uri, const {}, '{"token":"ffr1.SECRET-TOKEN"}');
      final all = lines.join('\n');
      expect(all, isNot(contains('482913')));
      expect(all, isNot(contains('SECRET-TOKEN')));
    });

    test('M6D.9 every partner string exists in English and Swahili', () {
      final src = File('lib/shared/i18n.dart').readAsStringSync();
      final keys = RegExp(
        r"'(prewards\.[\w.]+)':",
      ).allMatches(src).map((m) => m.group(1)!).toList();
      final unique = keys.toSet();
      expect(unique.length, greaterThan(150));
      expect(keys.length, unique.length * 2, reason: 'each key in en and sw');
      final l = FFLocale();
      final holes = RegExp(r'\{\w+\}');
      for (final k in unique) {
        final en = l.tIn('en', k);
        final sw = l.tIn('sw', k);
        expect(sw, isNot(contains('[SW')), reason: k);
        expect(sw, isNot(k), reason: 'missing $k');
        if (en.split(' ').length > 3) expect(sw, isNot(en), reason: k);
        expect(
          holes.allMatches(sw).map((m) => m.group(0)).toSet(),
          holes.allMatches(en).map((m) => m.group(0)).toSet(),
          reason: k,
        );
      }
      for (final r in partnerUnavailableReasons) {
        expect(unique, contains('prewards.unav.reason.$r'));
      }
      for (final r in partnerCorrectionReasons) {
        expect(unique, contains('prewards.corr.reason.$r'));
      }
      // D-R63, word for word.
      expect(
        l.tIn('en', 'prewards.valid.ready'),
        'Confirm only when the reward is available and ready to hand over.',
      );
      expect(
        l.tIn('en', 'prewards.success.handover'),
        'Redemption successful. Please hand over the reward to the member.',
      );
    });

    test('M6D.10 the partner switch is separate and needs Rewards', () {
      debugLoyaltyPartnerRedemptionOverride = true;
      debugLoyaltyRewardsOverride = false;
      expect(loyaltyPartnerRedemptionEnabled, isFalse);
      debugLoyaltyRewardsOverride = true;
      expect(loyaltyPartnerRedemptionEnabled, isTrue);
      debugLoyaltyRedemptionOverride = false;
      expect(loyaltyPartnerRedemptionEnabled, isTrue, reason: 'independent');
      debugLoyaltyRedemptionOverride = null;
      debugLoyaltyPartnerRedemptionOverride = false;
      expect(loyaltyPartnerRedemptionEnabled, isFalse);
      expect(kLoyaltyPartnerRedemption, isFalse, reason: 'off by default');
    });
  });

  group('M6D.1 hub', () {
    for (final (who, user, allowed) in [
      ('owner', _owner, true),
      ('staff with loyalty_redeem', _staff, true),
      ('staff with loyalty_manage only', _manager, false),
    ]) {
      apiTest('$who ${allowed ? 'sees' : 'does not see'} the entries', (
        t,
        api,
      ) async {
        api.on('GET /owner/gyms', _gyms);
        await pumpPage(
          t,
          api,
          const PartnerRewardsHubPage(gymId: _g2),
          user: Map<String, dynamic>.from(user),
        );
        for (final k in ['redeem', 'history', 'mistake', 'requests', 'cases']) {
          expect(
            _k('prewards-hub-$k'),
            allowed ? findsOneWidget : findsNothing,
          );
        }
        expect(_k('prewards-no-access'), allowed ? findsNothing : findsOne);
        if (allowed) {
          // D-R64: the selected gym is on screen; multi-gym can change.
          expect(find.text('Stone Town Strength'), findsOneWidget);
          expect(_k('prewards-gym-change'), findsOneWidget);
        }
      });
    }
  });

  group('M6D.2–M6D.5 redeem', () {
    Future<_FakeCamera> pumpRedeem(
      WidgetTester t,
      RecordingApi api, {
      DateTime Function()? clock,
      String lang = 'en',
      Size size = const Size(400, 1600),
      double textScale = 1,
      List<String>? seen,
      Map<String, dynamic> user = _owner,
    }) async {
      final cam = _FakeCamera();
      api.on('GET /owner/gyms', _gyms);
      await pumpPage(
        t,
        api,
        PartnerRedeemPage(gymId: _g1, clock: clock, cameraBuilder: cam.build),
        user: user,
        lang: lang,
        size: size,
        textScale: textScale,
        settle: false,
        keepRequests: true,
        extraRoutes: _routes(seen ?? []),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      return cam;
    }

    Future<void> typeCode(WidgetTester t, String code) async {
      await _tap(t, find.text(FFLocale().t('prewards.redeem.manual')));
      await t.enterText(_k('prewards-code'), code);
      await _tap(t, _k('prewards-check'));
    }

    apiTest('code → validation → confirm → success with the same reference', (
      t,
      api,
    ) async {
      api.on('POST $_p1/redemptions/validate', _validation());
      api.on('POST $_p1/redemptions/confirm', _confirmed());
      await pumpRedeem(t, api);
      expect(find.text('Zanzibar Fitness Centre'), findsWidgets);
      await typeCode(t, '482 913');
      final v = api.only('POST', '$_p1/redemptions/validate');
      expect(v.body, {'code': '482913'});
      // M6D.3: what staff see, and nothing private.
      expect(_k('prewards-validation'), findsOneWidget);
      expect(find.text('Complimentary smoothie'), findsOneWidget);
      expect(find.text('Esther M.'), findsOneWidget);
      expect(find.text('One reward per card.'), findsOneWidget);
      expect(
        find.text(FFLocale().t('prewards.valid.notYet')),
        findsOneWidget,
        reason: 'a validation is never presented as a redemption',
      );
      expect(find.text(FFLocale().t('prewards.valid.ready')), findsOneWidget);
      expect(
        t.widget<Text>(_k('prewards-countdown')).data,
        matches(RegExp(r'(2:00|1:5\d)')),
      );
      // The typed code is gone from the screen and the field.
      expect(find.text('482 913'), findsNothing);
      expect(api.sent('POST', '$_p1/redemptions/confirm'), isFalse);
      await _tap(t, _k('prewards-confirm'));
      final c = api.only('POST', '$_p1/redemptions/confirm');
      expect(c.b['validationId'], 'lrv_1');
      expect(c.b['idempotencyKey'], startsWith('prd_'));
      expect(_k('prewards-success'), findsOneWidget);
      expect(
        find.text(FFLocale().t('prewards.success.handover')),
        findsOneWidget,
      );
      expect(t.widget<Text>(_k('prewards-reference')).data, 'FFR-7K2Q9M');
      // D-R71: one success message (no duplicate heading); success icon
      // labelled for screen readers; D-R70 timestamp in 24-hour EAT.
      expect(find.text('Redemption successful'), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Icon &&
              w.semanticLabel == FFLocale().t('prewards.success.icon'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining(RegExp(r'\d{2}:\d{2} EAT')), findsWidgets);
      expect(_k('prewards-done'), findsOneWidget);
      expect(_k('prewards-another'), findsOneWidget);
      expect(_k('prewards-details'), findsOneWidget);
      expect(_k('prewards-mistake'), findsOneWidget);
    });

    apiTest('M6D.4 a double tap confirms once', (t, api) async {
      api.on('POST $_p1/redemptions/validate', _validation());
      api.on('POST $_p1/redemptions/confirm', _confirmed());
      await pumpRedeem(t, api);
      await typeCode(t, '482913');
      final hold = api.hold('POST $_p1/redemptions/confirm');
      await _tap(t, _k('prewards-confirm'));
      expect(_k('prewards-confirm'), findsNothing, reason: 'no second button');
      hold.complete();
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(api.where('POST', '$_p1/redemptions/confirm'), hasLength(1));
      expect(_k('prewards-success'), findsOneWidget);
    });

    // ── M6e closure: D-R73/D-R74/D-R75 ──────────────────────────────────
    Map<String, dynamic> status(String outcome, {String? reason}) => {
      'outcome': outcome,
      'reason': ?reason,
      'checkedAt': '2027-01-15T07:03:00.000Z',
      if (outcome == 'confirmed') ..._confirmed(),
    };
    const statusPath = '$_p1/redemptions/validations/lrv_1/status';
    Future<String?> stored() async => (await SharedPreferences.getInstance())
        .getString(PartnerPendingStore.prefsKey);
    Future<void> lostAnswer(WidgetTester t, RecordingApi api) async {
      api.on('POST $_p1/redemptions/validate', _validation());
      api.fail('POST $_p1/redemptions/confirm', 502, {'error': 'upstream'});
      await typeCode(t, '482913');
      await _tap(t, _k('prewards-confirm'));
      await t.pump(const Duration(milliseconds: 50));
    }

    apiTest('D-R75 server committed, answer lost: "Check what happened" is '
        'read-only and shows the original reference', (t, api) async {
      api.on('GET $statusPath', status('confirmed'));
      await pumpRedeem(t, api);
      await lostAnswer(t, api);
      expect(_k('prewards-pending'), findsOneWidget);
      expect(
        find.text(FFLocale().t('prewards.success.handover')),
        findsNothing,
      );
      expect(
        _k('prewards-pending-confirm'),
        findsNothing,
        reason: 'no second confirmation before asking',
      );
      await _tap(t, _k('prewards-pending-check'));
      await t.pump(const Duration(milliseconds: 50));
      expect(
        api.where('POST', '$_p1/redemptions/confirm'),
        hasLength(1),
        reason: 'the enquiry confirms nothing',
      );
      expect(api.where('GET', statusPath), hasLength(1));
      expect(t.widget<Text>(_k('prewards-reference')).data, 'FFR-7K2Q9M');
      expect(await stored(), isNull);
    });

    apiTest('D-R75 first request never arrived: not recorded; repeated checks '
        'send no confirmation; "Confirm redemption now" reuses the key', (
      t,
      api,
    ) async {
      api.on('GET $statusPath', status('not_recorded'));
      await pumpRedeem(t, api);
      await lostAnswer(t, api);
      for (var i = 0; i < 3; i++) {
        await _tap(t, _k('prewards-pending-check'));
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(api.where('GET', statusPath), hasLength(3));
      expect(api.where('POST', '$_p1/redemptions/confirm'), hasLength(1));
      expect(
        find.text(FFLocale().t('prewards.status.notRecorded')),
        findsOneWidget,
      );
      api.heal('POST $_p1/redemptions/confirm');
      api.on('POST $_p1/redemptions/confirm', _confirmed());
      await _tap(t, _k('prewards-pending-confirm'));
      await t.pump(const Duration(milliseconds: 50));
      final sent = api.where('POST', '$_p1/redemptions/confirm');
      expect(sent, hasLength(2));
      expect(sent[1].b['idempotencyKey'], sent[0].b['idempotencyKey']);
      expect(_k('prewards-success'), findsOneWidget);
    });

    for (final (outcome, reason, text) in [
      ('processing', null, 'prewards.status.processing'),
      ('validation_expired', null, 'prewards.status.expired'),
      ('refused', 'already_redeemed', 'prewards.error.already_redeemed'),
      ('refused', 'validation_ended', 'prewards.error.validation_ended'),
    ]) {
      apiTest('D-R75 $outcome ${reason ?? ''}: never "hand over"', (
        t,
        api,
      ) async {
        api.on('GET $statusPath', status(outcome, reason: reason));
        await pumpRedeem(t, api);
        await lostAnswer(t, api);
        await _tap(t, _k('prewards-pending-check'));
        await t.pump(const Duration(milliseconds: 50));
        expect(find.textContaining(FFLocale().t(text)), findsOneWidget);
        expect(
          find.text(FFLocale().t('prewards.success.handover')),
          findsNothing,
        );
        expect(await stored(), outcome == 'processing' ? isNotNull : isNull);
      });
    }

    apiTest('D-R75 unable to establish status: keep the record, say so; a '
        'removed permission ends recovery', (t, api) async {
      api.fail('GET $statusPath', 503, {'error': 'loyalty_unavailable'});
      await pumpRedeem(t, api, user: _staff);
      await lostAnswer(t, api);
      await _tap(t, _k('prewards-pending-check'));
      await t.pump(const Duration(milliseconds: 50));
      expect(find.text(FFLocale().t('prewards.status.unable')), findsOneWidget);
      expect(await stored(), isNotNull);
      api.heal('GET $statusPath');
      api.fail('GET $statusPath', 403, {'error': 'not_allowed'});
      await _tap(t, _k('prewards-pending-check'));
      await t.pump(const Duration(milliseconds: 50));
      expect(_k('prewards-no-handover'), findsOneWidget);
      expect(find.text(FFLocale().t('prewards.permChanged')), findsOneWidget);
      expect(await stored(), isNull);
    });

    apiTest('D-R74 the app is closed while confirming: on reopening the same '
        'person sees it first; the record holds no code or member', (
      t,
      api,
    ) async {
      api.on('GET $statusPath', status('confirmed'));
      await pumpRedeem(t, api, user: _staff);
      await lostAnswer(t, api);
      final raw = await stored();
      expect(raw, isNotNull);
      expect(raw, isNot(contains('482913')));
      expect(raw, isNot(contains('Esther')));
      expect(raw, isNot(contains('smoothie')));
      final rec = PartnerPendingConfirm.tryParse(jsonDecode(raw!));
      expect(rec?.userId, 'usr_stf');
      expect(rec?.gymId, _g1);
      expect(rec?.validationId, 'lrv_1');
      // Process ends (the page and its memory are gone), then the app opens.
      await t.pumpWidget(const SizedBox());
      await t.pump();
      api.clear();
      await pumpRedeem(t, api, user: _staff);
      await t.pump(const Duration(milliseconds: 50));
      expect(_k('prewards-pending'), findsOneWidget);
      expect(
        find.text(FFLocale().t('prewards.pending.recovered')),
        findsOneWidget,
      );
      expect(
        api.sent('POST', '$_p1/redemptions/confirm'),
        isFalse,
        reason: 'nothing is sent on its own after a restart',
      );
      await _tap(t, _k('prewards-pending-check'));
      await t.pump(const Duration(milliseconds: 50));
      expect(t.widget<Text>(_k('prewards-reference')).data, 'FFR-7K2Q9M');
      expect(api.sent('POST', '$_p1/redemptions/confirm'), isFalse);
    });

    apiTest('D-R73/D-R74 another account on the device never sees it; '
        'signing out removes it', (t, api) async {
      await pumpRedeem(t, api, user: _staff);
      await lostAnswer(t, api);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      await pumpRedeem(t, api, user: _owner);
      await t.pump(const Duration(milliseconds: 50));
      expect(_k('prewards-pending'), findsNothing);
      expect(await stored(), isNotNull, reason: 'still the first person\'s');
      final auth = AuthState(ApiClient(baseUrl: 'http://fixtures.local'));
      await auth.signIn('token', Map<String, dynamic>.from(_staff));
      await auth.signOut();
      expect(await stored(), isNull);
    });

    apiTest('D-R74 expired (over ten minutes), future-dated and malformed '
        'records are removed and never offered', (t, api) async {
      final now = DateTime.utc(2027, 1, 15, 7);
      for (final raw in [
        jsonEncode(
          PartnerPendingConfirm(
            userId: 'usr_own',
            gymId: _g1,
            validationId: 'lrv_1',
            idempotencyKey: 'prd_1',
            at: now.subtract(const Duration(minutes: 11)),
          ).toJson(),
        ),
        jsonEncode(
          PartnerPendingConfirm(
            userId: 'usr_own',
            gymId: _g1,
            validationId: 'lrv_1',
            idempotencyKey: 'prd_1',
            at: now.add(const Duration(hours: 2)),
          ).toJson(),
        ),
        '{not json',
        jsonEncode({
          'v': 1,
          'userId': 'usr_own',
          'gymId': _g1,
          'validationId': 'lrv_1',
          'idempotencyKey': 'prd_1',
          'at': 1,
          'code': '123456',
        }),
        jsonEncode({
          'gymId': _g1,
          'validationId': 'lrv_1',
          'idempotencyKey': 'prd_1',
          'at': 1,
        }),
      ]) {
        SharedPreferences.setMockInitialValues({
          PartnerPendingStore.prefsKey: raw,
        });
        expect(
          await PartnerPendingStore.read('usr_own', _g1, now: now),
          isNull,
        );
        expect(await stored(), isNull, reason: raw);
      }
      final ok = PartnerPendingConfirm(
        userId: 'usr_own',
        gymId: _g1,
        validationId: 'lrv_1',
        idempotencyKey: 'prd_1',
        at: now,
      );
      await PartnerPendingStore.write(ok);
      expect(
        (await PartnerPendingStore.read(
          'usr_own',
          _g1,
          now: now.add(const Duration(minutes: 9)),
        ))?.validationId,
        'lrv_1',
      );
      expect(await PartnerPendingStore.read('usr_own', _g2, now: now), isNull);
      expect(
        await PartnerPendingStore.elsewhere('usr_own', _g2, now: now),
        isTrue,
      );
      expect(await PartnerPendingStore.read('usr_stf', _g1, now: now), isNull);
    });

    apiTest('D-R73 a gym change while unanswered: nothing under the new gym, '
        'nothing cancelled; offered again at the original gym', (t, api) async {
      api.on('GET $statusPath', status('confirmed'));
      await pumpRedeem(t, api);
      await lostAnswer(t, api);
      await _tap(t, _k('prewards-gym-change'));
      await t.pumpAndSettle();
      await _tap(t, _k('prewards-gym-$_g2'));
      await t.pump(const Duration(milliseconds: 300));
      expect(_k('prewards-pending'), findsNothing);
      expect(
        find.textContaining(FFLocale().t('prewards.pending.movedAway')),
        findsOneWidget,
      );
      expect(
        api.sent('POST', '$_p1/redemptions/validations/lrv_1/cancel'),
        isFalse,
      );
      expect(await stored(), isNotNull);
      await _tap(t, _k('prewards-gym-change'));
      await t.pumpAndSettle();
      await _tap(t, _k('prewards-gym-$_g1'));
      await t.pump(const Duration(milliseconds: 300));
      expect(_k('prewards-pending'), findsOneWidget);
      await _tap(t, _k('prewards-pending-check'));
      await t.pump(const Duration(milliseconds: 50));
      expect(t.widget<Text>(_k('prewards-reference')).data, 'FFR-7K2Q9M');
    });

    apiTest('D-R73 a late validation answer after a gym change is dropped and '
        'that check ended at its own gym', (t, api) async {
      api.on('POST $_p1/redemptions/validate', _validation());
      final hold = api.hold('POST $_p1/redemptions/validate');
      await pumpRedeem(t, api);
      await typeCode(t, '482913');
      await _tap(t, _k('prewards-gym-change'));
      await t.pump(const Duration(milliseconds: 500));
      await _tap(t, _k('prewards-gym-$_g2'));
      await t.pump(const Duration(milliseconds: 300));
      hold.complete();
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(_k('prewards-validation'), findsNothing);
      expect(
        api.sent('POST', '$_p1/redemptions/validations/lrv_1/cancel'),
        isTrue,
      );
      expect(
        t.widget<Text>(_k('prewards-gym-name')).data,
        'Stone Town Strength',
      );
    });

    apiTest('D-R65 a membership QR or event ticket is refused on the device; '
        'repeated frames check once', (t, api) async {
      api.on('POST $_p1/redemptions/validate', _validation());
      final cam = await pumpRedeem(t, api);
      expect(_k('fake-camera'), findsOneWidget);
      cam.scan('usr_ab12.5678901.Zx9-_q1');
      await t.pump();
      expect(
        find.textContaining(FFLocale().t('prewards.error.membership_qr')),
        findsOneWidget,
      );
      cam.scan('FFEV1:evt_1:t');
      await t.pump();
      expect(
        find.textContaining(FFLocale().t('prewards.error.event_ticket')),
        findsOneWidget,
      );
      expect(api.requests.where((r) => r.method == 'POST'), isEmpty);
      // The same reward QR in several frames: one check.
      cam.scan('ffr1.TOKEN');
      cam.scan('ffr1.TOKEN');
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      final v = api.only('POST', '$_p1/redemptions/validate');
      expect(v.body, {'token': 'ffr1.TOKEN'});
      expect(_k('prewards-validation'), findsOneWidget);
    });

    for (final (status, code, key, ref) in [
      (422, 'invalid_code', 'prewards.error.invalid_code', null),
      (409, 'code_expired', 'prewards.error.code_expired', null),
      (409, 'already_redeemed', 'prewards.error.already_redeemed', 'FFR-1'),
      (409, 'reward_held', 'prewards.error.reward_held', null),
      (409, 'redemption_paused', 'prewards.error.redemption_paused', null),
      (429, 'rate_limited', 'prewards.error.rate_limited', null),
      (403, 'not_allowed', 'prewards.error.not_allowed', null),
      (503, 'redemption_not_configured', 'prewards.error.unavailable', null),
    ]) {
      apiTest('refused ($code): staff are told why; nothing is used', (
        t,
        api,
      ) async {
        api.fail('POST $_p1/redemptions/validate', status, {
          'error': code,
          'reference': ?ref,
        });
        await pumpRedeem(t, api);
        await typeCode(t, '482913');
        expect(find.textContaining(FFLocale().t(key)), findsOneWidget);
        if (ref != null) expect(find.textContaining(ref), findsOneWidget);
        expect(_k('prewards-validation'), findsNothing);
        expect(api.sent('POST', '$_p1/redemptions/confirm'), isFalse);
      });
    }

    apiTest('permission removed during confirm: refused, never success', (
      t,
      api,
    ) async {
      api.on('POST $_p1/redemptions/validate', _validation());
      api.fail('POST $_p1/redemptions/confirm', 403, {'error': 'not_allowed'});
      await pumpRedeem(t, api, user: _staff);
      await typeCode(t, '482913');
      await _tap(t, _k('prewards-confirm'));
      expect(_k('prewards-success'), findsNothing);
      expect(
        find.textContaining(FFLocale().t('prewards.error.not_allowed')),
        findsOneWidget,
      );
    });

    apiTest('another staff member confirmed first: already redeemed', (
      t,
      api,
    ) async {
      api.on('POST $_p1/redemptions/validate', _validation());
      api.fail('POST $_p1/redemptions/confirm', 409, {
        'error': 'already_redeemed',
        'reference': 'FFR-OTHER',
      });
      await pumpRedeem(t, api);
      await typeCode(t, '482913');
      await _tap(t, _k('prewards-confirm'));
      expect(_k('prewards-success'), findsNothing);
      expect(find.textContaining('FFR-OTHER'), findsOneWidget);
    });

    apiTest('D-R62 reward unavailable: reason required, note for other, '
        'nothing redeemed', (t, api) async {
      api.on('POST $_p1/redemptions/validate', _validation());
      api.on('POST $_p1/redemptions/validations/lrv_1/unavailable', {
        'exception': {'id': 'lfx_1', 'reason': 'other'},
        'validation': {'id': 'lrv_1', 'endReason': 'reward_unavailable'},
      });
      await pumpRedeem(t, api);
      await typeCode(t, '482913');
      await _tap(t, _k('prewards-unavailable'));
      expect(find.text(FFLocale().t('prewards.unav.body')), findsOneWidget);
      await _tap(t, _k('prewards-unav-send'));
      expect(
        api.sent('POST', '$_p1/redemptions/validations/lrv_1/unavailable'),
        isFalse,
      );
      await _tap(t, _k('prewards-reason-other'));
      await _tap(t, _k('prewards-unav-send'));
      expect(
        find.text(FFLocale().t('prewards.unav.noteRequired')),
        findsOneWidget,
      );
      await t.enterText(_k('prewards-note'), 'Blender broken');
      await _tap(t, _k('prewards-unav-send'));
      final r = api.only(
        'POST',
        '$_p1/redemptions/validations/lrv_1/unavailable',
      );
      expect(r.body, {'reason': 'other', 'note': 'Blender broken'});
      expect(_k('prewards-unav-done'), findsOneWidget);
      expect(api.sent('POST', '$_p1/redemptions/confirm'), isFalse);
      expect(
        find.text(FFLocale().t('prewards.success.handover')),
        findsNothing,
      );
    });

    apiTest('cancel ends the validation on the server; nothing redeemed', (
      t,
      api,
    ) async {
      api.on('POST $_p1/redemptions/validate', _validation());
      api.on('POST $_p1/redemptions/validations/lrv_1/cancel', {
        'validation': {'id': 'lrv_1', 'endReason': 'cancelled'},
      });
      await pumpRedeem(t, api);
      await typeCode(t, '482913');
      await _tap(t, _k('prewards-cancel'));
      expect(_k('prewards-ended'), findsOneWidget);
      expect(find.text(FFLocale().t('prewards.cancelled')), findsOneWidget);
      expect(
        api.sent('POST', '$_p1/redemptions/validations/lrv_1/cancel'),
        isTrue,
      );
      expect(api.sent('POST', '$_p1/redemptions/confirm'), isFalse);
      await _tap(t, _k('prewards-again'));
      expect(_k('prewards-mode'), findsOneWidget);
    });

    apiTest('an expired validation needs a fresh check; confirm is not sent', (
      t,
      api,
    ) async {
      var now = DateTime.utc(2030, 1, 1);
      api.on('POST $_p1/redemptions/validate', _validation(ttl: 5));
      await pumpRedeem(t, api, clock: () => now);
      await typeCode(t, '482913');
      expect(_k('prewards-validation'), findsOneWidget);
      now = now.add(const Duration(seconds: 6));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(milliseconds: 50));
      expect(_k('prewards-ended'), findsOneWidget);
      expect(_k('prewards-confirm'), findsNothing);
      expect(api.sent('POST', '$_p1/redemptions/confirm'), isFalse);
    });

    apiTest('the server says the validation ended: fresh check needed', (
      t,
      api,
    ) async {
      api.on('POST $_p1/redemptions/validate', _validation());
      api.fail('POST $_p1/redemptions/confirm', 409, {
        'error': 'validation_expired',
      });
      await pumpRedeem(t, api);
      await typeCode(t, '482913');
      await _tap(t, _k('prewards-confirm'));
      expect(_k('prewards-ended'), findsOneWidget);
      expect(_k('prewards-success'), findsNothing);
    });

    apiTest('D-R64 changing gym cancels the open validation; the next check '
        'goes to the new gym', (t, api) async {
      api.on('POST $_p1/redemptions/validate', _validation());
      api.on('POST $_p1/redemptions/validations/lrv_1/cancel', {
        'validation': {'id': 'lrv_1'},
      });
      api.on('POST $_p2/redemptions/validate', _validation(id: 'lrv_2'));
      await pumpRedeem(t, api);
      await typeCode(t, '482913');
      await _tap(t, _k('prewards-gym-change'));
      await t.pumpAndSettle();
      await _tap(t, _k('prewards-gym-$_g2'));
      await t.pumpAndSettle();
      expect(
        t.widget<Text>(_k('prewards-gym-name')).data,
        'Stone Town Strength',
      );
      expect(
        find.textContaining(FFLocale().t('prewards.gym.changed')),
        findsOneWidget,
      );
      expect(
        api.sent('POST', '$_p1/redemptions/validations/lrv_1/cancel'),
        isTrue,
      );
      await typeCode(t, '482913');
      expect(api.sent('POST', '$_p2/redemptions/validate'), isTrue);
      await _tap(t, _k('prewards-confirm'));
      expect(api.where('POST', '$_p1/redemptions/confirm'), isEmpty);
      expect(api.sent('POST', '$_p2/redemptions/confirm'), isTrue);
    });

    for (final lang in ['en', 'sw']) {
      apiTest('M6D.9 ($lang) small screen and large text: no overflow', (
        t,
        api,
      ) async {
        api.on('POST $_p1/redemptions/validate', _validation());
        api.on('POST $_p1/redemptions/confirm', _confirmed());
        final errors = await captureFlutterErrors(() async {
          await pumpRedeem(
            t,
            api,
            lang: lang,
            size: const Size(320, 1800),
            textScale: 2,
          );
          await _tap(t, find.text(FFLocale.text('prewards.redeem.manual')));
          await t.enterText(_k('prewards-code'), '482913');
          await _tap(t, _k('prewards-check'));
          await _tap(t, _k('prewards-confirm'));
        });
        expect(errors, isEmpty);
        expect(_k('prewards-success'), findsOneWidget);
      });
    }

    apiTest('screen reader: the countdown is a live region and the camera is '
        'labelled', (t, api) async {
      final semantics = t.ensureSemantics();
      api.on('POST $_p1/redemptions/validate', _validation());
      await pumpRedeem(t, api);
      expect(
        find.bySemanticsLabel(FFLocale().t('prewards.redeem.cameraLabel')),
        findsOneWidget,
      );
      await typeCode(t, '482913');
      expect(
        find.bySemanticsLabel(RegExp(r'minutes .* seconds left to confirm')),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  group('M6D.6 history', () {
    apiTest('D-R72 the server searches the whole history: exact reference '
        'only (a partial one is not sent); no match says so', (t, api) async {
      api.onCall('GET $_p1/redemptions', (r) {
        if (r.q['reference'] == 'FFR-7K2Q9M') {
          return {
            'redemptions': [_row('FFR-7K2Q9M')],
            'nextBefore': null,
          };
        }
        if (r.q['reference'] != null) {
          return {'redemptions': [], 'nextBefore': null};
        }
        return {'redemptions': [], 'nextBefore': null};
      });
      await pumpPage(
        t,
        api,
        PartnerRewardHistoryPage(gymId: _g1, now: DateTime.utc(2030)),
        user: _staff,
        keepRequests: true,
      );
      expect(_k('prewards-history-empty'), findsOneWidget);
      final before = api.where('GET', '$_p1/redemptions').length;
      await t.enterText(_k('prewards-history-search'), 'FFR-7K');
      await _tap(t, _k('prewards-history-search-go'));
      expect(
        find.text(FFLocale().t('prewards.history.refHint')),
        findsOneWidget,
      );
      expect(api.where('GET', '$_p1/redemptions'), hasLength(before));
      await t.enterText(_k('prewards-history-search'), ' ffr-7k2q9m ');
      await _tap(t, _k('prewards-history-search-go'));
      await t.pumpAndSettle();
      expect(
        api.where('GET', '$_p1/redemptions').last.q['reference'],
        'FFR-7K2Q9M',
      );
      expect(_k('prewards-row-FFR-7K2Q9M'), findsOneWidget);
      await t.enterText(_k('prewards-history-search'), 'FFR-000000');
      await _tap(t, _k('prewards-history-search-go'));
      await t.pumpAndSettle();
      expect(find.text(FFLocale().t('prewards.history.none')), findsOneWidget);
      await _tap(t, _k('prewards-history-clear'));
      await t.pumpAndSettle();
      expect(
        api.where('GET', '$_p1/redemptions').last.q.containsKey('reference'),
        isFalse,
      );
    });

    apiTest('pages, filters, and offers a correction only inside the window', (
      t,
      api,
    ) async {
      api.onCall('GET $_p1/redemptions', (r) {
        if (r.q['before'] != null) {
          return {
            'redemptions': [_row('FFR-3', windowEnds: '2000-01-01T00:00:00Z')],
            'nextBefore': null,
          };
        }
        if (r.q['status'] == 'corrected') {
          return {
            'redemptions': [_row('FFR-C', status: 'corrected')],
            'nextBefore': null,
          };
        }
        return {
          'redemptions': [_row('FFR-1'), _row('FFR-2', windowEnds: null)],
          'nextBefore': '2027-01-15T07:01:00.000Z|FFR-2',
        };
      });
      await pumpPage(
        t,
        api,
        PartnerRewardHistoryPage(gymId: _g1, now: DateTime.utc(2030)),
        user: _owner,
        keepRequests: true,
      );
      expect(_k('prewards-row-FFR-1'), findsOneWidget);
      expect(_k('prewards-correct-FFR-1'), findsOneWidget);
      expect(_k('prewards-correct-FFR-2'), findsNothing);
      await _tap(t, _k('prewards-history-more'));
      await t.pumpAndSettle();
      expect(
        api.where('GET', '$_p1/redemptions').last.q['before'],
        '2027-01-15T07:01:00.000Z|FFR-2',
      );
      expect(_k('prewards-row-FFR-3'), findsOneWidget);
      expect(_k('prewards-correct-FFR-3'), findsNothing);
      await _tap(t, _k('prewards-filter-corrected'));
      await t.pumpAndSettle();
      expect(_k('prewards-row-FFR-C'), findsOneWidget);
      expect(_k('prewards-row-FFR-1'), findsNothing);
      expect(
        find.text(FFLocale().t('prewards.history.corrected')),
        findsWidgets,
      );
    });

    apiTest('M6D.10 history still opens when redeeming is unavailable', (
      t,
      api,
    ) async {
      api.fail('GET $_p1/redemptions', 404, {'error': 'feature_disabled'});
      await pumpPage(
        t,
        api,
        const PartnerRewardHistoryPage(gymId: _g1),
        user: _owner,
      );
      expect(
        find.text(FFLocale().t('prewards.error.historyUnavailable')),
        findsOneWidget,
      );
    });

    apiTest('report-a-mistake lists only what can still be corrected', (
      t,
      api,
    ) async {
      api.on('GET $_p1/redemptions', {
        'redemptions': [
          _row('FFR-1'),
          _row('FFR-OLD', windowEnds: '2000-01-01T00:00:00Z'),
        ],
        'nextBefore': null,
      });
      await pumpPage(
        t,
        api,
        PartnerRewardHistoryPage(
          gymId: _g1,
          pickMistake: true,
          now: DateTime.utc(2030),
        ),
        user: _owner,
        keepRequests: true,
      );
      expect(api.only('GET', '$_p1/redemptions').q['status'], 'effective');
      expect(_k('prewards-row-FFR-1'), findsOneWidget);
      expect(_k('prewards-row-FFR-OLD'), findsNothing);
      expect(find.text(FFLocale().t('prewards.corr.intro')), findsOneWidget);
    });
  });

  group('M6D.7 correction request', () {
    apiTest('reason, explanation and confirmation; FitFlex decides; a retry '
        'reuses the key', (t, api) async {
      var calls = 0;
      api.onCall('POST $_p1/redemptions/FFR-1/correction-request', (_) {
        calls++;
        if (calls == 1) throw Exception('network');
        return {'case': _case()};
      });
      await pumpPage(
        t,
        api,
        const PartnerRewardCorrectionPage(gymId: _g1, reference: 'FFR-1'),
        user: _staff,
        size: const Size(400, 1600),
        keepRequests: true,
        extraRoutes: _routes([]),
      );
      expect(find.text(FFLocale().t('prewards.corr.intro')), findsOneWidget);
      await _tap(t, _k('prewards-corr-wrong_member'));
      await t.enterText(_k('prewards-corr-text'), 'Wrong person at the desk');
      await _tap(t, _k('prewards-corr-send'));
      expect(
        find.text(FFLocale().t('prewards.corr.confirmNeeded')),
        findsOneWidget,
      );
      await _tap(t, _k('prewards-corr-confirm'));
      await _tap(t, _k('prewards-corr-send'));
      await t.pumpAndSettle();
      expect(_k('prewards-corr-error'), findsOneWidget);
      expect(find.text('Wrong person at the desk'), findsOneWidget);
      await _tap(t, _k('prewards-corr-send'));
      await t.pumpAndSettle();
      final sent = api.where(
        'POST',
        '$_p1/redemptions/FFR-1/correction-request',
      );
      expect(sent.length, greaterThanOrEqualTo(2));
      expect(sent.map((r) => r.b['idempotencyKey']).toSet(), hasLength(1));
      expect(sent.last.b['reason'], 'wrong_member');
      expect(_k('prewards-corr-sent'), findsOneWidget);
      expect(find.textContaining('lrk_1'), findsOneWidget);
      expect(
        find.textContaining(FFLocale().t('prewards.case.noReverse')),
        findsOneWidget,
      );
    });

    apiTest('outside the window: told plainly, member rights kept', (
      t,
      api,
    ) async {
      api.fail('POST $_p1/redemptions/FFR-1/correction-request', 409, {
        'error': 'correction_window_closed',
      });
      await pumpPage(
        t,
        api,
        const PartnerRewardCorrectionPage(gymId: _g1, reference: 'FFR-1'),
        user: _owner,
        size: const Size(400, 1600),
      );
      await _tap(t, _k('prewards-corr-other'));
      await t.enterText(_k('prewards-corr-text'), 'Mistake');
      await _tap(t, _k('prewards-corr-confirm'));
      await _tap(t, _k('prewards-corr-send'));
      await t.pumpAndSettle();
      expect(_k('prewards-corr-closed'), findsOneWidget);
    });
  });

  group('M6D.8 cases', () {
    apiTest('list: requests only shows what this gym asked for', (
      t,
      api,
    ) async {
      api.on('GET $_p1/redemption-cases', {
        'cases': [
          _case(),
          _case(
            id: 'lrk_2',
            status: 'information_needed',
            submissions: [],
            info: {'at': '2027-01-15T09:00:00.000Z', 'message': 'Who?'},
          ),
        ],
      });
      await pumpPage(
        t,
        api,
        const PartnerRewardCasesPage(gymId: _g1, requestsOnly: true),
        user: _owner,
      );
      expect(_k('prewards-case-lrk_1'), findsOneWidget);
      expect(_k('prewards-case-lrk_2'), findsNothing);
    });

    apiTest('all cases, with status words', (t, api) async {
      api.on('GET $_p1/redemption-cases', {
        'cases': [
          _case(),
          _case(id: 'lrk_2', status: 'information_needed', submissions: []),
        ],
      });
      await pumpPage(
        t,
        api,
        const PartnerRewardCasesPage(gymId: _g1),
        user: _owner,
      );
      expect(_k('prewards-case-lrk_1'), findsOneWidget);
      expect(_k('prewards-case-lrk_2'), findsOneWidget);
      expect(
        find.text(FFLocale().t('prewards.case.status.information_needed')),
        findsOneWidget,
      );
    });

    apiTest('case: FitFlex asks, the gym answers; the timeline grows', (
      t,
      api,
    ) async {
      var answered = false;
      api.onCall(
        'GET $_p1/redemption-cases/lrk_1',
        (_) => {
          'case': _case(
            status: 'information_needed',
            info: {
              'at': '2027-01-15T09:00:00.000Z',
              'message': 'Who handed it over?',
            },
          ),
        },
      );
      api.onCall('POST $_p1/redemption-cases/lrk_1/information', (_) {
        answered = true;
        return {
          'case': _case(
            status: 'in_review',
            submissions: [
              {
                'kind': 'correction_request',
                'reason': 'wrong_member',
                'explanation': 'x',
                'at': '2027-01-15T07:05:00.000Z',
              },
              {
                'kind': 'information',
                'explanation': 'Demo R. at reception',
                'at': '2027-01-15T10:00:00.000Z',
              },
            ],
          ),
        };
      });
      await pumpPage(
        t,
        api,
        const PartnerRewardCasePage(gymId: _g1, caseId: 'lrk_1'),
        user: _owner,
        size: const Size(400, 1800),
      );
      expect(_k('prewards-case-ask'), findsOneWidget);
      expect(find.text('Who handed it over?'), findsOneWidget);
      expect(_k('prewards-event-information_requested'), findsOneWidget);
      await t.enterText(_k('prewards-case-reply'), 'Demo R. at reception');
      await _tap(t, _k('prewards-case-reply-send'));
      await t.pumpAndSettle();
      expect(answered, isTrue);
      expect(_k('prewards-case-notice'), findsOneWidget);
      expect(_k('prewards-case-ask'), findsNothing);
      expect(_k('prewards-event-information'), findsOneWidget);
      expect(
        find.text(FFLocale().t('prewards.case.status.in_review')),
        findsOneWidget,
      );
    });

    apiTest('decided: outcome, FitFlex message, and a one-time appeal', (
      t,
      api,
    ) async {
      api.on('GET $_p1/redemption-cases/lrk_1', {
        'case': _case(
          status: 'resolved',
          outcome: 'redemption_stands',
          appeal: {
            'allowed': true,
            'deadline': '2027-01-23T08:00:00.000Z',
            'reason': null,
            'appealCaseIds': [],
          },
        ),
      });
      api.on('POST $_p1/redemption-cases/lrk_1/appeal', {
        'case': _case(id: 'lrk_9', kind: 'appeal'),
      });
      final seen = <String>[];
      await pumpPage(
        t,
        api,
        const PartnerRewardCasePage(gymId: _g1, caseId: 'lrk_1'),
        user: _owner,
        size: const Size(400, 1800),
        keepRequests: true,
        extraRoutes: _routes(seen),
      );
      expect(_k('prewards-case-outcome'), findsOneWidget);
      expect(
        find.text(FFLocale().t('prewards.case.outcome.redemption_stands')),
        findsOneWidget,
      );
      expect(find.text('We checked the camera log.'), findsOneWidget);
      await _tap(t, _k('prewards-case-appeal'));
      await t.enterText(_k('prewards-case-appeal-text'), 'short');
      await _tap(t, _k('prewards-case-appeal-send'));
      expect(api.sent('POST', '$_p1/redemption-cases/lrk_1/appeal'), isFalse);
      await t.enterText(
        _k('prewards-case-appeal-text'),
        'New evidence: receipt book page 14',
      );
      await _tap(t, _k('prewards-case-appeal-send'));
      await t.pumpAndSettle();
      expect(api.sent('POST', '$_p1/redemption-cases/lrk_1/appeal'), isTrue);
      expect(seen.last, contains('lrk_9'));
    });

    apiTest('restored: the gym sees the correction', (t, api) async {
      api.on('GET $_p1/redemption-cases/lrk_1', {
        'case': _case(status: 'resolved', outcome: 'reward_restored'),
      });
      await pumpPage(
        t,
        api,
        const PartnerRewardCasePage(gymId: _g1, caseId: 'lrk_1'),
        user: _owner,
        size: const Size(400, 1800),
      );
      expect(
        find.text(FFLocale().t('prewards.case.outcome.reward_restored')),
        findsWidgets,
      );
      expect(_k('prewards-case-appeal'), findsNothing);
    });

    apiTest('M6D.10 cases still open while redeeming is unavailable; cases '
        'unavailable says so', (t, api) async {
      api.fail('GET $_p1/redemption-cases', 404, {'error': 'feature_disabled'});
      await pumpPage(
        t,
        api,
        const PartnerRewardCasesPage(gymId: _g1),
        user: _owner,
      );
      expect(
        find.text(FFLocale().t('prewards.error.casesUnavailable')),
        findsOneWidget,
      );
    });
  });
}
