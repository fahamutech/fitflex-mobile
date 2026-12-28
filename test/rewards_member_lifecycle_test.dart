// FitFlex Rewards M7-5F (D-R127) — what a member sees when a campaign's
// situation changes: closed to new members, on hold, under review, ended.
// Synthetic data only.
import 'package:fitflexmobile/screens/member/rewards/member_reward_campaign_page.dart';
import 'package:fitflexmobile/screens/member/rewards/member_reward_card_page.dart';
import 'package:fitflexmobile/screens/member/rewards/member_rewards_page.dart';
import 'package:fitflexmobile/shared/rewards/rewards.dart';
import 'package:fitflexmobile/shared/rewards/rewards_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/recording_api.dart';

Finder _k(String key) => find.byKey(Key(key));
const _member = {'id': 'm1', 'userType': 'member'};
Map<String, dynamic> _bi(String en, [String? sw]) => {
  'en': en,
  'sw': sw ?? '$en (SW)',
};

Map<String, dynamic> _situation(
  String code, {
  int? remaining = 2,
  bool kept = false,
  String? until = '2027-01-31T21:00:00.000Z',
}) => {
  'code': code,
  'since': '2027-01-10T09:00:00.000Z',
  'earningEndsAt': until,
  'remainingStamps': remaining,
  'rewardKept': kept,
  'support': 'help_centre',
  // things a member must never be shown, in case a future server sent them
  'internalNote': 'suspected collusion at reception',
  'reviewNote': 'commercial review: margin too thin',
  'estimatedCostTzs': 15000,
};

Map<String, dynamic> _campaign({
  String eligibility = 'eligible',
  Map<String, dynamic>? situation,
  bool closed = false,
  String status = 'active',
}) => {
  'id': 'c1',
  'gymId': 'gym_1',
  'gymName': 'Zanzibar Fitness Centre',
  'status': status,
  'startsAt': '2026-12-31T21:00:00.000Z',
  'endsAt': '2027-01-31T21:00:00.000Z',
  'full': false,
  'enrolmentClosed': closed,
  'situation': situation,
  'terms': {
    'id': 't1',
    'name': _bi('Visit 10 times'),
    'description': _bi('Collect a stamp each visit'),
    'rewardName': _bi('Complimentary smoothie', 'Smoothie ya bure'),
    'rewardDescription': _bi('One smoothie at the gym bar'),
    'terms': _bi('Terms text t1'),
    'stampsRequired': 10,
    'rewardValidityDays': 30,
    'maxStampsPerDay': 1,
    'eligibleCategories': ['direct'],
  },
  'consentVersion': rewardsConsentVersion,
  'eligibility': eligibility,
};

Map<String, dynamic> _card({
  int stamps = 8,
  String campaignStatus = 'active',
  bool completed = false,
  String? reward,
  Map<String, dynamic>? situation,
}) => {
  'enrolmentId': 'e1',
  'campaignId': 'c1',
  'gymId': 'gym_1',
  'gymName': 'Zanzibar Fitness Centre',
  'campaignStatus': campaignStatus,
  'campaignEndsAt': '2027-01-31T21:00:00.000Z',
  'name': _bi('Visit 10 times'),
  'rewardName': _bi('Complimentary smoothie', 'Smoothie ya bure'),
  'rewardDescription': _bi('One smoothie at the gym bar'),
  'terms': _bi('Terms text t1'),
  'status': 'active',
  'joinedAt': '2027-01-02T06:00:00.000Z',
  'stamps': stamps,
  'stampsRequired': 10,
  'remaining': 10 - stamps,
  'completed': completed,
  'reward': reward == null
      ? null
      : {
          'status': reward,
          'issuedAt': '2027-01-09T06:00:00.000Z',
          'expiresAt': '2027-02-08T21:00:00.000Z',
        },
  'situation': situation,
};

