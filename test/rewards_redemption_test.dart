// FitFlex Rewards M6c: using a reward (code, confirmation) and problems with a
// redemption (reports, information requests, appeals), against the member
// API as M6a/M6b answer it. docs/design/rewards-m6c-member-redemption.md.
import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/screens/member/rewards/member_reward_cases_page.dart';
import 'package:fitflexmobile/screens/member/rewards/member_reward_code_page.dart';
import 'package:fitflexmobile/screens/member/rewards/member_reward_item_page.dart';
import 'package:fitflexmobile/screens/member/rewards/member_reward_problem_page.dart';
import 'package:fitflexmobile/screens/member/rewards/member_rewards_page.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/rest_log.dart';
import 'package:fitflexmobile/shared/rewards/redemption.dart';
import 'package:fitflexmobile/shared/rewards/rewards.dart';
import 'package:fitflexmobile/shared/rewards/rewards_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/recording_api.dart';

const _member = {'id': 'm1', 'userType': 'member'};
final _now = DateTime.utc(2027, 1, 15, 7);

Map<String, String> _bi(String en, String sw) => {'en': en, 'sw': sw};

Map<String, dynamic> _reward({
  String id = 'lrw_1',
  String status = 'issued',
  String? state,
  bool available = true,
  String? unavailableReason,
  String expiresAt = '2027-02-10T21:00:00.000Z',
  String issuedAt = '2027-01-10T06:00:00.000Z',
  List<Map<String, dynamic>> history = const [],
  String? reference,
}) => {
  'id': id,
  'campaignId': 'c1',
  'gym': {'id': 'gym_1', 'name': 'Zanzibar Fitness Centre'},
  'rewardName': _bi('Complimentary smoothie', 'Smoothie ya bure'),
  'rewardDescription': _bi(
    'One smoothie at the gym bar',
    'Smoothie moja kwenye baa ya gym',
  ),
  'rewardImageUrl': null,
  'status': status,
  'state': state ?? status,
  'issuedAt': issuedAt,
  'expiresAt': expiresAt,
  'expiryProtected': false,
  'redeemedAt': status == 'redeemed' ? '2027-01-15T07:01:00.000Z' : null,
  'reference': reference,
  'history': history,
  'redemption': {
    'available': available,
    'unavailableReason': unavailableReason,
  },
};

Map<String, dynamic> _entry(
  String ref, {
  String status = 'effective',
  String at = '2027-01-12T09:00:00.000Z',
  String? correctedAt,
}) => {
  'reference': ref,
  'confirmedAt': at,
  'status': status,
  'correctedAt': correctedAt,
};

Map<String, dynamic> _credential({int ttl = 300}) => {
  'credential': {
    'id': 'lrc_1',
    'token': 'ffr1.SECRET-TOKEN',
    'code': '482913',
    'expiresAt': '2027-01-15T07:05:00.000Z',
    'ttlSeconds': ttl,
  },
};

Map<String, dynamic> _case({
  String id = 'lrk_1',
  String kind = 'standard',
  String status = 'received',
  String? outcome,
  bool late = false,
  Map<String, dynamic>? info,
  Map<String, dynamic>? appeal,
  String? message,
  String? decidedAt,
}) => {
  'id': id,
  'reference': 'FFR-7K2Q9M',
  'kind': kind,
  'appealOf': kind == 'appeal' ? 'lrk_1' : null,
  'status': status,
  'outcome': outcome,
  'openedAt': '2027-01-15T08:00:00.000Z',
  'decidedAt': decidedAt,
  'late': late,
  'reward': {
    'name': _bi('Complimentary smoothie', 'Smoothie ya bure'),
    'redeemedAt': '2027-01-15T07:01:00.000Z',
  },
  'gym': {'name': 'Zanzibar Fitness Centre'},
  'submissions': [
    {
      'kind': kind == 'appeal' ? 'appeal' : 'dispute',
      'reason': kind == 'appeal' ? null : 'reward_not_received',
      'explanation': 'The staff confirmed but I got nothing',
      'evidenceRefs': [],
      'at': '2027-01-15T08:00:00.000Z',
      'loggedBySupport': false,
    },
  ],
  'informationRequest': info,
  'message': message,
  'appeal':
      appeal ??
      {
        'allowed': false,
        'deadline': null,
        'reason': 'not_decided',
        'appealCaseIds': [],
      },
};

Finder _k(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pump();
  await t.pump(const Duration(milliseconds: 50));
}

List<RouteBase> _routes(List<String> seen) => [
  for (final p in [
    '/member/rewards/items/:id',
    '/member/rewards/items/:id/code',
    '/member/rewards/items/:id/problem/:ref',
    '/member/rewards/cases',
    '/member/rewards/cases/:id',
    '/member/rewards/cards/:id',
  ])
    GoRoute(
      path: p,
      builder: (_, s) {
        seen.add(s.matchedLocation);
        return Scaffold(body: Text('ROUTE ${s.matchedLocation}'));
      },
    ),
];

