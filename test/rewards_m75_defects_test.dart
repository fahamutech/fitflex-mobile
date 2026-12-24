// FitFlex Rewards · M7-5 defect closure in the app (synthetic data only):
// D-R131 one primary status, D-R133 a campaign FitFlex ended, D-R134 no raw
// field names or codes.
import 'package:fitflexmobile/screens/owner/campaigns/partner_campaign_detail_page.dart';
import 'package:fitflexmobile/screens/owner/campaigns/partner_campaigns_page.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/components/components.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/rewards/partner_campaign_strings.dart';
import 'package:fitflexmobile/shared/rewards/partner_campaigns.dart';
import 'package:fitflexmobile/shared/rewards/rewards_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/campaign_fixtures.dart';
import 'support/recording_api.dart';

Finder _k(String key) => find.byKey(Key(key));

void _seedDetail(RecordingApi api, Map<String, dynamic> campaign) {
  api.on('GET $cBase/campaign-settings', {'settings': cSettings()});
  api.on('GET $cBase/campaigns/lcp_1', {'campaign': campaign});
  api.on('GET $cBase/campaign-overview', cOverview([cRow()]));
  api.on('GET $cBase/campaigns/lcp_1/handover', cHandover());
  api.on('GET $cBase/campaigns/lcp_1/history', {'history': []});
}