void _seed(
  RecordingApi api, {
  required Map<String, dynamic> campaign,
  Map<String, dynamic>? card,
}) {
  api.on('GET /me/loyalty/cards', {
    'cards': [?card],
  });
  api.on('GET /me/loyalty/cards/e1/stamps', {
    'enrolmentId': 'e1',
    'stamps': [],
  });
  api.on('GET /me/loyalty/campaigns/c1', {
    'campaign': campaign,
    'cards': [?card],
  });
  api.on('GET /me/loyalty/campaigns', {
    'campaigns': [campaign],
  });
}

Future<PageHost> _openCard(
  WidgetTester t,
  RecordingApi api, {
  String lang = 'en',
  double scale = 1,
  Size size = const Size(400, 2400),
  Key? key,
}) => pumpPage(
  t,
  api,
  MemberRewardCardPage(key: key, enrolmentId: 'e1'),
  user: _member,
  lang: lang,
  textScale: scale,
  size: size,
);
Future<PageHost> _openCampaign(
  WidgetTester t,
  RecordingApi api, {
  String lang = 'en',
  double scale = 1,
  Size size = const Size(400, 2400),
  Key? key,
}) => pumpPage(
  t,
  api,
  MemberRewardCampaignPage(key: key, campaignId: 'c1'),
  user: _member,
  lang: lang,
  textScale: scale,
  size: size,
);