void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    debugLoyaltyRewardsOverride = true;
    debugLoyaltyRedemptionOverride = true;
  });
  tearDown(() {
    debugLoyaltyRewardsOverride = null;
    debugLoyaltyRedemptionOverride = null;
  });

  group('rules', () {
    MemberReward r(Map<String, dynamic> j) => MemberReward.fromJson(j)!;

    test('M6C.1: every reward state from the server answer', () {
      expect(r(_reward()).state(_now), RewardItemState.ready);
      expect(
        r(_reward(expiresAt: '2027-01-18T21:00:00.000Z')).state(_now),
        RewardItemState.nearExpiry,
      );
      expect(
        r(
          _reward(
            state: 'paused',
            available: false,
            unavailableReason: 'redemption_temporarily_unavailable',
          ),
        ).state(_now),
        RewardItemState.temporarilyUnavailable,
      );
      expect(
        r(
          _reward(
            state: 'paused',
            available: false,
            unavailableReason: 'redemption_paused',
          ),
        ).state(_now),
        RewardItemState.temporarilyUnavailable,
      );
      expect(
        r(
          _reward(
            state: 'being_checked',
            available: false,
            unavailableReason: 'reward_held',
          ),
        ).state(_now),
        RewardItemState.underReview,
      );
      expect(
        r(_reward(status: 'redeemed', available: false)).state(_now),
        RewardItemState.redeemed,
      );
      expect(
        r(_reward(state: 'expired', available: false)).state(_now),
        RewardItemState.expired,
      );
      expect(
        r(_reward(status: 'voided', available: false)).state(_now),
        RewardItemState.cancelled,
      );
      expect(
        r(
          _reward(history: [_entry('FFR-AAA111', status: 'corrected')]),
        ).state(_now),
        RewardItemState.restored,
      );
      // Issued but the server says no: never "ready".
      expect(
        r(_reward(available: false)).state(_now),
        RewardItemState.temporarilyUnavailable,
      );
    });

    test('M6C.2: the countdown follows the server lifetime, not the phone '
        'clock; the code never prints', () {
      final got = DateTime.utc(2030, 1, 1);
      final c = RewardCredential.fromJson(_credential(ttl: 300), got)!;
      expect(c.expiresAt, got.add(const Duration(minutes: 5)));
      expect(c.left(got.add(const Duration(seconds: 61))).inSeconds, 239);
      expect(c.expired(got.add(const Duration(minutes: 5))), isTrue);
      expect('$c', isNot(contains('482913')));
      expect('$c', isNot(contains('SECRET')));
      expect(RewardCredential.fromJson({'credential': {}}, got), isNull);
      expect(
        RewardCredential.fromJson({
          'credential': {'token': 't', 'code': '12', 'ttlSeconds': 300},
        }, got),
        isNull,
      );
    });

    test('M6C.2: the debug REST log redacts the token and the code', () {
      final lines = <String>[];
      final log = RestLogger(level: RestLogLevel.full, sink: lines.add);
      log.response(
        'POST',
        Uri.parse('http://x/me/loyalty/rewards/lrw_1/code'),
        201,
        '{"credential":{"id":"lrc_1","token":"ffr1.SECRET-TOKEN","code":"482913","ttlSeconds":300}}',
      );
      final all = lines.join('\n');
      expect(all, isNot(contains('SECRET-TOKEN')));
      expect(all, isNot(contains('482913')));
    });

    test('a card opens its own reward (same campaign, same issue time)', () {
      final card = RewardCard.fromJson({
        'enrolmentId': 'e1',
        'campaignId': 'c1',
        'status': 'completed',
        'completed': true,
        'reward': {
          'status': 'issued',
          'issuedAt': '2027-01-10T06:00:00.000Z',
          'expiresAt': null,
        },
      })!;
      final older = MemberReward.fromJson(
        _reward(id: 'old', issuedAt: '2026-11-01T06:00:00.000Z'),
      )!;
      final mine = MemberReward.fromJson(_reward(id: 'mine'))!;
      expect(rewardForCard(card, [older, mine])?.id, 'mine');
      expect(rewardForCard(card, [older]), isNull);
    });

    test('M6C.4: the timeline is built from the dated fields, in order', () {
      final c = RewardCase.fromJson(
        _case(
            status: 'resolved',
            outcome: 'redemption_stands',
            decidedAt: '2027-01-17T08:00:00.000Z',
          )
          ..['submissions'] = [
            ...(_case()['submissions'] as List),
            {
              'kind': 'information',
              'explanation': 'Tuesday morning',
              'at': '2027-01-16T08:00:00.000Z',
            },
          ],
      )!;
      expect(rewardCaseTimeline(c).map((e) => e.kind).toList(), [
        'opened',
        'information',
        'decided',
      ]);
    });

    test('refusals map to the member\'s words; codes never show', () {
      expect(rewardCodeRefusalKey('reward_held'), 'rewards.code.no.review');
      expect(rewardCodeRefusalKey('reward_expired'), 'rewards.code.no.expired');
      expect(
        rewardCodeRefusalKey('redemption_not_configured'),
        'rewards.code.no.unavailable',
      );
      expect(
        rewardCodeRefusalKey('rate_limited'),
        'rewards.code.no.rateLimited',
      );
      expect(
        rewardCodeRefusalKey(null, offline: true),
        'rewards.code.no.offline',
      );
      expect(rewardCodeRefusalKey('weird'), 'rewards.code.no.generic');
    });
  });

  group('D-R70 transactional time', () {
    test('24-hour EAT in both languages, whatever the phone zone', () {
      final at = DateTime.utc(2026, 12, 21, 21, 28);
      expect(rewardStamp(at, 'en'), '22 Dec 2026, 00:28 EAT');
      expect(rewardStamp(at, 'sw'), '22 Des 2026, 00:28 EAT');
      expect(rewardClock(DateTime.utc(2027, 1, 15, 12, 5)), '15:05 EAT');
    });
  });

  group('D-R62/D-R67/D-R68 the gym could not hand it over', () {
    Map<String, dynamic> unavailable({
      bool reported = false,
      bool review = false,
    }) => {
      ..._reward(expiresAt: '2027-01-22T07:00:00.000Z'),
      'fulfilmentIssue': {
        'at': '2027-01-15T06:00:00.000Z',
        'reason': 'out_of_stock',
        'gym': {'id': 'gym_1', 'name': 'Zanzibar Fitness Centre'},
        'protectedUntil': '2027-01-22T06:00:00.000Z',
        'underReview': review,
        'memberReportedAt': reported ? '2027-01-15T06:30:00.000Z' : null,
      },
      'fulfilmentHistory': [
        {
          'at': '2027-01-15T06:00:00.000Z',
          'reason': 'out_of_stock',
          'gym': {'id': 'gym_1', 'name': 'Zanzibar Fitness Centre'},
          'resolved': false,
          'resolution': null,
          'note': 'Blender broken (internal)',
        },
      ],
      'expiryAdjustment': {
        'reason': 'reward_unavailable_at_gym',
        'originalExpiresAt': '2027-01-17T07:00:00.000Z',
      },
      'canReportUnavailable': true,
    };

    for (final lang in ['en', 'sw']) {
      apiTest('$lang: notice, protected date, original date, guidance, '
          'history; never the staff note', (t, api) async {
        api.on('GET /me/loyalty/rewards/lrw_1', {'reward': unavailable()});
        await pumpPage(
          t,
          api,
          MemberRewardItemPage(rewardId: 'lrw_1', now: _now),
          user: _member,
          lang: lang,
          size: const Size(400, 2000),
        );
        expect(_k('reward-unav-notice'), findsOneWidget);
        final until = t.widget<Text>(_k('reward-unav-until')).data!;
        expect(until, contains('22 Jan 2027, 09:00 EAT'));
        expect(_k('reward-item-extended'), findsOneWidget);
        expect(
          t.widget<Text>(_k('reward-item-extended')).data,
          contains('17 Jan 2027, 10:00 EAT'),
        );
        expect(_k('reward-unav-report'), findsOneWidget);
        expect(find.textContaining('Blender'), findsNothing);
        // The reward can still be used: the show-code button stays.
        expect(_k('reward-item-show'), findsOneWidget);
        expect(
          find.text(FFLocale.textOf(lang, 'rewards.unav.history')!),
          findsOneWidget,
        );
      });
    }

    apiTest('tell FitFlex: one report, then it says it was sent', (
      t,
      api,
    ) async {
      var told = false;
      api.on('GET /me/loyalty/rewards/lrw_1', {'reward': unavailable()});
      api.on('POST /me/loyalty/rewards/lrw_1/fulfilment-report', {
        'report': {
          'rewardId': 'lrw_1',
          'reportedAt': '2027-01-15T06:30:00.000Z',
        },
      });
      await pumpPage(
        t,
        api,
        MemberRewardItemPage(rewardId: 'lrw_1', now: _now),
        user: _member,
        size: const Size(400, 2000),
      );
      api.on('GET /me/loyalty/rewards/lrw_1', {
        'reward': unavailable(reported: true),
      });
      await _tap(t, _k('reward-unav-report'));
      await t.pumpAndSettle();
      told = api.sent('POST', '/me/loyalty/rewards/lrw_1/fulfilment-report');
      expect(told, isTrue);
      expect(_k('reward-unav-report'), findsNothing);
      expect(_k('reward-unav-reported'), findsOneWidget);
      expect(
        t.widget<Text>(_k('reward-unav-report-message')).data,
        FFLocale.textOf('en', 'rewards.unav.report.sent')!,
      );
    });

    apiTest('under review: the reward will not expire while FitFlex checks', (
      t,
      api,
    ) async {
      api.on('GET /me/loyalty/rewards/lrw_1', {
        'reward': unavailable(review: true),
      });
      await pumpPage(
        t,
        api,
        MemberRewardItemPage(rewardId: 'lrw_1', now: _now),
        user: _member,
        size: const Size(400, 2000),
      );
      expect(
        t.widget<Text>(_k('reward-unav-until')).data,
        FFLocale.textOf('en', 'rewards.unav.review')!,
      );
    });

    apiTest('after the notice window: no notice; history kept; still '
        'reportable while the incident is open', (t, api) async {
      api.on('GET /me/loyalty/rewards/lrw_1', {
        'reward': {...unavailable(), 'fulfilmentIssue': null},
      });
      await pumpPage(
        t,
        api,
        MemberRewardItemPage(rewardId: 'lrw_1', now: _now),
        user: _member,
        size: const Size(400, 2000),
      );
      expect(_k('reward-unav-notice'), findsNothing);
      expect(_k('reward-unav-report'), findsOneWidget);
      expect(
        find.text(FFLocale.textOf('en', 'rewards.unav.history')!),
        findsOneWidget,
      );
    });
  });

  group('M6C.1 reward details', () {
    apiTest('ready: facts in EAT and the show-code button', (t, api) async {
      api.on('GET /me/loyalty/rewards/lrw_1', {'reward': _reward()});
      api.on('GET /me/loyalty/campaigns/c1', {
        'campaign': {
          'terms': {'terms': _bi('One per member', 'Moja kwa mwanachama')},
        },
      });
      final seen = <String>[];
      await pumpPage(
        t,
        api,
        MemberRewardItemPage(rewardId: 'lrw_1', now: _now),
        user: _member,
        size: const Size(400, 1600),
        extraRoutes: _routes(seen),
      );
      expect(_k('reward-item-state-ready'), findsOneWidget);
      expect(find.text('Complimentary smoothie'), findsOneWidget);
      // 21:00 UTC on 10 Feb is midnight in Dar es Salaam: 11 Feb.
      expect(t.widget<Text>(_k('reward-item-expiry')).data, contains('11'));
      expect(_k('reward-item-terms'), findsOneWidget);
      await _tap(t, _k('reward-item-show'));
      await t.pumpAndSettle();
      expect(seen, ['/member/rewards/items/lrw_1/code']);
    });

    for (final (name, json) in [
      (
        'temporarily unavailable',
        _reward(
          state: 'paused',
          available: false,
          unavailableReason: 'redemption_temporarily_unavailable',
        ),
      ),
      (
        'under review',
        _reward(
          state: 'being_checked',
          available: false,
          unavailableReason: 'reward_held',
        ),
      ),
      ('expired', _reward(state: 'expired', available: false)),
      (
        'redeemed',
        _reward(
          status: 'redeemed',
          available: false,
          reference: 'FFR-7K2Q9M',
          history: [_entry('FFR-7K2Q9M')],
        ),
      ),
      ('cancelled', _reward(status: 'voided', available: false)),
    ]) {
      apiTest('$name: no redeem control without server entitlement', (
        t,
        api,
      ) async {
        api.on('GET /me/loyalty/rewards/lrw_1', {'reward': json});
        await pumpPage(
          t,
          api,
          MemberRewardItemPage(rewardId: 'lrw_1', now: _now),
          user: _member,
          size: const Size(400, 1600),
        );
        expect(_k('reward-item-show'), findsNothing);
        expect(_k('reward-item-note'), findsOneWidget);
        expect(api.sent('POST', '/me/loyalty/rewards/lrw_1/code'), isFalse);
      });
    }

    apiTest('restored: the original use stays listed as corrected; only the '
        'standing use can be reported', (t, api) async {
      api.on('GET /me/loyalty/rewards/lrw_1', {
        'reward': _reward(
          history: [
            _entry(
              'FFR-AAA111',
              status: 'corrected',
              correctedAt: '2027-01-14T10:00:00.000Z',
            ),
          ],
        ),
      });
      await pumpPage(
        t,
        api,
        MemberRewardItemPage(rewardId: 'lrw_1', now: _now),
        user: _member,
        size: const Size(400, 1800),
      );
      expect(_k('reward-item-state-restored'), findsOneWidget);
      expect(_k('reward-history-FFR-AAA111'), findsOneWidget);
      expect(find.text('Corrected'), findsOneWidget);
      expect(_k('reward-history-report-FFR-AAA111'), findsNothing);
      expect(_k('reward-item-show'), findsOneWidget);
    });

    apiTest('Swahili, small screen, large text: no overflow', (t, api) async {
      api.on('GET /me/loyalty/rewards/lrw_1', {
        'reward': _reward(history: [_entry('FFR-AAA111', status: 'corrected')]),
      });
      final errors = await captureFlutterErrors(() async {
        await pumpPage(
          t,
          api,
          MemberRewardItemPage(rewardId: 'lrw_1', now: _now),
          user: _member,
          lang: 'sw',
          size: const Size(320, 2400),
          textScale: 2.0,
        );
      });
      expect(errors, isEmpty);
      expect(find.text('Umerudishiwa'), findsOneWidget);
      expect(find.text('Onyesha msimbo wa zawadi yangu'), findsOneWidget);
    });
  });

  group('M6C.2/M6C.3 code and confirmation', () {
    Future<void> pumpCode(
      WidgetTester t,
      RecordingApi api, {
      DateTime Function()? clock,
      String lang = 'en',
    }) async {
      await pumpPage(
        t,
        api,
        MemberRewardCodePage(rewardId: 'lrw_1', clock: clock),
        user: _member,
        lang: lang,
        size: const Size(400, 1400),
        settle: false,
        keepRequests: true,
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
    }

    apiTest('one code from the server; success only when the server says '
        'the reward was used', (t, api) async {
      var redeemed = false;
      api.on('POST /me/loyalty/rewards/lrw_1/code', _credential());
      api.onCall(
        'GET /me/loyalty/rewards/lrw_1',
        (_) => {
          'reward': redeemed
              ? _reward(
                  status: 'redeemed',
                  available: false,
                  reference: 'FFR-7K2Q9M',
                  history: [
                    _entry('FFR-7K2Q9M', at: '2027-01-15T07:01:00.000Z'),
                  ],
                )
              : _reward(),
        },
      );
      await pumpCode(t, api);
      expect(api.where('POST', '/me/loyalty/rewards/lrw_1/code'), hasLength(1));
      expect(_k('reward-code-qr'), findsOneWidget);
      expect(find.text('482 913'), findsOneWidget);
      expect(
        t.widget<Text>(_k('reward-code-countdown')).data,
        matches(RegExp(r'(4:5\d|5:00)')),
      );
      expect(_k('reward-code-waiting'), findsOneWidget);
      // Polling while the code is live; still not "confirmed".
      await t.pump(const Duration(seconds: 3));
      await t.pump(const Duration(milliseconds: 50));
      expect(api.sent('GET', '/me/loyalty/rewards/lrw_1'), isTrue);
      expect(_k('reward-code-confirmed'), findsNothing);
      redeemed = true;
      await t.pump(const Duration(seconds: 3));
      await t.pump(const Duration(milliseconds: 50));
      expect(_k('reward-code-confirmed'), findsOneWidget);
      expect(t.widget<Text>(_k('reward-code-reference')).data, 'FFR-7K2Q9M');
      // The code is gone from the screen once it is used.
      expect(_k('reward-code-qr'), findsNothing);
      expect(find.text('482 913'), findsNothing);
      // Polling stops.
      final n = api.where('GET', '/me/loyalty/rewards/lrw_1').length;
      await t.pump(const Duration(seconds: 10));
      expect(api.where('GET', '/me/loyalty/rewards/lrw_1'), hasLength(n));
    });

    apiTest('the countdown ending is not success: the code ends, the reward '
        'stays valid, polling stops', (t, api) async {
      var now = DateTime.utc(2030, 1, 1);
      api.on('POST /me/loyalty/rewards/lrw_1/code', _credential(ttl: 5));
      api.on('GET /me/loyalty/rewards/lrw_1', {'reward': _reward()});
      await pumpCode(t, api, clock: () => now);
      expect(_k('reward-code-qr'), findsOneWidget);
      now = now.add(const Duration(seconds: 6));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(milliseconds: 50));
      expect(_k('reward-code-expired'), findsOneWidget);
      expect(_k('reward-code-confirmed'), findsNothing);
      expect(find.text('482 913'), findsNothing);
      final n = api.where('GET', '/me/loyalty/rewards/lrw_1').length;
      await t.pump(const Duration(seconds: 12));
      expect(api.where('GET', '/me/loyalty/rewards/lrw_1'), hasLength(n));
      // A new code is one deliberate tap away.
      await _tap(t, _k('reward-code-again'));
      expect(api.where('POST', '/me/loyalty/rewards/lrw_1/code'), hasLength(2));
    });

    apiTest('duplicate taps make one request', (t, api) async {
      api.on('POST /me/loyalty/rewards/lrw_1/code', _credential());
      api.on('GET /me/loyalty/rewards/lrw_1', {'reward': _reward()});
      await pumpCode(t, api);
      final hold = api.hold('POST /me/loyalty/rewards/lrw_1/code');
      await _tap(t, _k('reward-code-new'));
      // While asking, the screen says so and offers nothing to tap again.
      expect(_k('reward-code-new'), findsNothing);
      expect(find.text(FFLocale().t('rewards.code.making')), findsWidgets);
      await t.tapAt(const Offset(200, 600));
      await t.pump();
      hold.complete();
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(api.where('POST', '/me/loyalty/rewards/lrw_1/code'), hasLength(2));
    });

    apiTest('connection lost while waiting: code kept, never success', (
      t,
      api,
    ) async {
      api.on('POST /me/loyalty/rewards/lrw_1/code', _credential());
      api.onCall('GET /me/loyalty/rewards/lrw_1', (_) => throw Exception('x'));
      await pumpCode(t, api);
      await t.pump(const Duration(seconds: 3));
      await t.pump(const Duration(milliseconds: 50));
      expect(_k('reward-code-offline'), findsOneWidget);
      expect(_k('reward-code-qr'), findsOneWidget);
      expect(_k('reward-code-confirmed'), findsNothing);
    });

    apiTest('background hides the code; on return it checks at once', (
      t,
      api,
    ) async {
      api.on('POST /me/loyalty/rewards/lrw_1/code', _credential());
      api.on('GET /me/loyalty/rewards/lrw_1', {'reward': _reward()});
      await pumpCode(t, api);
      api.clear();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump();
      expect(_k('reward-code-hidden'), findsOneWidget);
      expect(find.text('482 913'), findsNothing);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(_k('reward-code-qr'), findsOneWidget);
      expect(api.sent('GET', '/me/loyalty/rewards/lrw_1'), isTrue);
    });

    apiTest('signing out drops the code', (t, api) async {
      api.on('POST /me/loyalty/rewards/lrw_1/code', _credential());
      api.on('GET /me/loyalty/rewards/lrw_1', {'reward': _reward()});
      await pumpPage(
        t,
        api,
        const MemberRewardCodePage(rewardId: 'lrw_1'),
        user: _member,
        size: const Size(400, 1400),
        settle: false,
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(find.text('482 913'), findsOneWidget);
      final ctx = t.element(find.byType(MemberRewardCodePage));
      await AppScope.of(ctx).auth.signOut();
      await t.pump();
      expect(find.text('482 913'), findsNothing);
      expect(_k('reward-code-qr'), findsNothing);
    });

    for (final (status, code, key) in [
      (409, 'reward_held', 'rewards.code.no.review'),
      (409, 'reward_expired', 'rewards.code.no.expired'),
      (409, 'redemption_paused', 'rewards.code.no.unavailable'),
      (503, 'redemption_not_configured', 'rewards.code.no.unavailable'),
      (429, 'rate_limited', 'rewards.code.no.rateLimited'),
      (409, 'reward_not_available', 'rewards.code.no.notAvailable'),
    ]) {
      apiTest('refused ($code): the member is told why, no code shown', (
        t,
        api,
      ) async {
        api.fail('POST /me/loyalty/rewards/lrw_1/code', status, {
          'error': code,
        });
        await pumpCode(t, api);
        final l = FFLocale();
        expect(find.text(l.t('$key.title')), findsOneWidget);
        expect(_k('reward-code-qr'), findsNothing);
        expect(
          _k('reward-code-retry'),
          status == 429 || status == 503 ? findsOneWidget : findsNothing,
        );
      });
    }

    apiTest('already used elsewhere: shows the server\'s record', (
      t,
      api,
    ) async {
      api.fail('POST /me/loyalty/rewards/lrw_1/code', 409, {
        'error': 'already_redeemed',
      });
      api.on('GET /me/loyalty/rewards/lrw_1', {
        'reward': _reward(
          status: 'redeemed',
          available: false,
          reference: 'FFR-7K2Q9M',
          history: [_entry('FFR-7K2Q9M')],
        ),
      });
      await pumpCode(t, api);
      expect(_k('reward-code-confirmed'), findsOneWidget);
    });

    apiTest('the reward is put under review while the code is shown', (
      t,
      api,
    ) async {
      var held = false;
      api.on('POST /me/loyalty/rewards/lrw_1/code', _credential());
      api.onCall(
        'GET /me/loyalty/rewards/lrw_1',
        (_) => {
          'reward': held
              ? _reward(
                  state: 'being_checked',
                  available: false,
                  unavailableReason: 'reward_held',
                )
              : _reward(),
        },
      );
      await pumpCode(t, api);
      held = true;
      await t.pump(const Duration(seconds: 3));
      await t.pump(const Duration(milliseconds: 50));
      expect(
        find.text(FFLocale().t('rewards.code.no.review.title')),
        findsOneWidget,
      );
      expect(_k('reward-code-qr'), findsNothing);
    });

    apiTest('A3 race: a late answer about the old code never stops or '
        'replaces the new one', (t, api) async {
      var now = DateTime.utc(2030, 1, 1);
      var ttl = 5;
      var gets = 0;
      api.onCall(
        'POST /me/loyalty/rewards/lrw_1/code',
        (_) => _credential(ttl: ttl),
      );
      api.onCall('GET /me/loyalty/rewards/lrw_1', (_) {
        gets++;
        // The first (held) answer is about the old code and would end it.
        return {
          'reward': gets == 1
              ? _reward(
                  state: 'being_checked',
                  available: false,
                  unavailableReason: 'reward_held',
                )
              : _reward(),
        };
      });
      final hold = api.hold('GET /me/loyalty/rewards/lrw_1');
      await pumpCode(t, api, clock: () => now);
      // The code runs out; the final check is still in flight.
      now = now.add(const Duration(seconds: 6));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(milliseconds: 50));
      expect(_k('reward-code-expired'), findsOneWidget);
      expect(api.where('GET', '/me/loyalty/rewards/lrw_1'), hasLength(1));
      // The member makes a new code.
      ttl = 300;
      await _tap(t, _k('reward-code-again'));
      await t.pump(const Duration(milliseconds: 50));
      expect(_k('reward-code-qr'), findsOneWidget);
      // Now the old request finishes.
      hold.complete();
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(
        _k('reward-code-qr'),
        findsOneWidget,
        reason: 'stale answer ignored',
      );
      expect(
        find.text(FFLocale().t('rewards.code.no.review.title')),
        findsNothing,
      );
      expect(_k('reward-code-offline'), findsNothing);
      // The new countdown and polling keep going.
      final before = t.widget<Text>(_k('reward-code-countdown')).data;
      now = now.add(const Duration(seconds: 3));
      await t.pump(const Duration(seconds: 3));
      await t.pump(const Duration(milliseconds: 50));
      expect(t.widget<Text>(_k('reward-code-countdown')).data, isNot(before));
      expect(api.where('GET', '/me/loyalty/rewards/lrw_1'), hasLength(2));
      expect(_k('reward-code-qr'), findsOneWidget);
    });

    apiTest('A3: a late failure about the old code does not mark the new one '
        'offline', (t, api) async {
      var now = DateTime.utc(2030, 1, 1);
      var ttl = 5;
      var gets = 0;
      api.onCall(
        'POST /me/loyalty/rewards/lrw_1/code',
        (_) => _credential(ttl: ttl),
      );
      api.onCall('GET /me/loyalty/rewards/lrw_1', (_) {
        gets++;
        if (gets == 1) throw Exception('network');
        return {'reward': _reward()};
      });
      final hold = api.hold('GET /me/loyalty/rewards/lrw_1');
      await pumpCode(t, api, clock: () => now);
      now = now.add(const Duration(seconds: 6));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(milliseconds: 50));
      ttl = 300;
      await _tap(t, _k('reward-code-again'));
      hold.complete();
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(_k('reward-code-qr'), findsOneWidget);
      expect(_k('reward-code-offline'), findsNothing);
    });

    apiTest('A3: one status request at a time, never overlapping', (
      t,
      api,
    ) async {
      api.on('POST /me/loyalty/rewards/lrw_1/code', _credential());
      api.on('GET /me/loyalty/rewards/lrw_1', {'reward': _reward()});
      final hold = api.hold('GET /me/loyalty/rewards/lrw_1');
      await pumpCode(t, api);
      // Within the 12 s request timeout: the first check is still waiting.
      for (var i = 0; i < 3; i++) {
        await t.pump(const Duration(seconds: 3));
      }
      // Resuming from the background while one is in flight adds none.
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump();
      expect(api.where('GET', '/me/loyalty/rewards/lrw_1'), hasLength(1));
      hold.complete();
      await t.pump();
      await t.pump(const Duration(seconds: 3));
      await t.pump(const Duration(milliseconds: 50));
      expect(api.where('GET', '/me/loyalty/rewards/lrw_1'), hasLength(2));
    });

    apiTest('A3: offline checks back off (bounded) and return to every 3 s '
        'once answers arrive', (t, api) async {
      var down = true;
      api.on('POST /me/loyalty/rewards/lrw_1/code', _credential());
      api.onCall('GET /me/loyalty/rewards/lrw_1', (_) {
        if (down) throw Exception('network');
        return {'reward': _reward()};
      });
      await pumpCode(t, api);
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(seconds: 1));
      }
      // 3 s, then 6, 12, (15 max): at most 3 requests in 30 s instead of 10.
      final offline = api.where('GET', '/me/loyalty/rewards/lrw_1').length;
      expect(offline, inInclusiveRange(2, 3));
      expect(_k('reward-code-offline'), findsOneWidget);
      down = false;
      for (var i = 0; i < 15; i++) {
        await t.pump(const Duration(seconds: 1));
      }
      expect(_k('reward-code-offline'), findsNothing);
      final back = api.where('GET', '/me/loyalty/rewards/lrw_1').length;
      for (var i = 0; i < 9; i++) {
        await t.pump(const Duration(seconds: 1));
      }
      expect(api.where('GET', '/me/loyalty/rewards/lrw_1').length - back, 3);
    });

    apiTest('A3: the code runs out in the background; on return it ends and '
        'checks once, no polling', (t, api) async {
      var now = DateTime.utc(2030, 1, 1);
      api.on('POST /me/loyalty/rewards/lrw_1/code', _credential(ttl: 5));
      api.on('GET /me/loyalty/rewards/lrw_1', {'reward': _reward()});
      await pumpCode(t, api, clock: () => now);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump();
      api.clear();
      now = now.add(const Duration(seconds: 20));
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(_k('reward-code-expired'), findsOneWidget);
      expect(api.where('GET', '/me/loyalty/rewards/lrw_1'), hasLength(1));
      await t.pump(const Duration(seconds: 12));
      expect(api.where('GET', '/me/loyalty/rewards/lrw_1'), hasLength(1));
    });

    apiTest('Swahili code screen: digits read one by one', (t, api) async {
      final semantics = t.ensureSemantics();
      api.on('POST /me/loyalty/rewards/lrw_1/code', _credential());
      api.on('GET /me/loyalty/rewards/lrw_1', {'reward': _reward()});
      await pumpCode(t, api, lang: 'sw');
      expect(find.text('Msimbo wa zawadi yako'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Namba ya zawadi 4 8 2 9 1 3'),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  group('M6C.4 report a problem', () {
    Future<void> pumpProblem(
      WidgetTester t,
      RecordingApi api, {
      String at = '2027-01-12T09:00:00.000Z',
    }) async {
      api.on('GET /me/loyalty/rewards/lrw_1', {
        'reward': _reward(
          status: 'redeemed',
          available: false,
          reference: 'FFR-7K2Q9M',
          history: [_entry('FFR-7K2Q9M', at: at)],
        ),
      });
      await pumpPage(
        t,
        api,
        MemberRewardProblemPage(
          rewardId: 'lrw_1',
          reference: 'FFR-7K2Q9M',
          now: _now,
        ),
        user: _member,
        size: const Size(400, 2400),
        extraRoutes: _routes([]),
      );
    }

    apiTest('needs a reason and words; a failed send keeps the text and the '
        'retry reuses its key', (t, api) async {
      await pumpProblem(t, api);
      expect(_k('reward-problem-window'), findsOneWidget);
      await _tap(t, _k('reward-problem-send'));
      expect(_k('reward-problem-field-error'), findsOneWidget);
      expect(
        api.sent('POST', '/me/loyalty/redemptions/FFR-7K2Q9M/dispute'),
        isFalse,
      );
      await _tap(t, _k('reward-problem-reason-reward_not_received'));
      await t.enterText(
        _k('reward-problem-text'),
        'Staff said the bar was closed',
      );
      api.fail('POST /me/loyalty/redemptions/FFR-7K2Q9M/dispute', 500);
      await _tap(t, _k('reward-problem-send'));
      await t.pumpAndSettle();
      expect(_k('reward-problem-send-error'), findsOneWidget);
      expect(find.text('Staff said the bar was closed'), findsOneWidget);
      api.heal('POST /me/loyalty/redemptions/FFR-7K2Q9M/dispute');
      api.on('POST /me/loyalty/redemptions/FFR-7K2Q9M/dispute', {
        'case': _case(),
      });
      await _tap(t, _k('reward-problem-send'));
      await t.pumpAndSettle();
      final sent = api.where(
        'POST',
        '/me/loyalty/redemptions/FFR-7K2Q9M/dispute',
      );
      expect(sent, hasLength(2));
      final a = sent[0].body as Map, b = sent[1].body as Map;
      expect(b['idempotencyKey'], a['idempotencyKey']);
      expect(b['reason'], 'reward_not_received');
      expect(b['explanation'], 'Staff said the bar was closed');
      expect(b.containsKey('evidenceRefs'), isFalse);
      expect(_k('reward-problem-sent'), findsOneWidget);
      expect(t.widget<Text>(_k('reward-problem-case-number')).data, 'lrk_1');
    });

    apiTest('after 30 days: still possible, reviewed as an exception', (
      t,
      api,
    ) async {
      await pumpProblem(t, api, at: '2026-12-01T09:00:00.000Z');
      expect(_k('reward-problem-late'), findsOneWidget);
    });

    apiTest('a duplicate is refused with a way to the existing case', (
      t,
      api,
    ) async {
      await pumpProblem(t, api);
      await _tap(t, _k('reward-problem-reason-incorrect_reward'));
      await t.enterText(_k('reward-problem-text'), 'Wrong flavour');
      api.fail('POST /me/loyalty/redemptions/FFR-7K2Q9M/dispute', 409, {
        'error': 'duplicate_submission',
      });
      await _tap(t, _k('reward-problem-send'));
      await t.pumpAndSettle();
      expect(
        find.text(FFLocale().t('rewards.caseError.duplicate_submission')),
        findsOneWidget,
      );
      expect(_k('reward-problem-see-cases'), findsOneWidget);
    });
  });

  group('M6C.4 cases and appeals', () {
    apiTest('my cases: empty, then listed with status', (t, api) async {
      api.on('GET /me/loyalty/redemption-cases', {'cases': []});
      await pumpPage(t, api, const MemberRewardCasesPage(), user: _member);
      expect(_k('reward-cases-empty'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      api.on('GET /me/loyalty/redemption-cases', {
        'cases': [
          _case(status: 'information_needed'),
          _case(id: 'lrk_2', kind: 'appeal', status: 'in_review'),
        ],
      });
      await pumpPage(t, api, const MemberRewardCasesPage(), user: _member);
      expect(_k('reward-case-lrk_1'), findsOneWidget);
      expect(find.text('Your reply needed'), findsOneWidget);
      expect(find.textContaining('Appeal'), findsOneWidget);
    });

    apiTest('FitFlex asks for more: the member answers; text kept on failure', (
      t,
      api,
    ) async {
      api.on('GET /me/loyalty/redemption-cases/lrk_1', {
        'case': _case(
          status: 'information_needed',
          info: {'at': '2027-01-16T08:00:00.000Z', 'message': null},
        ),
      });
      await pumpPage(
        t,
        api,
        const MemberRewardCasePage(caseId: 'lrk_1'),
        user: _member,
        size: const Size(400, 2400),
      );
      expect(_k('reward-case-info-request'), findsOneWidget);
      expect(_k('reward-case-event-information_requested'), findsOneWidget);
      await t.enterText(_k('reward-case-answer'), 'It was Tuesday at 7am');
      api.fail('POST /me/loyalty/redemption-cases/lrk_1/information', 500);
      await _tap(t, _k('reward-case-answer-send'));
      await t.pumpAndSettle();
      expect(find.text('It was Tuesday at 7am'), findsOneWidget);
      api.heal('POST /me/loyalty/redemption-cases/lrk_1/information');
      api.on('POST /me/loyalty/redemption-cases/lrk_1/information', {
        'case': _case(status: 'in_review'),
      });
      await _tap(t, _k('reward-case-answer-send'));
      await t.pumpAndSettle();
      final sent = api.where(
        'POST',
        '/me/loyalty/redemption-cases/lrk_1/information',
      );
      expect(sent, hasLength(2));
      expect(
        (sent[1].body as Map)['idempotencyKey'],
        (sent[0].body as Map)['idempotencyKey'],
      );
    });

    apiTest(
      'rejected: the decision, FitFlex\'s message and an appeal (7 days)',
      (t, api) async {
        final seen = <String>[];
        api.on('GET /me/loyalty/redemption-cases/lrk_1', {
          'case': _case(
            status: 'resolved',
            outcome: 'redemption_stands',
            decidedAt: '2027-01-17T08:00:00.000Z',
            message: 'The gym showed the smoothie was handed over at 07:02.',
            appeal: {
              'allowed': true,
              'deadline': '2027-01-24T08:00:00.000Z',
              'reason': null,
              'appealCaseIds': [],
            },
          ),
        });
        await pumpPage(
          t,
          api,
          const MemberRewardCasePage(caseId: 'lrk_1'),
          user: _member,
          size: const Size(400, 2600),
          extraRoutes: _routes(seen),
        );
        expect(_k('reward-case-outcome-redemption_stands'), findsOneWidget);
        expect(_k('reward-case-message'), findsOneWidget);
        expect(_k('reward-case-appeal-allowed'), findsOneWidget);
        await _tap(t, _k('reward-case-appeal-start'));
        await t.enterText(_k('reward-case-appeal-text'), 'short');
        await _tap(t, _k('reward-case-appeal-send'));
        expect(_k('reward-case-send-error'), findsOneWidget);
        expect(
          api.sent('POST', '/me/loyalty/redemption-cases/lrk_1/appeal'),
          isFalse,
        );
        await t.enterText(
          _k('reward-case-appeal-text'),
          'Receipt number 4471 shows nothing was given',
        );
        api.on('POST /me/loyalty/redemption-cases/lrk_1/appeal', {
          'case': _case(id: 'lrk_9', kind: 'appeal'),
        });
        await _tap(t, _k('reward-case-appeal-send'));
        await t.pumpAndSettle();
        expect(seen, ['/member/rewards/cases/lrk_9']);
      },
    );

    for (final reason in [
      'already_restored',
      'already_appealed',
      'appeal_window_closed',
      'not_a_party',
    ]) {
      apiTest('no appeal ($reason): explained, no appeal button', (
        t,
        api,
      ) async {
        api.on('GET /me/loyalty/redemption-cases/lrk_1', {
          'case': _case(
            status: 'resolved',
            outcome: 'redemption_stands',
            decidedAt: '2027-01-17T08:00:00.000Z',
            appeal: {
              'allowed': false,
              'deadline': '2027-01-24T08:00:00.000Z',
              'reason': reason,
              'appealCaseIds': ['lrk_9'],
            },
          ),
        });
        await pumpPage(
          t,
          api,
          const MemberRewardCasePage(caseId: 'lrk_1'),
          user: _member,
          size: const Size(400, 2400),
        );
        expect(_k('reward-case-appeal-closed'), findsOneWidget);
        expect(_k('reward-case-appeal-start'), findsNothing);
        expect(_k('reward-case-appeal-lrk_9'), findsOneWidget);
      });
    }

    apiTest('restored: a link to the reward that was given back', (
      t,
      api,
    ) async {
      final seen = <String>[];
      api.on('GET /me/loyalty/redemption-cases/lrk_1', {
        'case': _case(
          status: 'resolved',
          outcome: 'reward_restored',
          decidedAt: '2027-01-17T08:00:00.000Z',
          appeal: {
            'allowed': false,
            'deadline': null,
            'reason': 'already_restored',
            'appealCaseIds': [],
          },
        ),
      });
      api.on('GET /me/loyalty/rewards', {
        'rewards': [
          _reward(
            id: 'lrw_7',
            history: [_entry('FFR-7K2Q9M', status: 'corrected')],
          ),
        ],
      });
      await pumpPage(
        t,
        api,
        const MemberRewardCasePage(caseId: 'lrk_1'),
        user: _member,
        size: const Size(400, 2400),
        extraRoutes: _routes(seen),
      );
      expect(_k('reward-case-outcome-reward_restored'), findsOneWidget);
      await _tap(t, _k('reward-case-open-reward'));
      await t.pumpAndSettle();
      expect(seen, ['/member/rewards/items/lrw_7']);
    });

    apiTest('another member\'s case is not found', (t, api) async {
      api.fail('GET /me/loyalty/redemption-cases/lrk_x', 404, {
        'error': 'case_not_found',
      });
      await pumpPage(
        t,
        api,
        const MemberRewardCasePage(caseId: 'lrk_x'),
        user: _member,
      );
      expect(find.byKey(const Key('rewards-error')), findsOneWidget);
    });

    apiTest('Swahili case page at 320 px and large text: no overflow', (
      t,
      api,
    ) async {
      api.on('GET /me/loyalty/redemption-cases/lrk_1', {
        'case': _case(
          status: 'resolved',
          outcome: 'redemption_stands',
          decidedAt: '2027-01-17T08:00:00.000Z',
          appeal: {
            'allowed': true,
            'deadline': '2027-01-24T08:00:00.000Z',
            'reason': null,
            'appealCaseIds': [],
          },
        ),
      });
      final errors = await captureFlutterErrors(() async {
        await pumpPage(
          t,
          api,
          const MemberRewardCasePage(caseId: 'lrk_1'),
          user: _member,
          lang: 'sw',
          size: const Size(320, 3600),
          textScale: 2.0,
        );
      });
      expect(errors, isEmpty);
      expect(find.text('Kata rufaa dhidi ya uamuzi huu'), findsOneWidget);
    });
  });

  group('build switch', () {
    Map<String, dynamic> readyCard() => {
      'enrolmentId': 'e1',
      'campaignId': 'c1',
      'gymId': 'gym_1',
      'gymName': 'Zanzibar Fitness Centre',
      'name': _bi('Visit 3 times', 'Tembelea mara 3'),
      'rewardName': _bi('Complimentary smoothie', 'Smoothie ya bure'),
      'campaignStatus': 'active',
      'status': 'completed',
      'stamps': 3,
      'stampsRequired': 3,
      'completed': true,
      'reward': {
        'status': 'issued',
        'issuedAt': '2027-01-10T06:00:00.000Z',
        'expiresAt': '2027-02-10T21:00:00.000Z',
      },
    };

    apiTest('off: M5 behaviour, nothing of M6c is asked for or shown', (
      t,
      api,
    ) async {
      debugLoyaltyRedemptionOverride = false;
      final seen = <String>[];
      api.on('GET /me/loyalty/cards', {
        'cards': [readyCard()],
      });
      api.on('GET /me/loyalty/campaigns', {'campaigns': []});
      await pumpPage(
        t,
        api,
        MemberRewardsPage(now: _now),
        user: _member,
        size: const Size(400, 2000),
        extraRoutes: _routes(seen),
        keepRequests: true,
      );
      expect(api.sent('GET', '/me/loyalty/rewards'), isFalse);
      expect(_k('rewards-cases'), findsNothing);
      expect(find.textContaining('soon'), findsWidgets);
      await _tap(t, _k('reward-card-e1'));
      await t.pumpAndSettle();
      expect(seen, ['/member/rewards/cards/e1']);
    });

    apiTest('on: a ready card opens its reward; cases are one tap away', (
      t,
      api,
    ) async {
      final seen = <String>[];
      api.on('GET /me/loyalty/cards', {
        'cards': [readyCard()],
      });
      api.on('GET /me/loyalty/campaigns', {'campaigns': []});
      api.on('GET /me/loyalty/rewards', {
        'rewards': [_reward()],
      });
      await pumpPage(
        t,
        api,
        MemberRewardsPage(now: _now),
        user: _member,
        size: const Size(400, 2000),
        extraRoutes: _routes(seen),
      );
      expect(_k('rewards-cases'), findsOneWidget);
      expect(find.textContaining('show your code at the gym'), findsOneWidget);
      await _tap(t, _k('reward-card-e1'));
      await t.pumpAndSettle();
      expect(seen, ['/member/rewards/items/lrw_1']);
    });
  });
}