Future<PageHost> _detail(
  WidgetTester t,
  RecordingApi api,
  Map<String, dynamic> campaign, {
  String lang = 'en',
}) {
  _seedDetail(api, campaign);
  return pumpPage(
    t,
    api,
    const PartnerCampaignDetailPage(gymId: cGym, campaignId: 'lcp_1'),
    user: cOwner,
    lang: lang,
    size: const Size(400, 3200),
  );
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    debugLoyaltyRewardsOverride = true;
    debugLoyaltyPartnerRedemptionOverride = true;
    debugLoyaltyPartnerCampaignsOverride = true;
  });
  tearDown(() {
    debugLoyaltyRewardsOverride = null;
    debugLoyaltyPartnerRedemptionOverride = null;
    debugLoyaltyPartnerCampaignsOverride = null;
  });

  group('D-R131 precedence (worked out on the device)', () {
    Map<String, dynamic> c(
      String status, [
      Map<String, dynamic> x = const {},
    ]) => {'status': status, ...x};

    test('terminated wins over everything', () {
      final s = campaignStanding(
        c('closing', {
          'terminated': true,
          'enrolmentClosed': true,
          'holdBy': null,
        }),
      );
      expect(s.primary, 'terminated');
      expect(s.operations.enrolment, isFalse);
      expect(s.operations.earning, isFalse);
      expect(s.operations.redemption, isTrue);
    });

    test('a FitFlex hold comes before the gym\'s own closure', () {
      for (final by in ['admin', 'system']) {
        final s = campaignStanding(
          c('paused', {'holdBy': by, 'enrolmentClosed': true}),
        );
        expect(s.primary, 'fitflex_restricted');
        expect(s.restrictions, ['fitflex_restricted', 'enrolment_closed']);
        expect(s.operations.earning, isFalse);
      }
    });

    test('gym pause comes before enrolment closed; both stay listed', () {
      final s = campaignStanding(
        c('paused', {'holdBy': 'owner', 'enrolmentClosed': true}),
      );
      expect(s.primary, 'gym_paused');
      expect(s.restrictions, ['gym_paused', 'enrolment_closed']);
    });

    test('enrolment closed alone, and plain running', () {
      final closed = campaignStanding(c('active', {'enrolmentClosed': true}));
      expect(closed.primary, 'enrolment_closed');
      expect(closed.operations.enrolment, isFalse);
      expect(closed.operations.earning, isTrue);
      final running = campaignStanding(c('active'));
      expect(running.primary, 'active');
      expect(running.restrictions, isEmpty);
    });

    test('a hold that blocks collecting says so', () {
      final s = campaignStanding(
        c('paused', {'holdBy': 'admin', 'redemptionWhileHeld': 'blocked'}),
      );
      expect(s.operations.redemption, isFalse);
    });

    test(
      'draft, scheduled, rejected, ended and completed are not part of it',
      () {
        for (final st in [
          'draft',
          'pending_approval',
          'scheduled',
          'completed',
          'cancelled',
        ]) {
          final s = campaignStanding(c(st));
          expect(s.primary, isNull, reason: st);
          expect(s.operations.enrolment, isNull, reason: st);
        }
      },
    );

    test('the server\'s own answer is used when it sends one', () {
      final s = campaignStanding({
        'status': 'active',
        'primaryStatus': 'termination_review',
        'restrictions': ['termination_review', 'enrolment_closed', 'made_up'],
        'operations': {'enrolment': false, 'earning': true, 'redemption': true},
        'terminationReview': {'underReview': true, 'since': '2027-01-10'},
      });
      expect(s.primary, 'termination_review');
      expect(s.restrictions, ['termination_review', 'enrolment_closed']);
      expect(s.underReview, isTrue);
      expect(s.operations.earning, isTrue);
    });

    test('a primary status this build does not know falls back safely', () {
      final s = campaignStanding({
        'status': 'active',
        'primaryStatus': 'something_new',
        'restrictions': ['something_new', 'gym_paused'],
        'operations': <String, dynamic>{},
      });
      expect(s.primary, 'gym_paused');
    });
  });

  group('D-R131 owner campaign screen', () {
    apiTest(
      'gym pause + closed enrolment: one primary message, the other under it',
      (t, api) async {
        final h = await _detail(
          t,
          api,
          cCampaign(
            status: 'paused',
            extra: {
              'holdBy': 'owner',
              'holdReasonCategory': 'reward_unavailable',
              'holdReason': 'Blender broken',
              'enrolmentClosed': true,
              'enrolmentClosedAt': '2027-01-20T09:00:00.000Z',
              'enrolmentCloseCategory': 'budget_limit',
            },
          ),
        );
        expect(_k('pc-primary-gym_paused'), findsOneWidget);
        expect(_k('pc-standing-gym_paused'), findsOneWidget);
        expect(_k('pc-standing-also-enrolment_closed'), findsOneWidget);
        // exactly one alert carries a primary status
        expect(
          find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('pc-standing-') &&
                w is FFAlert,
          ),
          findsOneWidget,
        );
        expect(find.textContaining('Blender broken'), findsOneWidget);
        expect(_k('pc-standing-op-enrolment-no'), findsOneWidget);
        expect(_k('pc-standing-op-earning-no'), findsOneWidget);
        expect(_k('pc-standing-op-redemption-yes'), findsOneWidget);
        expect(find.text(h.tr('pc.ps.gym_paused')), findsOneWidget);
      },
    );

    apiTest(
      'FitFlex hold + gym closure: the hold leads; its internal reason is never shown',
      (t, api) async {
        await _detail(
          t,
          api,
          cCampaign(
            status: 'paused',
            extra: {
              'holdBy': 'admin',
              'holdReason': 'INTERNAL fraud note',
              'holdReasonCategory': 'suspected_misuse',
              'redemptionWhileHeld': 'blocked',
              'enrolmentClosed': true,
              'enrolmentClosedAt': '2027-01-20T09:00:00.000Z',
            },
          ),
        );
        expect(_k('pc-primary-fitflex_restricted'), findsOneWidget);
        expect(_k('pc-standing-fitflex_restricted'), findsOneWidget);
        expect(_k('pc-standing-also-enrolment_closed'), findsOneWidget);
        expect(_k('pc-standing-op-redemption-no'), findsOneWidget);
        expect(find.textContaining('INTERNAL'), findsNothing);
        expect(find.textContaining('fraud'), findsNothing);
      },
    );

    for (final lang in ['en', 'sw']) {
      apiTest(
        'D-R132 FitFlex review ($lang): neutral words, what still works, nothing about the review',
        (t, api) async {
          final h = await _detail(
            t,
            api,
            cCampaign(
              extra: {
                'primaryStatus': 'termination_review',
                'restrictions': ['termination_review'],
                'operations': {
                  'enrolment': true,
                  'earning': true,
                  'redemption': true,
                },
                'terminationReview': {
                  'underReview': true,
                  'since': '2027-01-10T09:00:00.000Z',
                },
                // a future server must not be able to leak these through the app
                'terminationCategory': 'suspected_fraud',
                'terminationNote': 'collusion at reception',
              },
            ),
            lang: lang,
          );
          expect(_k('pc-standing-termination_review'), findsOneWidget);
          expect(
            find.textContaining(h.tr('pc.ps.review.body')),
            findsOneWidget,
          );
          expect(_k('pc-standing-op-enrolment-yes'), findsOneWidget);
          expect(_k('pc-standing-op-earning-yes'), findsOneWidget);
          expect(_k('pc-standing-op-redemption-yes'), findsOneWidget);
          expect(find.textContaining('fraud'), findsNothing);
          expect(find.textContaining('collusion'), findsNothing);
        },
      );
    }

    apiTest(
      'a server that does not say a review is open shows nothing about one',
      (t, api) async {
        await _detail(t, api, cCampaign());
        expect(_k('pc-standing-termination_review'), findsNothing);
        expect(_k('pc-l-status-active'), findsOneWidget);
      },
    );
  });

  group('D-R133 a campaign FitFlex ended', () {
    Map<String, dynamic> ended() => cCampaign(
      status: 'closing',
      extra: {
        'terminated': true,
        'terminatedAt': '2027-02-01T09:00:00.000Z',
        'enrolmentClosed': true,
        'enrolmentClosedAt': '2027-01-20T09:00:00.000Z',
        'enrolmentCloseCategory': 'budget_limit',
        'finalisedAt': null,
      },
    );

    for (final lang in ['en', 'sw']) {
      apiTest(
        'owner screen ($lang): one label, not styled as good news, commitments in view',
        (t, api) async {
          final h = await _detail(t, api, ended(), lang: lang);
          // one status label: no "Ending" beside "Ended", no highlighted stage
          expect(_k('pc-primary-terminated'), findsOneWidget);
          expect(find.text(h.tr('pc.status.closing')), findsNothing);
          expect(_k('pc-stages'), findsNothing);
          expect(
            t.widget<FFBadge>(_k('pc-primary-terminated')).tone,
            FFBadgeTone.danger,
          );
          expect(
            t.widget<FFAlert>(_k('pc-standing-terminated')).tone,
            FFAlertTone.error,
          );
          // what is still owed stays visible, and it is not called finished
          expect(_k('pc-terminated-owed'), findsOneWidget);
          expect(_k('pc-terminated-reconciling'), findsOneWidget);
          expect(find.text(h.tr('pc.l.st.completed')), findsNothing);
          // the gym's own earlier closure is told as a separate step, once
          expect(_k('pc-terminated-earlier'), findsOneWidget);
          expect(
            find.textContaining(h.tr('pc.l.cc.budget_limit')),
            findsOneWidget,
          );
          expect(
            find.textContaining(h.tr('pc.l.closeCat').split('{').first),
            findsNothing,
            reason: 'the closure reason is not presented as the ending reason',
          );
          expect(_k('pc-standing-op-enrolment-no'), findsOneWidget);
          expect(_k('pc-standing-op-earning-no'), findsOneWidget);
          expect(_k('pc-standing-op-redemption-yes'), findsOneWidget);
        },
      );
    }

    apiTest(
      'once reconciliation has finished it no longer says checks are running',
      (t, api) async {
        await _detail(
          t,
          api,
          cCampaign(
            status: 'completed',
            extra: {
              'terminated': true,
              'terminatedAt': '2027-02-01T09:00:00.000Z',
              'finalisedAt': '2027-03-10T09:00:00.000Z',
            },
          ),
        );
        expect(_k('pc-primary-terminated'), findsOneWidget);
        expect(_k('pc-terminated-reconciling'), findsNothing);
      },
    );

    apiTest(
      'campaign list: with the ended ones, primary badge, "1 member", what is owed',
      (t, api) async {
        api.on('GET $cBase/campaign-settings', {'settings': cSettings()});
        api.on(
          'GET $cBase/campaign-overview',
          cOverview([
            {
              ...cRow(
                id: 'lcp_t',
                status: 'closing',
                members: 1,
                attention: ['closing'],
              ),
              'terminated': true,
              'terminatedAt': '2027-02-01T09:00:00.000Z',
              'outstandingCommitments': 3,
            },
            cRow(id: 'lcp_one', members: 1),
            cRow(
              id: 'lcp_p',
              status: 'paused',
              members: 4,
              attention: [
                'held_by_fitflex',
                'enrolment_closed',
                'not_a_real_flag',
              ],
            ),
          ]),
        );
        api.on('GET $cBase/campaign-notices', cNotices(const []));
        final h = await pumpPage(
          t,
          api,
          const PartnerCampaignsPage(gymId: cGym),
          user: cOwner,
          size: const Size(400, 3200),
        );
        // the ended campaign is not among the current ones
        expect(_k('pc-row-lcp_t'), findsNothing);
        expect(_k('pc-row-lcp_one'), findsOneWidget);
        expect(find.textContaining('1 member ·'), findsOneWidget);
        expect(find.textContaining('1 members'), findsNothing);
        // an older server says a FitFlex hold only as a flag: still one badge,
        // and the chip that would repeat it is gone
        expect(_k('pc-primary-fitflex_restricted'), findsOneWidget);
        expect(find.text(h.tr('pc.att.held_by_fitflex')), findsNothing);
        expect(find.text(h.tr('pc.att.enrolment_closed')), findsOneWidget);
        expect(find.textContaining('not_a_real_flag'), findsNothing);
        await t.tap(_k('pc-ended-toggle'));
        await t.pumpAndSettle();
        expect(_k('pc-row-lcp_t'), findsOneWidget);
        expect(_k('pc-primary-terminated'), findsOneWidget);
        expect(find.text(h.tr('pc.status.closing')), findsNothing);
        expect(find.text(h.tr('pc.att.closing')), findsNothing);
        expect(_k('pc-row-owed-lcp_t'), findsOneWidget);
      },
    );
  });

  group('D-R134 readable labels', () {
    // every field the server validates or FitFlex can ask a change to
    const serverFields = [
      'name',
      'description',
      'rewardName',
      'rewardDescription',
      'rewardType',
      'rewardImageUrl',
      'terms',
      'stampsRequired',
      'rewardValidityDays',
      'eligibleCategories',
      'qualifyingSources',
      'passVisitsRequired',
      'passWindowDays',
      'welcomeCredits',
      'inventoryTotal',
      'estimatedCostTzs',
      'startsAt',
      'endsAt',
      'proposedEndsAt',
      'objective',
      'visibility',
      'version',
      'name.en',
      'rewardName.sw',
    ];

    test(
      'every field has words in English and Swahili; unknown ones a general label',
      () {
        for (final f in [...serverFields, 'aFieldFromTheFuture', '']) {
          final key = campaignFieldLabelKey(f);
          for (final lang in ['en', 'sw']) {
            final words = FFLocale().tIn(lang, key);
            expect(words, isNot(key), reason: '$f ($lang) has no label');
            expect(words, isNot(contains('pc.')), reason: '$f ($lang)');
          }
        }
        expect(campaignFieldLabelKey('aFieldFromTheFuture'), 'pc.fl.other');
      },
    );

    test(
      'every refusal code the app knows has words in both languages; unknown ones general words',
      () {
        for (final code in [
          'version_conflict',
          'owner_required',
          'validation_failed',
          'admin_hold',
          'pass_exposure_review_required',
          'below_committed',
        ]) {
          final key = campaignErrorKey(ApiException(409, {'error': code}));
          expect(key, 'pc.e.$code');
          expect(kCampaignStringsEn.containsKey(key), isTrue, reason: key);
          expect(kCampaignStringsSw.containsKey(key), isTrue, reason: key);
        }
        expect(
          campaignErrorKey(ApiException(409, {'error': 'brand_new_code'})),
          'pc.e.generic',
        );
      },
    );

    test('field problems: a code without words becomes the general one', () {
      expect(
        campaignFieldErrors([
          {'path': 'rewardImageUrl', 'code': 'never_heard_of_it'},
          {'path': 'stampsRequired', 'code': 'out_of_range'},
        ]),
        {
          'rewardImageUrl': 'pc.fe.other',
          'stampsRequired': 'pc.fe.out_of_range',
        },
      );
    });

    test('the new status and feedback wording exists in both languages', () {
      for (final k in kCampaignStringsEn.keys.where(
        (k) =>
            k.startsWith('pc.ps.') ||
            k.startsWith('pc.tm.') ||
            k.startsWith('pc.fl.') ||
            k.startsWith('pc.rj.'),
      )) {
        expect(kCampaignStringsSw[k], isNotNull, reason: k);
        expect(kCampaignStringsSw[k], isNotEmpty, reason: k);
        expect(kCampaignStringsEn[k], isNot(contains('TZS')), reason: k);
      }
    });
  });
}
