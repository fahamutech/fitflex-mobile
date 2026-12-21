// FitFlex Rewards (M5): My Rewards, campaign and joining, stamp card, leaving,
// history, missing stamp, check-in feedback, entry points and the flags.
//
// Contract: fitflex-functions docs/loyalty-m3-enrolment-stamps.md §3 and
// docs/loyalty-m5-member-support.md. Design:
// docs/design/rewards-m5-member-experience.md.

import 'dart:io';

import 'package:fitflexmobile/router.dart';
import 'package:fitflexmobile/screens/member/member_scan_gym_page.dart';
import 'package:fitflexmobile/screens/member/member_shell.dart';
import 'package:fitflexmobile/screens/member/rewards/member_reward_campaign_page.dart';
import 'package:fitflexmobile/screens/member/rewards/member_reward_card_page.dart';
import 'package:fitflexmobile/screens/member/rewards/member_reward_visits_page.dart';
import 'package:fitflexmobile/screens/member/rewards/member_rewards_page.dart';
import 'package:fitflexmobile/screens/member/rewards/reward_entry_points.dart';
import 'package:fitflexmobile/screens/member/rewards/reward_widgets.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/components/components.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/rewards/rewards.dart';
import 'package:fitflexmobile/shared/rewards/rewards_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'support/recording_api.dart';

const _member = {'id': 'm1', 'userType': 'member'};
Map<String, String> _bi(String en, [String? sw]) => {
  'en': en,
  'sw': sw ?? '[SW-PENDING] $en',
};

Map<String, dynamic> _terms({String id = 't1', int required = 10}) => {
  'id': id,
  'version': 1,
  'name': _bi('Visit 10 times'),
  'description': _bi('A stamp for every visit'),
  'rewardName': _bi('Complimentary smoothie', 'Smoothie ya bure'),
  'rewardDescription': _bi('One smoothie at the gym bar'),
  'rewardImageUrl': null,
  'terms': _bi('Terms text $id'),
  'stampsRequired': required,
  'rewardValidityDays': 30,
  'maxStampsPerDay': 1,
  'rewardsPerMember': 1,
  'qualifyingSources': ['member_qr_by_staff'],
  'eligibleCategories': ['direct'],
};

Map<String, dynamic> _campaign({
  String id = 'c1',
  String eligibility = 'eligible',
  String termsId = 't1',
}) => {
  'id': id,
  'gymId': 'gym_1',
  'gymName': 'Zanzibar Fitness Centre',
  'status': 'active',
  'startsAt': '2026-12-31T21:00:00.000Z',
  // Midnight EAT after 31 January.
  'endsAt': '2027-01-31T21:00:00.000Z',
  'full': false,
  'terms': _terms(id: termsId),
  'consentVersion': 'loyalty-consent-draft-1',
  'eligibility': eligibility,
};

Map<String, dynamic> _card({
  String id = 'e1',
  String campaignId = 'c1',
  String status = 'active',
  String campaignStatus = 'active',
  int stamps = 8,
  int required = 10,
  bool completed = false,
  String? reward = 'reserved',
  String? rewardExpiresAt,
  String? endReason,
  String? eligibility,
  String? gymImage,
  String? membershipNotice,
  int heldRewards = 0,
}) => {
  'enrolmentId': id,
  'campaignId': campaignId,
  'gymId': 'gym_1',
  'gymName': 'Zanzibar Fitness Centre',
  'gymImage': gymImage,
  'eligibility': eligibility,
  'membershipNotice': membershipNotice,
  'heldRewards': heldRewards,
  'campaignStatus': campaignStatus,
  'campaignStartsAt': '2026-12-31T21:00:00.000Z',
  'campaignEndsAt': '2027-01-31T21:00:00.000Z',
  'name': _bi('Visit 10 times'),
  'rewardName': _bi('Complimentary smoothie', 'Smoothie ya bure'),
  'rewardDescription': _bi('One smoothie at the gym bar'),
  'rewardImageUrl': null,
  'terms': _bi('Terms text t1'),
  'termsVersion': 1,
  'status': status,
  'periodNo': 1,
  'joinedAt': '2027-01-02T06:00:00.000Z',
  'endedAt': null,
  'endReason': endReason,
  'stamps': stamps,
  'stampsRequired': required,
  'remaining': required - stamps < 0 ? 0 : required - stamps,
  // 23:30 UTC is already the next day in East Africa.
  'lastQualifyingVisitAt': stamps == 0 ? null : '2027-01-14T23:30:00.000Z',
  'completed': completed,
  'completedAt': null,
  'reward': reward == null
      ? null
      : {'status': reward, 'issuedAt': null, 'expiresAt': rewardExpiresAt},
};

void _seedHome(
  RecordingApi api, {
  List<Object?> cards = const [],
  List<Object?> campaigns = const [],
}) {
  api.on('GET /me/loyalty/cards', {'cards': cards});
  api.on('GET /me/loyalty/campaigns', {'campaigns': campaigns});
}

List<RouteBase> _routes(List<String> seen) => [
  GoRoute(
    path: '/member/rewards/cards/:id',
    builder: (_, s) {
      seen.add(s.matchedLocation);
      return const Scaffold(body: Text('ROUTE-CARD'));
    },
  ),
  GoRoute(
    path: '/member/rewards/campaigns/:id',
    builder: (_, s) => const Scaffold(body: Text('ROUTE-CAMPAIGN')),
  ),
  GoRoute(
    path: '/member/gyms/:id',
    builder: (_, s) => const Scaffold(body: Text('ROUTE-GYM')),
  ),
];