void _neverShown() {
  for (final secret in [
    'collusion',
    'commercial review',
    'margin',
    '15000',
    '15,000',
    'help_centre',
    'emergency_suspension',
    'termination_under_review',
    'enrolment_closed',
  ]) {
    expect(find.textContaining(secret), findsNothing, reason: secret);
  }
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() => debugLoyaltyRewardsOverride = true);
  tearDown(() => debugLoyaltyRewardsOverride = null);

  test('situation codes are read as sent; nothing else is kept', () {
    final s = RewardSituation.from(_situation('enrolment_closed'))!;
    expect(s.code, RewardSituation.closed);
    expect(s.remainingStamps, 2);
    expect(s.rewardKept, isFalse);
    expect(RewardSituation.from(null), isNull);
    expect(RewardSituation.from({'since': 'x'}), isNull);
    expect(
      RewardCard.fromJson(_card())!.situation,
      isNull,
      reason: 'an ordinary campaign has none',
    );
  });

  group('enrolment closed', () {
    apiTest(
      'an existing participant carries on: remaining visits, last earning day, original terms',
      (t, api) async {
        final sit = _situation('enrolment_closed');
        _seed(
          api,
          campaign: _campaign(
            eligibility: 'already_enrolled',
            situation: sit,
            closed: true,
          ),
          card: _card(situation: sit),
        );
        final h = await _openCard(t, api);
        expect(_k('reward-situation-enrolment_closed'), findsOneWidget);
        expect(find.text(h.tr('pcm.mb.closed.title')), findsOneWidget);
        expect(
          find.textContaining('31 Jan 2027'),
          findsWidgets,
          reason: 'last earning day in East Africa time',
        );
        expect(
          t.widget<Text>(_k('reward-situation-remaining')).data,
          h.tr('pcm.mb.remaining').replaceFirst('{n}', '2'),
        );
        expect(_k('reward-situation-terms'), findsOneWidget);
        expect(
          _k('reward-leave'),
          findsOneWidget,
          reason: 'nothing else about the card changes',
        );
        _neverShown();
      },
    );

    apiTest(
      'someone who has not joined is told plainly and is never offered joining',
      (t, api) async {
        // an older answer still says "eligible"; the closed flag wins
        _seed(
          api,
          campaign: _campaign(
            situation: _situation('enrolment_closed', remaining: null),
            closed: true,
          ),
        );
        final h = await _openCampaign(t, api);
        expect(find.text(h.tr('pcm.mb.closed.notJoined')), findsOneWidget);
        expect(_k('reward-join'), findsNothing);
        expect(_k('reward-accept'), findsNothing);
        expect(_k('reward-update-app'), findsNothing);
        expect(
          _k('reward-situation-terms'),
          findsNothing,
          reason: 'no terms were promised to someone who never joined',
        );
        _neverShown();
      },
    );

    apiTest('one visit left reads as one', (t, api) async {
      final sit = _situation('enrolment_closed', remaining: 1);
      _seed(
        api,
        campaign: _campaign(
          eligibility: 'already_enrolled',
          situation: sit,
          closed: true,
        ),
        card: _card(stamps: 9, situation: sit),
      );
      final h = await _openCampaign(t, api);
      expect(
        t.widget<Text>(_k('reward-situation-remaining')).data,
        h.tr('pcm.mb.remaining.one'),
      );
      expect(_k('reward-view-card'), findsOneWidget);
    });
  });

  group('holds and termination', () {
    apiTest(
      'a FitFlex hold: stamps and rewards are safe; no reason, no blame',
      (t, api) async {
        final sit = _situation('emergency_suspension');
        _seed(
          api,
          campaign: _campaign(
            eligibility: 'campaign_paused',
            situation: sit,
            status: 'paused',
          ),
          card: _card(campaignStatus: 'paused', situation: sit),
        );
        final h = await _openCard(t, api);
        expect(find.text(h.tr('pcm.mb.held.title')), findsOneWidget);
        expect(find.text(h.tr('pcm.mb.held.body')), findsOneWidget);
        expect(_k('reward-situation-help'), findsOneWidget);
        _neverShown();
      },
    );

    apiTest('under review: nothing to do, what is earned is safe', (
      t,
      api,
    ) async {
      final sit = _situation('termination_under_review', kept: true);
      _seed(
        api,
        campaign: _campaign(eligibility: 'already_enrolled', situation: sit),
        card: _card(
          stamps: 10,
          completed: true,
          reward: 'issued',
          situation: sit,
        ),
      );
      final h = await _openCard(t, api);
      expect(find.text(h.tr('pcm.mb.review.title')), findsOneWidget);
      expect(_k('reward-situation-protected'), findsOneWidget);
      expect(
        _k('reward-situation-remaining'),
        findsNothing,
        reason: 'the reward is already earned',
      );
      _neverShown();
    });

    apiTest(
      'ended by FitFlex: no more stamps; an earned reward stays the member’s',
      (t, api) async {
        final kept = _situation(
          'terminated',
          kept: true,
          until: '2027-01-12T21:00:00.000Z',
        );
        _seed(
          api,
          campaign: _campaign(
            eligibility: 'campaign_ended',
            situation: kept,
            status: 'cancelled',
          ),
          card: _card(
            stamps: 10,
            completed: true,
            reward: 'issued',
            campaignStatus: 'cancelled',
            situation: kept,
          ),
        );
        final h = await _openCard(t, api);
        expect(find.text(h.tr('pcm.mb.ended.title')), findsOneWidget);
        expect(_k('reward-situation-protected'), findsOneWidget);
        expect(
          find.textContaining(h.tr('pcm.mb.protected.title')),
          findsOneWidget,
        );
        _neverShown();

        final lost = _situation(
          'terminated',
          remaining: 4,
          until: '2027-01-12T21:00:00.000Z',
        );
        _seed(
          api,
          campaign: _campaign(
            eligibility: 'campaign_ended',
            situation: lost,
            status: 'cancelled',
          ),
          card: _card(stamps: 6, campaignStatus: 'cancelled', situation: lost),
        );
        await _openCard(t, api, key: const Key('b'));
        expect(
          _k('reward-situation-protected'),
          findsNothing,
          reason: 'nothing is promised that was not earned',
        );
        expect(
          _k('reward-situation-remaining'),
          findsNothing,
          reason: 'no more stamps can be collected',
        );
        expect(_k('reward-situation-help'), findsOneWidget);
      },
    );

    apiTest(
      'a code this build does not know gets neutral words, never the raw code',
      (t, api) async {
        final sit = _situation('some_future_code');
        _seed(
          api,
          campaign: _campaign(eligibility: 'already_enrolled', situation: sit),
          card: _card(situation: sit),
        );
        final h = await _openCard(t, api);
        expect(find.text(h.tr('pcm.mb.review.title')), findsOneWidget);
        expect(find.textContaining('some_future_code'), findsNothing);
      },
    );

    apiTest('an ordinary campaign shows no situation at all', (t, api) async {
      _seed(
        api,
        campaign: _campaign(eligibility: 'already_enrolled'),
        card: _card(),
      );
      await _openCard(t, api);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith('reward-situation'),
        ),
        findsNothing,
      );
      await _openCampaign(t, api, key: const Key('c'));
      expect(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith('reward-situation'),
        ),
        findsNothing,
      );
    });

    apiTest('the cards list names the situation; the card page explains it', (
      t,
      api,
    ) async {
      final sit = _situation('termination_under_review');
      _seed(
        api,
        campaign: _campaign(eligibility: 'already_enrolled', situation: sit),
        card: _card(situation: sit),
      );
      api.on('GET /me/loyalty/rewards', {'rewards': []});
      await pumpPage(
        t,
        api,
        const MemberRewardsPage(),
        user: _member,
        size: const Size(400, 2400),
      );
      expect(
        _k('reward-situation-badge-termination_under_review'),
        findsOneWidget,
      );
      expect(_k('reward-situation-termination_under_review'), findsNothing);
      _neverShown();
    });
  });

  for (final width in [320.0, 360.0, 390.0, 430.0, 820.0]) {
    for (final lang in ['en', 'sw']) {
      apiTest('situations fit $width wide, $lang, text at 200%', (
        t,
        api,
      ) async {
        var n = 0;
        for (final code in [
          'enrolment_closed',
          'emergency_suspension',
          'termination_under_review',
          'terminated',
        ]) {
          final sit = _situation(code, kept: code != 'enrolment_closed');
          _seed(
            api,
            campaign: _campaign(
              eligibility: 'already_enrolled',
              situation: sit,
              closed: code == 'enrolment_closed',
            ),
            card: _card(
              situation: sit,
              reward: code == 'enrolment_closed' ? null : 'issued',
            ),
          );
          await _openCard(
            t,
            api,
            lang: lang,
            scale: 2.0,
            size: Size(width, 740),
            key: Key('k${n++}'),
          );
          expect(t.takeException(), isNull, reason: 'card $code');
          await _openCampaign(
            t,
            api,
            lang: lang,
            scale: 2.0,
            size: Size(width, 740),
            key: Key('k${n++}'),
          );
          expect(t.takeException(), isNull, reason: 'campaign $code');
        }
      });
    }
  }
  group('D-R131 one message on the member card', () {
    for (final (status, code, note) in [
      ('paused', 'emergency_suspension', 'rewards.note.paused'),
      ('closing', 'terminated', 'rewards.note.closing'),
    ]) {
      apiTest('$status + $code: the situation is explained once', (
        t,
        api,
      ) async {
        final sit = _situation(code);
        _seed(
          api,
          campaign: _campaign(situation: sit),
          card: _card(campaignStatus: status, situation: sit),
        );
        final h = await _openCard(t, api);
        expect(_k('reward-situation-$code'), findsOneWidget);
        expect(
          find.textContaining(h.tr(note)),
          findsNothing,
          reason: 'the card must not add a second, competing message',
        );
        _neverShown();
      });
    }

    apiTest('a pause with no situation card still says the card is paused', (
      t,
      api,
    ) async {
      _seed(
        api,
        campaign: _campaign(),
        card: _card(campaignStatus: 'paused'),
      );
      final h = await _openCard(t, api);
      expect(find.textContaining(h.tr('rewards.note.paused')), findsOneWidget);
    });
  });
}