Finder _button(String key) => find.byKey(Key(key));
bool _enabled(WidgetTester t, String key) =>
    t.widget<FFButton>(_button(key)).onPressed != null;

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() => debugLoyaltyRewardsOverride = true);
  tearDown(() => debugLoyaltyRewardsOverride = null);

  group('rules', () {
    test('placeholder Swahili reads in English; real Swahili is used', () {
      expect(RewardText.from(_bi('Towel')).of('sw'), 'Towel');
      expect(RewardText.from(_bi('Towel', 'Taulo')).of('sw'), 'Taulo');
      expect(RewardText.from(null).of('en'), '');
    });

    test('dates are East Africa Time and an end shows its last full day', () {
      expect(
        rewardDate(DateTime.parse('2027-01-14T23:30:00Z'), 'en'),
        contains('15'),
      );
      expect(
        rewardLastDay(DateTime.parse('2027-01-31T21:00:00Z'), 'en'),
        contains('31'),
      );
    });

    test('every card state; completed is never "ready"', () {
      RewardCardState s(Map<String, dynamic> j, [String? e]) =>
          RewardCard.fromJson(j)!.state(eligibility: e);
      expect(s(_card()), RewardCardState.collecting);
      expect(
        s(_card(), 'membership_expired'),
        RewardCardState.membershipExpired,
      );
      expect(s(_card(campaignStatus: 'paused')), RewardCardState.paused);
      expect(s(_card(), 'campaign_expired'), RewardCardState.closing);
      // O-1: an ended Pass shows only on a card still collecting; it never
      // hides a completed card or a ready reward (redemption is not blocked).
      final ended = _card(membershipNotice: 'pass_ended');
      expect(s(ended), RewardCardState.passEnded);
      expect(s(ended, 'already_enrolled'), RewardCardState.passEnded);
      expect(s(ended, 'campaign_expired'), RewardCardState.closing);
      expect(
        s(_card(membershipNotice: 'pass_ended', campaignStatus: 'paused')),
        RewardCardState.paused,
      );
      expect(
        s(_card(membershipNotice: 'pass_ended', stamps: 10, completed: true)),
        RewardCardState.completed,
      );
      expect(
        s(_card(membershipNotice: 'pass_ended', reward: 'issued')),
        RewardCardState.ready,
      );
      expect(
        s(_card(membershipNotice: 'something_new')),
        RewardCardState.collecting,
      );
      for (final e in [
        'programme_unavailable',
        'gym_unavailable',
        'category_excluded',
      ]) {
        expect(s(_card(), e), RewardCardState.notCounting, reason: e);
      }
      expect(s(_card(campaignStatus: 'closing')), RewardCardState.closing);
      expect(s(_card(completed: true, stamps: 10)), RewardCardState.completed);
      expect(
        s(_card(completed: true, status: 'ended', campaignStatus: 'completed')),
        RewardCardState.completed,
        reason: 'a completed card survives the end of its campaign',
      );
      expect(s(_card(reward: 'issued')), RewardCardState.ready);
      expect(s(_card(reward: 'under_review')), RewardCardState.underReview);
      expect(s(_card(reward: 'redeemed')), RewardCardState.redeemed);
      expect(s(_card(reward: 'expired')), RewardCardState.rewardExpired);
      expect(s(_card(reward: 'voided')), RewardCardState.rewardCancelled);
      expect(
        s(_card(status: 'ended', campaignStatus: 'completed')),
        RewardCardState.campaignEnded,
      );
      expect(
        s(_card(status: 'ended', campaignStatus: 'cancelled')),
        RewardCardState.campaignCancelled,
      );
      expect(s(_card(status: 'left')), RewardCardState.left);
      expect(s(_card(status: 'removed')), RewardCardState.removed);
    });

    test('all copy exists in both languages with no placeholder or code', () {
      final src = File('lib/shared/i18n.dart').readAsStringSync();
      final keys = RegExp(
        r"'(rewards\.[\w.]+)':",
      ).allMatches(src).map((m) => m.group(1)!).toList();
      final unique = keys.toSet();
      expect(keys.length, unique.length * 2, reason: 'each key in en and sw');
      final l = FFLocale();
      for (final k in unique) {
        final en = l.tIn('en', k);
        final sw = l.tIn('sw', k);
        // A3: every Rewards key has a Swahili draft: no placeholder, no
        // missing key, no English fallback (native review tracked in docs).
        expect(sw, isNot(contains('[SW')), reason: k);
        expect(sw, isNot(contains('pending review')), reason: k);
        expect(sw.trim(), isNotEmpty, reason: k);
        expect(sw, isNot(k), reason: 'missing key $k');
        if (en.split(' ').length > 3) {
          expect(sw, isNot(en), reason: 'English fallback in Swahili: $k');
        }
        final holes = RegExp(r'\{\w+\}');
        expect(
          holes.allMatches(sw).map((m) => m.group(0)).toSet(),
          holes.allMatches(en).map((m) => m.group(0)).toSet(),
          reason: k,
        );
      }
      for (final s in RewardCardState.values) {
        expect(unique, contains('rewards.state.${s.name}'));
      }
    });

    test('errors are always words, never codes', () {
      final l = FFLocale();
      for (final (status, code) in [
        (409, 'campaign_full'),
        (409, 'administrative_restriction'),
        (409, 'something_new'),
        (404, 'feature_disabled'),
        (404, 'card_not_found'),
        (422, 'validation_failed'),
        (429, 'rate_limited'),
        (503, 'loyalty_unavailable'),
      ]) {
        final text = rewardsErrorMessage(
          l,
          ApiException(status, {'error': code}),
        );
        expect(text, isNot(contains('_')), reason: code);
        expect(text.toLowerCase(), isNot(contains('administrative')));
      }
    });
  });

  group('My Rewards', () {
    apiTest('summary counts come from the cards; sections in order', (
      t,
      api,
    ) async {
      _seedHome(
        api,
        cards: [
          _card(id: 'a'),
          _card(id: 'b', campaignId: 'c2', completed: true, stamps: 10),
          _card(
            id: 'r',
            campaignId: 'c3',
            completed: true,
            reward: 'issued',
            rewardExpiresAt: '2027-01-20T09:00:00.000Z',
          ),
          _card(id: 'old', campaignId: 'c4', status: 'left'),
        ],
        campaigns: [
          _campaign(eligibility: 'already_enrolled'),
          _campaign(id: 'c9'),
        ],
      );
      await pumpPage(
        t,
        api,
        MemberRewardsPage(now: DateTime.utc(2027, 1, 15)),
        user: _member,
        size: const Size(400, 3000),
      );
      expect(find.text('1 active stamp card'), findsOneWidget);
      expect(find.text('1 completed card'), findsOneWidget);
      expect(find.text('1 reward ready'), findsOneWidget);
      expect(find.text('1 reward with less than a week left'), findsOneWidget);
      expect(find.byKey(const Key('reward-campaign-c9')), findsOneWidget);
      expect(
        find.byKey(const Key('reward-campaign-c1')),
        findsNothing,
        reason: 'already collecting for it',
      );
      expect(
        find.byKey(const Key('reward-card-old')),
        findsNothing,
        reason: 'past cards are in history',
      );
      expect(find.textContaining('edeem'), findsNothing, reason: 'no M6 yet');
    });

    apiTest('empty, unavailable, failed and recovered', (t, api) async {
      _seedHome(api);
      await pumpPage(t, api, const MemberRewardsPage(), user: _member);
      expect(find.byKey(const Key('rewards-empty')), findsOneWidget);
      expect(find.byKey(const Key('rewards-summary')), findsNothing);
      await t.pumpWidget(const SizedBox());

      api.fail('GET /me/loyalty/cards', 404, {'error': 'feature_disabled'});
      await pumpPage(t, api, const MemberRewardsPage(), user: _member);
      expect(find.byKey(const Key('rewards-unavailable')), findsOneWidget);
      await t.pumpWidget(const SizedBox());

      api.fail('GET /me/loyalty/cards', 500);
      final h = await pumpPage(
        t,
        api,
        const MemberRewardsPage(),
        user: _member,
      );
      expect(find.byKey(const Key('rewards-error')), findsOneWidget);
      api.heal('GET /me/loyalty/cards');
      await t.tap(find.text(h.tr('common.retry')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('rewards-empty')), findsOneWidget);
    });

    apiTest('history shows past cards only, with a neutral removal', (
      t,
      api,
    ) async {
      _seedHome(
        api,
        cards: [
          _card(id: 'a'),
          _card(id: 'l', status: 'left', reward: 'released'),
          _card(
            id: 'x',
            status: 'removed',
            reward: null,
            endReason: 'removed_by_fitflex',
          ),
          _card(id: 'u', reward: 'redeemed'),
        ],
      );
      await pumpPage(
        t,
        api,
        const MemberRewardsPage(historyOnly: true),
        user: _member,
        size: const Size(400, 3000),
      );
      expect(find.byKey(const Key('reward-card-a')), findsNothing);
      for (final id in ['l', 'x', 'u']) {
        expect(find.byKey(Key('reward-card-$id')), findsOneWidget);
      }
      expect(find.text('Removed by FitFlex'), findsOneWidget);
      expect(find.textContaining('fraud'), findsNothing);
    });
  });

  group('campaign and joining', () {
    Future<PageHost> open(
      WidgetTester t,
      RecordingApi api,
      List<String> seen,
    ) => pumpPage(
      t,
      api,
      const MemberRewardCampaignPage(campaignId: 'c1'),
      user: _member,
      size: const Size(400, 2400),
      extraRoutes: _routes(seen),
    );

    apiTest('rules in plain words; joining needs the member\'s own tick', (
      t,
      api,
    ) async {
      final seen = <String>[];
      api.on('GET /me/loyalty/campaigns/c1', {
        'campaign': _campaign(),
        'cards': [],
      });
      api.on('POST /me/loyalty/campaigns/c1/enrol', {
        'enrolment': _card(id: 'new', stamps: 0),
      });
      await open(t, api, seen);
      expect(find.textContaining('10 qualifying visits at'), findsOneWidget);
      expect(find.textContaining('At most 1 stamp a day'), findsOneWidget);
      expect(find.textContaining('30 days'), findsOneWidget);
      expect(find.textContaining('15000'), findsNothing);
      expect(_enabled(t, 'reward-join'), isFalse);
      await _tap(t, find.byKey(const Key('reward-accept')));
      expect(_enabled(t, 'reward-join'), isTrue);
      await _tap(t, _button('reward-join'));
      final sent = api.only('POST', '/me/loyalty/campaigns/c1/enrol');
      final body = sent.body! as Map;
      expect(body['termsId'], 't1');
      expect(body['acceptTerms'], true);
      expect(body['consentVersion'], 'loyalty-consent-draft-1');
      expect(body['idempotencyKey'], matches(r'^[\w.:-]{8,100}$'));
      expect(seen, [AppRoutes.memberRewardCard('new')]);
    });

    apiTest('two quick taps send one request', (t, api) async {
      api.on('GET /me/loyalty/campaigns/c1', {
        'campaign': _campaign(),
        'cards': [],
      });
      api.on('POST /me/loyalty/campaigns/c1/enrol', {
        'enrolment': _card(id: 'new', stamps: 0),
      });
      await open(t, api, []);
      await _tap(t, find.byKey(const Key('reward-accept')));
      final gate = api.hold('POST /me/loyalty/campaigns/c1/enrol');
      await t.ensureVisible(_button('reward-join'));
      await t.tap(_button('reward-join'));
      await t.pump();
      await t.tap(_button('reward-join'), warnIfMissed: false);
      await t.pump();
      gate.complete();
      await t.pumpAndSettle();
      expect(api.where('POST', '/me/loyalty/campaigns/c1/enrol'), hasLength(1));
    });

    apiTest('changed terms are shown and need a fresh tick and a new key', (
      t,
      api,
    ) async {
      var current = 't1';
      api.onCall(
        'GET /me/loyalty/campaigns/c1',
        (_) => {'campaign': _campaign(termsId: current), 'cards': []},
      );
      api.fail('POST /me/loyalty/campaigns/c1/enrol', 409, {
        'error': 'terms_changed',
        'termsId': 't2',
      });
      await open(t, api, []);
      await _tap(t, find.byKey(const Key('reward-accept')));
      current = 't2';
      await _tap(t, _button('reward-join'));
      expect(find.byKey(const Key('reward-terms-changed')), findsOneWidget);
      expect(find.text('Terms text t2'), findsOneWidget);
      expect(_enabled(t, 'reward-join'), isFalse, reason: 'never pre-accepted');
      api.heal('POST /me/loyalty/campaigns/c1/enrol');
      api.on('POST /me/loyalty/campaigns/c1/enrol', {
        'enrolment': _card(id: 'new'),
      });
      await _tap(t, find.byKey(const Key('reward-accept')));
      await _tap(t, _button('reward-join'));
      final sent = api
          .where('POST', '/me/loyalty/campaigns/c1/enrol')
          .map((r) => r.body! as Map)
          .toList();
      expect(sent.map((b) => b['termsId']), ['t1', 't2']);
      expect(sent[0]['idempotencyKey'], isNot(sent[1]['idempotencyKey']));
    });

    apiTest('a failed request can be retried with the same key', (
      t,
      api,
    ) async {
      api.on('GET /me/loyalty/campaigns/c1', {
        'campaign': _campaign(),
        'cards': [],
      });
      api.fail('POST /me/loyalty/campaigns/c1/enrol', 503, {
        'error': 'loyalty_unavailable',
      });
      await open(t, api, []);
      await _tap(t, find.byKey(const Key('reward-accept')));
      await _tap(t, _button('reward-join'));
      expect(find.byKey(const Key('reward-join-error')), findsOneWidget);
      await _tap(t, _button('reward-join'));
      final keys = api
          .where('POST', '/me/loyalty/campaigns/c1/enrol')
          .map((r) => (r.body! as Map)['idempotencyKey'])
          .toList();
      expect(keys, hasLength(2));
      expect(keys.toSet(), hasLength(1));
    });

    apiTest('the last place goes while reading: reason shown, no button', (
      t,
      api,
    ) async {
      var eligibility = 'eligible';
      api.onCall(
        'GET /me/loyalty/campaigns/c1',
        (_) => {'campaign': _campaign(eligibility: eligibility), 'cards': []},
      );
      api.fail('POST /me/loyalty/campaigns/c1/enrol', 409, {
        'error': 'campaign_full',
        'eligibility': 'campaign_full',
      });
      await open(t, api, []);
      await _tap(t, find.byKey(const Key('reward-accept')));
      eligibility = 'campaign_full';
      await _tap(t, _button('reward-join'));
      expect(find.text('All places are taken'), findsWidgets);
      expect(_button('reward-join'), findsNothing);
    });

    apiTest('consent wording this app does not have: no joining', (
      t,
      api,
    ) async {
      api.on('GET /me/loyalty/campaigns/c1', {
        'campaign': {..._campaign(), 'consentVersion': 'loyalty-consent-2'},
        'cards': [],
      });
      await open(t, api, []);
      expect(find.byKey(const Key('reward-update-app')), findsOneWidget);
      expect(_button('reward-join'), findsNothing);
      expect(find.byKey(const Key('reward-accept')), findsNothing);
    });

    for (final (code, label, next) in [
      ('membership_required', 'For members of this gym', 'reward-see-gym'),
      (
        'membership_expired',
        'Your membership at this gym has expired',
        'reward-see-gym',
      ),
      ('campaign_full', 'All places are taken', null),
      ('campaign_paused', 'Paused by the gym', null),
      ('campaign_expired', 'This programme has ended', null),
      ('already_rewarded', "You've already completed this one", null),
      ('administrative_restriction', 'Not available right now', null),
      ('programme_unavailable', 'Not available right now', null),
      ('a_new_code', 'Not available right now', null),
    ]) {
      apiTest('not eligible: $code', (t, api) async {
        api.on('GET /me/loyalty/campaigns/c1', {
          'campaign': _campaign(eligibility: code),
          'cards': [],
        });
        await open(t, api, []);
        expect(find.text(label), findsOneWidget);
        expect(_button('reward-join'), findsNothing);
        expect(find.byKey(const Key('reward-accept')), findsNothing);
        if (next != null) expect(_button(next), findsOneWidget);
      });
    }
  });

  group('stamp card', () {
    Future<PageHost> open(
      WidgetTester t,
      RecordingApi api, {
      String lang = 'en',
    }) => pumpPage(
      t,
      api,
      const MemberRewardCardPage(enrolmentId: 'e1'),
      user: _member,
      lang: lang,
      size: const Size(400, 2400),
    );

    void seed(
      RecordingApi api,
      Map<String, dynamic> card, {
      String eligibility = 'already_enrolled',
      List<Object?> stamps = const [],
    }) {
      api.on('GET /me/loyalty/cards', {
        'cards': [card],
      });
      api.on('GET /me/loyalty/cards/e1/stamps', {
        'enrolmentId': 'e1',
        'stamps': stamps,
      });
      api.on('GET /me/loyalty/campaigns/c1', {
        'campaign': _campaign(eligibility: eligibility),
        'cards': [card],
      });
    }

    apiTest('progress in words and stamps, EAT dates, friendly history', (
      t,
      api,
    ) async {
      seed(
        api,
        _card(),
        stamps: [
          for (final (type, why) in [
            ('earn', null),
            ('reverse', 'checkin_disputed'),
            ('restore', 'checkin_reinstated'),
          ])
            {
              'type': type,
              'delta': type == 'reverse' ? -1 : 1,
              'businessDate': '2027-01-15',
              'visitAt': null,
              'reason': why,
              'recordedAt': '2027-01-15T06:00:00.000Z',
            },
        ],
      );
      await open(t, api);
      expect(find.text('8 of 10 qualifying visits completed'), findsOneWidget);
      expect(
        find.text('2 more qualifying visits to complete your card.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.check), findsNWidgets(8));
      expect(find.byKey(const Key('stamp-open-9')), findsOneWidget);
      expect(find.textContaining('Last qualifying visit: 15'), findsOneWidget);
      expect(find.textContaining('Runs until 31'), findsOneWidget);
      expect(find.text('Stamp taken back'), findsOneWidget);
      expect(find.text('Stamp given back'), findsOneWidget);
      expect(find.textContaining('checkin_'), findsNothing);
    });

    apiTest(
      'completed: prepared, not ready; no leaving and nothing to redeem',
      (t, api) async {
        seed(api, _card(stamps: 10, completed: true));
        await open(t, api);
        expect(find.text('Card completed'), findsOneWidget);
        expect(find.textContaining('is being prepared'), findsOneWidget);
        expect(find.text('Reward ready'), findsNothing);
        expect(_button('reward-leave'), findsNothing);
        expect(find.textContaining('edeem'), findsNothing);
      },
    );

    apiTest('an expired membership keeps the stamps and says so', (
      t,
      api,
    ) async {
      seed(api, _card(eligibility: 'membership_expired'));
      await open(t, api);
      expect(find.text('Membership expired'), findsOneWidget);
      expect(find.textContaining('Your stamps are kept'), findsOneWidget);
      expect(find.text('8 of 10 qualifying visits completed'), findsOneWidget);
    });

    // A3: four ended-Pass situations, each in English and Swahili.
    final passCases =
        <String, (Map<String, dynamic>, String, String, List<String>)>{
          'pass only': (
            _card(
              eligibility: 'already_enrolled',
              membershipNotice: 'pass_ended_pass_only',
            ),
            'Only visits with an active FitFlex Pass count',
            'zenye FitFlex Pass inayotumika pekee',
            ['membership at this gym', 'uanachama katika gym hii'],
          ),
          'combined': (
            _card(
              eligibility: 'already_enrolled',
              membershipNotice: 'pass_ended',
            ),
            'or a membership at this gym',
            'au uanachama katika gym hii',
            ['Only visits', 'pekee'],
          ),
          'membership counts': (
            _card(
              eligibility: 'already_enrolled',
              membershipNotice: 'pass_ended_membership_counts',
              heldRewards: 1,
            ),
            'your membership at this gym still counts',
            'bado unahesabiwa',
            ['renew your Pass', 'huisha Pass'],
          ),
          'reward kept': (
            _card(
              completed: true,
              stamps: 10,
              reward: 'issued',
              rewardExpiresAt: '2027-02-10T21:00:00.000Z',
              membershipNotice: 'pass_ended_reward_kept',
            ),
            'this reward stays valid until its own expiry date',
            'zawadi hii bado ni halali',
            ['renew', 'huisha'],
          ),
        };
    for (final MapEntry(key: name, value: (card, en, sw, never))
        in passCases.entries) {
      for (final lang in ['en', 'sw']) {
        apiTest('A3: ended Pass, $name ($lang)', (t, api) async {
          seed(api, card);
          await open(t, api, lang: lang);
          expect(find.textContaining(lang == 'en' ? en : sw), findsOneWidget);
          for (final n in never) {
            expect(find.textContaining(n), findsNothing, reason: n);
          }
          expect(find.textContaining('[SW'), findsNothing);
          if (name == 'membership counts') {
            expect(
              find.textContaining(
                lang == 'en'
                    ? "Rewards you've already earned at this gym stay valid"
                    : 'Zawadi ulizokwisha kupata',
              ),
              findsOneWidget,
            );
          }
          if (name != 'reward kept' && name != 'membership counts') {
            expect(
              find.text(
                lang == 'en'
                    ? 'FitFlex Pass ended'
                    : 'FitFlex Pass imeisha muda',
              ),
              findsOneWidget,
            );
          }
        });
      }
    }

    apiTest('leaving: what it does first, then one confirmed request', (
      t,
      api,
    ) async {
      var status = 'active';
      seed(api, _card());
      api.onCall(
        'GET /me/loyalty/cards',
        (_) => {
          'cards': [_card(status: status, reward: 'reserved')],
        },
      );
      api.on('GET /me/loyalty/campaigns/c1/withdrawal', {
        'enrolmentId': 'e1',
        'effect': {
          'allowed': true,
          'stampsKept': 8,
          'stampsRequired': 10,
          'progressResumes': false,
          'reservationReleased': true,
        },
      });
      api.onCall('POST /me/loyalty/campaigns/c1/withdraw', (_) {
        status = 'left';
        return {'enrolment': _card(status: 'left')};
      });
      final h = await open(t, api);
      await _tap(t, _button('reward-leave'));
      for (final part in [
        'You have 8 of 10 stamps',
        'the reward kept for you, is given up',
        'start from 0',
        'already earned stay yours',
      ]) {
        expect(find.textContaining(part), findsOneWidget, reason: part);
      }
      await t.tap(find.text(h.tr('rewards.leave.stay')));
      await t.pumpAndSettle();
      expect(api.sent('POST', '/me/loyalty/campaigns/c1/withdraw'), isFalse);
      await _tap(t, _button('reward-leave'));
      await t.tap(_button('reward-leave-confirm'));
      await t.pumpAndSettle();
      expect(api.only('POST', '/me/loyalty/campaigns/c1/withdraw').body, {
        'acknowledged': true,
        'enrolmentId': 'e1',
      });
      expect(find.text('You left'), findsOneWidget);
      expect(_button('reward-leave'), findsNothing);
    });

    apiTest('leaving whose first answer was lost still ends as left', (
      t,
      api,
    ) async {
      var status = 'active';
      seed(api, _card());
      api.onCall(
        'GET /me/loyalty/cards',
        (_) => {
          'cards': [_card(status: status)],
        },
      );
      api.on('GET /me/loyalty/campaigns/c1/withdrawal', {
        'enrolmentId': 'e1',
        'effect': {'allowed': true, 'stampsKept': 8, 'stampsRequired': 10},
      });
      api.fail('POST /me/loyalty/campaigns/c1/withdraw', 404, {
        'error': 'not_enrolled',
      });
      final h = await open(t, api);
      await _tap(t, _button('reward-leave'));
      status = 'left';
      await t.tap(_button('reward-leave-confirm'));
      await t.pumpAndSettle();
      expect(h.snack("You've left the programme."), findsOneWidget);
      expect(find.text('You left'), findsOneWidget);
    });

    apiTest('completed while the page was open: leaving is refused kindly', (
      t,
      api,
    ) async {
      seed(api, _card(stamps: 9));
      api.on('GET /me/loyalty/campaigns/c1/withdrawal', {
        'enrolmentId': 'e1',
        'effect': {'allowed': false, 'code': 'card_completed'},
      });
      await open(t, api);
      await _tap(t, _button('reward-leave'));
      expect(find.byKey(const Key('reward-leave-confirm')), findsNothing);
      expect(find.textContaining('Your card is complete'), findsOneWidget);
      expect(api.sent('POST', '/me/loyalty/campaigns/c1/withdraw'), isFalse);
    });

    apiTest('a long card uses a bar instead of 50 circles', (t, api) async {
      seed(api, _card(stamps: 20, required: 50));
      await open(t, api);
      expect(find.byKey(const Key('reward-stamp-bar')), findsOneWidget);
      expect(find.byIcon(Icons.check), findsNothing);
    });
  });

  group('missing stamp', () {
    apiTest('each visit says what it did; asking is one request', (
      t,
      api,
    ) async {
      var asked = false;
      Map<String, dynamic> v(
        String id,
        String status, {
        String? reason,
        String? ref,
        bool can = false,
      }) => {
        'checkinId': id,
        'gymId': 'gym_1',
        'gymName': 'Zanzibar Fitness Centre',
        'visitAt': '2027-01-15T06:00:00.000Z',
        'businessDate': '2027-01-15',
        'status': status,
        'reason': reason,
        'reference': ref,
        'canReport': can,
      };
      api.onCall(
        'GET /me/loyalty/visits',
        (_) => {
          'visits': [
            asked
                ? v('p', 'under_review', ref: 'lri_77')
                : v('p', 'pending', can: true),
            v('s', 'stamped'),
            v('n', 'not_counted', reason: 'visit_type'),
            v('z', 'not_counted', reason: 'brand_new_reason'),
          ],
        },
      );
      api.onCall('POST /me/loyalty/visits/p/report', (_) {
        asked = true;
        return {'reference': 'lri_77', 'status': 'under_review'};
      });
      await pumpPage(
        t,
        api,
        const MemberRewardVisitsPage(),
        user: _member,
        size: const Size(400, 2000),
      );
      expect(
        find.byType(FFButton),
        findsOneWidget,
        reason: 'only a missing one',
      );
      expect(
        find.text("This kind of visit doesn't count towards stamps."),
        findsOneWidget,
      );
      await _tap(t, _button('reward-report-p'));
      expect(api.where('POST', '/me/loyalty/visits/p/report'), hasLength(1));
      expect(find.text('Reference: lri_77'), findsOneWidget);
      expect(_button('reward-report-p'), findsNothing);
      expect(find.textContaining('_reason'), findsNothing);
    });
  });

  group('after a check-in', () {
    const waits = [
      Duration(milliseconds: 10),
      Duration(milliseconds: 10),
      Duration(milliseconds: 10),
    ];
    Map<String, dynamic> visit(String status) => {
      'checkinId': 'chk1',
      'status': status,
      'canReport': false,
    };

    Future<void> show(WidgetTester t, RecordingApi api) async {
      await pumpPage(
        t,
        api,
        const CheckinRewardFeedback(checkinId: 'chk1', waits: waits),
        user: _member,
        settle: false,
        size: const Size(400, 1200),
      );
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    apiTest('pending never says earned; it updates once it is', (t, api) async {
      var asks = 0;
      api.onCall('GET /me/loyalty/visits/chk1', (_) {
        asks++;
        return {
          'visit': visit(asks < 3 ? 'pending' : 'stamped'),
          'card': _card(stamps: asks < 3 ? 7 : 8),
        };
      });
      await pumpPage(
        t,
        api,
        const CheckinRewardFeedback(
          checkinId: 'chk1',
          waits: [
            Duration(milliseconds: 10),
            Duration(seconds: 1),
            Duration(seconds: 1),
          ],
        ),
        user: _member,
        settle: false,
        size: const Size(400, 1200),
      );
      await t.pump(const Duration(milliseconds: 20));
      await t.pump(const Duration(milliseconds: 20));
      expect(
        find.text(
          'Your visit is confirmed. Your rewards progress will update shortly.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('checkin-reward-earned')), findsNothing);
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(seconds: 1));
      }
      expect(find.text('You earned a stamp'), findsOneWidget);
      expect(find.byKey(const Key('checkin-reward-pending')), findsNothing);
      expect(asks, 3, reason: 'stops asking once it knows');
    });

    apiTest('completing the card is said as completed, not ready', (
      t,
      api,
    ) async {
      api.on('GET /me/loyalty/visits/chk1', {
        'visit': visit('stamped'),
        'card': _card(stamps: 10, completed: true),
      });
      await show(t, api);
      expect(find.text('You completed your card!'), findsOneWidget);
      expect(find.text('Reward ready'), findsNothing);
    });

    apiTest('a second scan shows the card without a new celebration', (
      t,
      api,
    ) async {
      api.on('GET /me/loyalty/visits/chk1', {
        'visit': visit('stamped'),
        'card': _card(),
      });
      await pumpPage(
        t,
        api,
        const CheckinRewardFeedback(
          checkinId: 'chk1',
          waits: waits,
          repeated: true,
        ),
        user: _member,
        settle: false,
        size: const Size(400, 1200),
      );
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
      expect(find.byType(RewardStampCard), findsOneWidget);
      expect(find.text('You earned a stamp'), findsNothing);
    });

    for (final (name, seed) in [
      (
        'no card here',
        (RecordingApi api) => api.on('GET /me/loyalty/visits/chk1', {
          'visit': {'checkinId': 'chk1', 'status': 'not_counted'},
          'card': null,
        }),
      ),
      (
        'Rewards off on the server',
        (RecordingApi api) => api.fail('GET /me/loyalty/visits/chk1', 404, {
          'error': 'feature_disabled',
        }),
      ),
      (
        'a server failure',
        (RecordingApi api) => api.fail('GET /me/loyalty/visits/chk1', 500),
      ),
    ]) {
      apiTest('says nothing: $name', (t, api) async {
        seed(api);
        await show(t, api);
        expect(find.byType(FFAlert), findsNothing);
        expect(find.byType(RewardStampCard), findsNothing);
      });
    }

    for (final on in [true, false]) {
      apiTest('the check-in confirmation stands whatever Rewards does '
          '(flag ${on ? 'on' : 'off'})', (t, api) async {
        debugLoyaltyRewardsOverride = on;
        api.on('POST /me/checkins/scan', {
          'ok': true,
          'checkin': {'id': 'chk1'},
          'visitNumberInCycle': 4,
          'gym': {'id': 'gym_1', 'name': 'Zanzibar Fitness Centre'},
        });
        api.fail('GET /me/loyalty/visits/chk1', 500);
        await pumpPage(
          t,
          api,
          const MemberScanGymPage(),
          user: _member,
          settle: false,
        );
        await t.pump();
        t.widget<MobileScanner>(find.byType(MobileScanner)).onDetect!(
          const BarcodeCapture(
            barcodes: [Barcode(rawValue: 'fitflex:gym:gym_1:sig')],
          ),
        );
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 400));
        }
        expect(find.byKey(const Key('member-gym-checkin-ok')), findsOneWidget);
        expect(find.byKey(const Key('member-gym-checkin-error')), findsNothing);
        expect(api.where('POST', '/me/checkins/scan'), hasLength(1));
        expect(api.sent('GET', '/me/loyalty/visits/chk1'), on);
      });
    }
  });

  group('entry points and flags', () {
    apiTest('home card only with a card in progress, completed or ready', (
      t,
      api,
    ) async {
      await pumpPage(
        t,
        api,
        Column(
          children: [
            HomeRewardsCard(
              cards: RewardCard.listFrom([_card(status: 'left')]),
            ),
          ],
        ),
        user: _member,
      );
      expect(find.byKey(const Key('home-rewards-card')), findsNothing);
      await pumpPage(
        t,
        api,
        HomeRewardsCard(cards: RewardCard.listFrom([_card()])),
        user: _member,
      );
      expect(find.text('8 of 10 qualifying visits completed'), findsOneWidget);
    });

    apiTest('gym page section: campaigns when there are, nothing otherwise', (
      t,
      api,
    ) async {
      api.on('GET /me/loyalty/campaigns', {
        'campaigns': [_campaign()],
      });
      await pumpPage(
        t,
        api,
        const GymRewardsSection(gymId: 'gym_1'),
        user: _member,
        keepRequests: true,
      );
      expect(api.only('GET', '/me/loyalty/campaigns').query, 'gymId=gym_1');
      expect(find.byKey(const Key('gym-section-rewards')), findsOneWidget);
      api.fail('GET /me/loyalty/campaigns', 404, {'error': 'feature_disabled'});
      await t.pumpWidget(const SizedBox());
      await pumpPage(
        t,
        api,
        const GymRewardsSection(gymId: 'gym_1'),
        user: _member,
      );
      expect(find.byKey(const Key('gym-section-rewards')), findsNothing);
    });

    apiTest('flag off: the gym section and check-in feedback ask nothing', (
      t,
      api,
    ) async {
      debugLoyaltyRewardsOverride = false;
      await pumpPage(
        t,
        api,
        const Column(
          children: [
            GymRewardsSection(gymId: 'gym_1'),
            CheckinRewardFeedback(
              checkinId: 'chk1',
              waits: [Duration(milliseconds: 1)],
            ),
          ],
        ),
        user: _member,
        keepRequests: true,
      );
      expect(
        api.requests.where((r) => r.path.startsWith('/me/loyalty')),
        isEmpty,
      );
    });

    test('off by default in a normal build', () {
      debugLoyaltyRewardsOverride = null;
      expect(loyaltyRewardsEnabled, isFalse);
    });
  });

  // Overflow shows as a test failure. 320 wide, 1.3x text (the app's
  // maximum) and both languages.
  for (final lang in ['en', 'sw']) {
    for (final scale in [1.0, 1.3]) {
      apiTest('layout: $lang, 320 wide, ${scale}x text', (t, api) async {
        final cards = [
          _card(id: 'e1'),
          _card(
            id: 'b',
            campaignId: 'c2',
            completed: true,
            stamps: 12,
            required: 12,
          ),
          _card(id: 'c', campaignId: 'c3', campaignStatus: 'paused'),
          _card(
            id: 'd',
            campaignId: 'c4',
            reward: 'issued',
            rewardExpiresAt: '2027-01-20T09:00:00.000Z',
          ),
          _card(id: 'u', campaignId: 'c5', reward: 'under_review'),
        ];
        _seedHome(
          api,
          cards: cards,
          campaigns: [
            for (final (i, e) in [
              'eligible',
              'membership_expired',
              'category_excluded',
              'administrative_restriction',
            ].indexed)
              _campaign(id: 'x$i', eligibility: e),
          ],
        );
        api.on('GET /me/loyalty/campaigns/c1', {
          'campaign': _campaign(),
          'cards': [],
        });
        api.on('GET /me/loyalty/cards/e1/stamps', {'stamps': []});
        api.on('GET /me/loyalty/visits', {
          'visits': [
            {
              'checkinId': 'p',
              'gymName': 'Zanzibar Fitness Centre',
              'businessDate': '2027-01-15',
              'status': 'pending',
              'canReport': true,
            },
          ],
        });
        for (final page in [
          MemberRewardsPage(now: DateTime.utc(2027, 1, 15)),
          const MemberRewardCampaignPage(campaignId: 'c1'),
          const MemberRewardCardPage(enrolmentId: 'e1'),
          const MemberRewardVisitsPage(),
          HomeRewardsCard(cards: RewardCard.listFrom(cards)),
        ]) {
          await pumpPage(
            t,
            api,
            page,
            user: _member,
            lang: lang,
            textScale: scale,
            size: const Size(320, 5200),
          );
          expect(t.takeException(), isNull, reason: '$page');
          expect(find.textContaining('[SW'), findsNothing, reason: '$page');
          expect(find.textContaining('rewards.'), findsNothing);
          await t.pumpWidget(const SizedBox());
        }
      });
    }
  }

  group('refinements', () {
    test('a card says what it can from its own eligibility', () {
      final c = RewardCard.fromJson(_card(eligibility: 'membership_expired'))!;
      expect(c.state(), RewardCardState.membershipExpired);
      expect(
        RewardsOverview(cards: [c], campaigns: const []).stateOf(c),
        RewardCardState.membershipExpired,
      );
    });

    apiTest('Home: an invitation when there is no card, the card otherwise', (
      t,
      api,
    ) async {
      await pumpPage(
        t,
        api,
        HomeRewardsCard(
          cards: const [],
          offers: [
            RewardCampaign.fromJson(_campaign())!,
            RewardCampaign.fromJson(
              _campaign(id: 'c9', eligibility: 'campaign_full'),
            )!,
          ],
        ),
        user: _member,
      );
      expect(find.byKey(const Key('home-rewards-offer')), findsOneWidget);
      expect(find.textContaining('qualify you to join'), findsOneWidget);
      await pumpPage(
        t,
        api,
        HomeRewardsCard(
          cards: RewardCard.listFrom([
            _card(eligibility: 'membership_expired'),
          ]),
          offers: [RewardCampaign.fromJson(_campaign())!],
        ),
        user: _member,
      );
      expect(find.byKey(const Key('home-rewards-offer')), findsNothing);
      expect(find.text('Membership expired'), findsOneWidget);
      await pumpPage(
        t,
        api,
        HomeRewardsCard(
          cards: const [],
          offers: [
            RewardCampaign.fromJson(_campaign(eligibility: 'campaign_full'))!,
          ],
        ),
        user: _member,
      );
      expect(find.byKey(const Key('home-rewards-card')), findsNothing);
    });

    apiTest('the gym photo stands in for a missing reward picture', (
      t,
      api,
    ) async {
      const photo =
          'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
      await pumpPage(
        t,
        api,
        const Column(
          children: [
            RewardPicture(key: Key('a'), url: null, gymImage: photo),
            RewardPicture(key: Key('b'), url: null),
          ],
        ),
        user: _member,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('a')),
          matching: find.byKey(const Key('reward-picture-gift')),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('b')),
          matching: find.byKey(const Key('reward-picture-gift')),
        ),
        findsOneWidget,
      );
    });

    apiTest(
      'Activity: a visit links to the card at that gym, only when there is one',
      (t, api) async {
        final data = MemberData()..rewardCards = RewardCard.listFrom([_card()]);
        await pumpPage(
          t,
          api,
          MemberDataScope(
            data: data,
            child: const Column(
              children: [
                VisitRewardsLink(key: Key('here'), gymId: 'gym_1'),
                VisitRewardsLink(key: Key('elsewhere'), gymId: 'gym_2'),
              ],
            ),
          ),
          user: _member,
        );
        expect(find.byKey(const Key('visit-rewards-e1')), findsOneWidget);
        expect(find.text('See your stamp card at this gym'), findsOneWidget);
      },
    );

    apiTest(
      'visits: the wait is explained, requests are answered, more loads',
      (t, api) async {
        Map<String, dynamic> v(
          String id,
          String status, {
          Map<String, dynamic>? request,
          bool can = false,
          String? from,
        }) => {
          'checkinId': id,
          'gymName': 'Zanzibar Fitness Centre',
          'businessDate': '2027-01-15',
          'status': status,
          'canReport': can,
          'reportableFrom': from,
          'request': request,
        };
        api.onCall(
          'GET /me/loyalty/visits',
          (r) => r.query.contains('cursor=p2')
              ? {
                  'visits': [v('old', 'stamped')],
                  'next': null,
                }
              : {
                  'visits': [
                    v('w', 'pending', from: '2027-01-15T07:30:00.000Z'),
                    v(
                      'o',
                      'under_review',
                      request: {'reference': 'lri_1', 'status': 'open'},
                    ),
                    v(
                      'a',
                      'stamped',
                      request: {
                        'reference': 'lri_2',
                        'status': 'answered',
                        'outcome': 'stamp_added',
                      },
                    ),
                    v(
                      'n',
                      'not_counted',
                      request: {
                        'reference': 'lri_3',
                        'status': 'answered',
                        'outcome': 'no_stamp',
                      },
                    ),
                  ],
                  'next': 'p2',
                },
        );
        await pumpPage(
          t,
          api,
          const MemberRewardVisitsPage(),
          user: _member,
          size: const Size(400, 3000),
        );
        expect(
          find.textContaining('from 10:30'),
          findsOneWidget,
          reason: '07:30 UTC is 10:30 in East Africa',
        );
        expect(
          find.text("You asked us to check this visit. We'll update it here."),
          findsOneWidget,
        );
        expect(
          find.text('We checked: your stamp has been added.'),
          findsOneWidget,
        );
        expect(
          find.textContaining("doesn't count towards a stamp"),
          findsOneWidget,
        );
        expect(find.byKey(const Key('reward-visit-old')), findsNothing);
        await _tap(t, _button('reward-visits-more'));
        expect(find.byKey(const Key('reward-visit-old')), findsOneWidget);
        expect(_button('reward-visits-more'), findsNothing);
      },
    );

    apiTest('history pages through past cards', (t, api) async {
      api.onCall(
        'GET /me/loyalty/cards',
        (r) => r.query.contains('cursor=')
            ? {
                'cards': [_card(id: 'p2', status: 'left')],
                'next': null,
              }
            : {
                'cards': [_card(id: 'p1', status: 'left')],
                'next': 'c2',
              },
      );
      await pumpPage(
        t,
        api,
        const MemberRewardsPage(historyOnly: true),
        user: _member,
        size: const Size(400, 3000),
      );
      expect(find.byKey(const Key('reward-card-p2')), findsNothing);
      await _tap(t, _button('rewards-history-more'));
      expect(find.byKey(const Key('reward-card-p2')), findsOneWidget);
    });
  });

  group('M5B', () {
    Map<String, dynamic> passCampaign({
      List<String> audience = const ['direct', 'platform_pass'],
      String eligibility = 'eligible',
      int credits = 0,
    }) => {
      ..._campaign(eligibility: eligibility),
      'terms': {
        ..._terms(),
        'eligibleCategories': audience,
        'passVisitsRequired': 2,
        'passWindowDays': 14,
        'welcomeCredits': credits,
      },
    };

    apiTest('pass visitors see how to join, in plain words', (t, api) async {
      api.on('GET /me/loyalty/campaigns/c1', {
        'campaign': passCampaign(eligibility: 'visits_required', credits: 2),
        'cards': [],
      });
      await pumpPage(
        t,
        api,
        const MemberRewardCampaignPage(campaignId: 'c1'),
        user: _member,
        size: const Size(400, 2600),
      );
      expect(find.text('Visit with your FitFlex Pass to join'), findsOneWidget);
      expect(
        find.textContaining('or with a FitFlex Pass count'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'after 2 visits to Zanzibar Fitness Centre in the last 14 days',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'The first time you join, up to 2 of your recent qualifying visits',
        ),
        findsOneWidget,
      );
      expect(_button('reward-join'), findsNothing);
    });

    apiTest('a pass-only campaign says so; a direct-only one is unchanged', (
      t,
      api,
    ) async {
      api.on('GET /me/loyalty/campaigns/c1', {
        'campaign': passCampaign(audience: ['platform_pass']),
        'cards': [],
      });
      await pumpPage(
        t,
        api,
        const MemberRewardCampaignPage(campaignId: 'c1'),
        user: _member,
        size: const Size(400, 2600),
      );
      expect(
        find.text(
          "Visits with a FitFlex Pass count. Visits with a sponsor or a trainer don't.",
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Visits with your membership at this gym count'),
        findsNothing,
      );
      expect(
        find.textContaining('recent qualifying visits'),
        findsNothing,
        reason: 'no credits, no line',
      );
    });

    apiTest(
      'after a visit with no card there, the member is invited, never joined',
      (t, api) async {
        api.on('GET /me/loyalty/visits/chk1', {
          'visit': {
            'checkinId': 'chk1',
            'status': 'not_counted',
            'reason': 'not_joined_at_visit',
          },
          'card': null,
          'invitation': {
            'campaignId': 'c1',
            'gymName': 'Zanzibar Fitness Centre',
            'rewardName': _bi('Complimentary smoothie'),
          },
        });
        await pumpPage(
          t,
          api,
          const CheckinRewardFeedback(
            checkinId: 'chk1',
            waits: [Duration(milliseconds: 10)],
          ),
          user: _member,
          settle: false,
          size: const Size(400, 1200),
          extraRoutes: _routes([]),
        );
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 20));
        }
        expect(
          find.byKey(const Key('checkin-reward-invitation')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Your visit qualifies you to join'),
          findsOneWidget,
        );
        expect(
          api.requests.where((r) => r.method == 'POST'),
          isEmpty,
          reason: 'nothing joins on its own',
        );
        await t.tap(_button('checkin-reward-invitation-open'));
        await t.pumpAndSettle();
        expect(find.text('ROUTE-CAMPAIGN'), findsOneWidget);
      },
    );

    for (final lang in ['en', 'sw']) {
      apiTest('M5B layout: $lang, 320 wide, 1.3x text', (t, api) async {
        api.on('GET /me/loyalty/campaigns/c1', {
          'campaign': passCampaign(eligibility: 'visits_required', credits: 3),
          'cards': [],
        });
        await pumpPage(
          t,
          api,
          const MemberRewardCampaignPage(campaignId: 'c1'),
          user: _member,
          lang: lang,
          textScale: 1.3,
          size: const Size(320, 5200),
        );
        expect(t.takeException(), isNull);
        expect(find.textContaining('[SW'), findsNothing);
      });
    }
  });
}
