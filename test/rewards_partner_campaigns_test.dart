// FitFlex Rewards M7-5A — partner campaign dashboard, notices, detail and the
// role-sensitive Rewards hub in the app (synthetic data only).
import 'dart:io';

import 'package:fitflexmobile/screens/owner/campaigns/partner_campaign_detail_page.dart';
import 'package:fitflexmobile/screens/owner/campaigns/partner_campaign_notices_page.dart';
import 'package:fitflexmobile/screens/owner/campaigns/partner_campaigns_page.dart';
import 'package:fitflexmobile/screens/owner/rewards/partner_rewards_hub_page.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/rewards/partner_campaign_strings.dart';
import 'package:fitflexmobile/shared/rewards/partner_campaign_strings_mobile.dart';
import 'package:fitflexmobile/shared/rewards/partner_campaigns.dart';
import 'package:fitflexmobile/shared/rewards/partner_redemption.dart';
import 'package:fitflexmobile/shared/rewards/rewards_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/campaign_fixtures.dart';
import 'support/recording_api.dart';

Finder _k(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pumpAndSettle();
}

List<RouteBase> _routes(List<String> seen) => [
  for (final p in [
    '/owner/rewards/:gymId/:a',
    '/owner/rewards/:gymId/:a/:b',
    '/owner/rewards/:gymId/:a/:b/:c',
    '/owner/rewards/:gymId/:a/:b/:c/:d',
  ])
    GoRoute(
      path: p,
      builder: (_, s) {
        seen.add('${s.uri}');
        return Scaffold(body: Text('ROUTE ${s.uri}'));
      },
    ),
];

void _seedDashboard(
  RecordingApi api, {
  bool owner = true,
  List<Map<String, dynamic>>? rows,
  List<Map<String, dynamic>> notices = const [],
}) {
  api.on('GET $cBase/campaign-settings', {'settings': cSettings(owner: owner)});
  api.on('GET $cBase/campaign-overview', cOverview(rows ?? [cRow()]));
  api.on('GET $cBase/campaign-notices', cNotices(notices));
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

  group('rules', () {
    test('D-R119 managing and redeeming are separate permissions', () {
      expect(canManageCampaigns(cOwner), isTrue);
      expect(canRedeemRewards(cOwner), isTrue);
      expect(canManageCampaigns(cManager), isTrue);
      expect(canRedeemRewards(cManager), isFalse);
      expect(canManageCampaigns(cRedeemer), isFalse);
      expect(canRedeemRewards(cRedeemer), isTrue);
      expect(canManageCampaigns(cBothStaff), isTrue);
      expect(canRedeemRewards(cBothStaff), isTrue);
      expect(canManageCampaigns(cPlainStaff), isFalse);
      expect(canRedeemRewards(cPlainStaff), isFalse);
      expect(canManageCampaigns({'userType': 'member'}), isFalse);
      expect(canManageCampaigns({'userType': 'admin'}), isFalse);
      expect(canManageCampaigns(null), isFalse);
    });

    test(
      'the campaign switch is separate, off by default and needs Rewards',
      () {
        debugLoyaltyPartnerCampaignsOverride = null;
        expect(kLoyaltyPartnerCampaigns, isFalse);
        expect(loyaltyPartnerCampaignsEnabled, isFalse);
        debugLoyaltyPartnerCampaignsOverride = true;
        expect(loyaltyPartnerCampaignsEnabled, isTrue);
        debugLoyaltyRewardsOverride = false;
        expect(loyaltyPartnerCampaignsEnabled, isFalse);
      },
    );

    test(
      'every campaign string exists in English and Swahili, holes match',
      () {
        final en = {...kCampaignStringsEn, ...kCampaignStringsMobileEn};
        final sw = {...kCampaignStringsSw, ...kCampaignStringsMobileSw};
        expect(en.length, greaterThan(540));
        expect(sw.keys.toSet(), en.keys.toSet());
        final holes = RegExp(r'\{\w+\}');
        final l = FFLocale();
        for (final k in en.keys) {
          expect(l.tIn('en', k), en[k], reason: 'not shadowed: $k');
          expect(sw[k], isNot(contains('[SW')), reason: k);
          expect(sw[k]!.trim(), isNotEmpty, reason: k);
          expect(
            holes.allMatches(sw[k]!).map((m) => m.group(0)).toSet(),
            holes.allMatches(en[k]!).map((m) => m.group(0)).toSet(),
            reason: k,
          );
          expect(en[k], isNot(contains('browser')), reason: k);
          expect(sw[k], isNot(contains('kivinjari')), reason: k);
        }
      },
    );

    test('errors are words, never codes', () {
      final l = FFLocale();
      for (final (status, code) in [
        (409, 'version_conflict'),
        (403, 'owner_required'),
        (403, 'acl_forbidden'),
        (404, 'feature_disabled'),
        (409, 'preview_stale'),
        (409, 'admin_hold'),
        (422, 'validation_failed'),
        (409, 'pass_exposure_review_required'),
        (500, null),
        (403, null),
        (409, 'something_new'),
      ]) {
        final text = campaignErrorMessage(
          l,
          ApiException(status, code == null ? null : {'error': code}),
        );
        expect(text, isNot(contains('_')), reason: '$code');
        expect(text, isNot(startsWith('pc.')), reason: '$code');
      }
      expect(campaignErrorMessage(l, Exception('socket')), l.t('pc.e.network'));
    });

    test(
      'dates are Tanzanian days; the last day is the day before the end instant',
      () {
        expect(eatDay(DateTime.parse('2027-01-09T21:00:00Z')), '2027-01-10');
        expect(lastDayOf(DateTime.parse('2027-04-09T21:00:00Z')), '2027-04-09');
        expect(formatTzs(1250000), 'TZS 1,250,000');
      },
    );

    test(
      'the generated strings match the generator header (not hand-edited)',
      () {
        final src = File(
          'lib/shared/rewards/partner_campaign_strings.dart',
        ).readAsStringSync();
        expect(src, contains('GENERATED'));
      },
    );
  });

  group('M7-5A hub (role-sensitive)', () {
    Future<List<String>> hub(
      WidgetTester t,
      RecordingApi api,
      Map<String, dynamic> user,
    ) async {
      final seen = <String>[];
      api.on('GET /owner/gyms', [
        {'id': cGym, 'name': 'Zanzibar Fitness Centre'},
      ]);
      _seedDashboard(
        api,
        notices: [cNotice('n1', 'handover_ready', action: true)],
      );
      await pumpPage(
        t,
        api,
        const PartnerRewardsHubPage(),
        user: user,
        extraRoutes: _routes(seen),
        keepRequests: true,
      );
      return seen;
    }

    apiTest('owner sees Overview, Campaigns, Give rewards and Activity', (
      t,
      api,
    ) async {
      final seen = await hub(t, api, cOwner);
      for (final g in ['overview', 'campaigns', 'redeem', 'activity']) {
        expect(_k('prewards-group-$g'), findsOneWidget, reason: g);
      }
      expect(_k('prewards-ov-live'), findsOneWidget);
      expect(_k('prewards-hub-redeem'), findsOneWidget);
      expect(find.textContaining('Action needed'), findsOneWidget);
      await _tap(t, _k('prewards-hub-campaigns'));
      expect(seen.single, '/owner/rewards/gym_a/campaigns');
    });

    apiTest('manager without redeem: campaigns only, never a redeem control', (
      t,
      api,
    ) async {
      await hub(t, api, cManager);
      expect(_k('prewards-hub-campaigns'), findsOneWidget);
      expect(_k('prewards-hub-notices'), findsOneWidget);
      for (final k in ['redeem', 'mistake', 'history', 'requests', 'cases']) {
        expect(_k('prewards-hub-$k'), findsNothing, reason: k);
      }
      expect(
        api.requests.where((r) => r.path.contains('/redemptions')),
        isEmpty,
      );
    });

    apiTest(
      'redeem-only staff: redeem and activity only, no campaign request made',
      (t, api) async {
        await hub(t, api, cRedeemer);
        expect(_k('prewards-hub-redeem'), findsOneWidget);
        expect(_k('prewards-hub-history'), findsOneWidget);
        expect(_k('prewards-hub-campaigns'), findsNothing);
        expect(_k('prewards-overview'), findsNothing);
        expect(api.requests.where((r) => r.path.contains('campaign')), isEmpty);
      },
    );

    apiTest('staff with both permissions sees both', (t, api) async {
      await hub(t, api, cBothStaff);
      expect(_k('prewards-hub-campaigns'), findsOneWidget);
      expect(_k('prewards-hub-redeem'), findsOneWidget);
    });

    apiTest(
      'staff with neither sees a plain no-access state and nothing is requested',
      (t, api) async {
        await hub(t, api, cPlainStaff);
        expect(_k('prewards-no-access'), findsOneWidget);
        expect(_k('prewards-hub-campaigns'), findsNothing);
        expect(_k('prewards-hub-redeem'), findsNothing);
        expect(api.requests.where((r) => r.path.contains('loyalty')), isEmpty);
      },
    );

    apiTest('campaign switch off: the hub is exactly the M6d hub', (
      t,
      api,
    ) async {
      debugLoyaltyPartnerCampaignsOverride = false;
      await hub(t, api, cOwner);
      expect(_k('prewards-hub-redeem'), findsOneWidget);
      expect(_k('prewards-hub-campaigns'), findsNothing);
      expect(_k('prewards-group-overview'), findsNothing);
      expect(api.requests.where((r) => r.path.contains('campaign')), isEmpty);
    });

    apiTest('overview figures failing does not block the rest of the hub', (
      t,
      api,
    ) async {
      api.on('GET /owner/gyms', [
        {'id': cGym, 'name': 'Zanzibar Fitness Centre'},
      ]);
      api.fail('GET $cBase/campaign-overview', 500);
      await pumpPage(t, api, const PartnerRewardsHubPage(), user: cOwner);
      expect(
        find.text('Campaign figures could not be loaded.'),
        findsOneWidget,
      );
      expect(_k('prewards-hub-redeem'), findsOneWidget);
    });
  });

  group('M7-5A dashboard', () {
    apiTest(
      'owner: role, totals, current and ended campaigns, attention in words',
      (t, api) async {
        final seen = <String>[];
        _seedDashboard(
          api,
          rows: [
            cRow(attention: ['inventory_critical']),
            cRow(
              id: 'lcp_2',
              status: 'draft',
              name: 'Welcome back',
              members: 0,
              committed: 0,
            ),
            cRow(id: 'lcp_3', status: 'completed', name: 'Old one', members: 0),
          ],
          notices: [cNotice('n1', 'inventory_critical')],
        );
        final h = await pumpPage(
          t,
          api,
          const PartnerCampaignsPage(gymId: cGym),
          user: cOwner,
          extraRoutes: _routes(seen),
        );
        expect(find.text(h.tr('pc.you.owner')), findsOneWidget);
        expect(_k('pc-total-live'), findsOneWidget);
        expect(_k('pc-row-lcp_1'), findsOneWidget);
        expect(_k('pc-row-lcp_2'), findsOneWidget);
        expect(
          _k('pc-row-lcp_3'),
          findsNothing,
          reason: 'ended ones are folded away',
        );
        expect(find.text(h.tr('pc.att.inventory_critical')), findsOneWidget);
        expect(find.text(h.tr('pc.status.active')), findsOneWidget);
        expect(
          find.textContaining('10 Jan 2027'),
          findsWidgets,
          reason: 'EAT day',
        );
        await _tap(t, _k('pc-ended-toggle'));
        expect(_k('pc-row-lcp_3'), findsOneWidget);
        await _tap(t, _k('pc-row-lcp_1'));
        expect(seen.single, '/owner/rewards/gym_a/campaigns/c/lcp_1');
      },
    );

    apiTest('manager: manager role line', (t, api) async {
      _seedDashboard(api, owner: false);
      final h = await pumpPage(
        t,
        api,
        const PartnerCampaignsPage(gymId: cGym),
        user: cManager,
      );
      expect(find.text(h.tr('pc.you.manager')), findsOneWidget);
    });

    apiTest('the first-campaign guide leads a manager to the wizard', (
      t,
      api,
    ) async {
      final seen = <String>[];
      _seedDashboard(api, rows: [], owner: false);
      await pumpPage(
        t,
        api,
        const PartnerCampaignsPage(gymId: cGym),
        user: cManager,
        extraRoutes: _routes(seen),
      );
      await _tap(t, _k('pc-new'));
      expect(seen.single, '/owner/rewards/gym_a/campaigns/new');
    });

    apiTest('someone who may only view gets no new-campaign control', (
      t,
      api,
    ) async {
      api.on('GET $cBase/campaign-settings', {
        'settings': cSettings(owner: false, caps: ['campaign.view']),
      });
      api.on('GET $cBase/campaign-overview', cOverview([cRow()]));
      api.on('GET $cBase/campaign-notices', cNotices([]));
      await pumpPage(
        t,
        api,
        const PartnerCampaignsPage(gymId: cGym),
        user: cManager,
      );
      expect(_k('pc-dashboard'), findsOneWidget);
      expect(_k('pc-new'), findsNothing);
    });

    apiTest('no campaigns yet: the first-campaign guide', (t, api) async {
      _seedDashboard(api, rows: []);
      await pumpPage(
        t,
        api,
        const PartnerCampaignsPage(gymId: cGym),
        user: cOwner,
      );
      expect(_k('pc-first'), findsOneWidget);
      expect(_k('pc-total-live'), findsNothing);
    });

    apiTest(
      'redeem-only staff opening the address directly: no access, nothing requested',
      (t, api) async {
        await pumpPage(
          t,
          api,
          const PartnerCampaignsPage(gymId: cGym),
          user: cRedeemer,
          keepRequests: true,
        );
        expect(_k('pc-no-access'), findsOneWidget);
        expect(api.requests, isEmpty);
      },
    );

    apiTest('permission removed on the server: no access, no stale controls', (
      t,
      api,
    ) async {
      api.fail('GET $cBase/campaign-settings', 403, {'error': 'acl_forbidden'});
      await pumpPage(
        t,
        api,
        const PartnerCampaignsPage(gymId: cGym),
        user: cManager,
      );
      expect(_k('pc-no-access'), findsOneWidget);
      expect(_k('pc-dashboard'), findsNothing);
    });

    apiTest(
      'switched off on the server, not enabled for the gym, and a failed load with retry',
      (t, api) async {
        api.fail('GET $cBase/campaign-settings', 404, {
          'error': 'feature_disabled',
        });
        await pumpPage(
          t,
          api,
          const PartnerCampaignsPage(gymId: cGym),
          user: cOwner,
        );
        expect(_k('pc-disabled'), findsOneWidget);

        api.heal('GET $cBase/campaign-settings');
        api.on('GET $cBase/campaign-settings', {
          'settings': cSettings(enabled: false),
        });
        await pumpPage(
          t,
          api,
          const PartnerCampaignsPage(key: Key('b'), gymId: cGym),
          user: cOwner,
        );
        expect(_k('pc-not-enabled'), findsOneWidget);

        api.fail('GET $cBase/campaign-settings', 500, {'error': 'internal'});
        await pumpPage(
          t,
          api,
          const PartnerCampaignsPage(key: Key('c'), gymId: cGym),
          user: cOwner,
        );
        expect(_k('pc-load-error'), findsOneWidget);
        api.heal('GET $cBase/campaign-settings');
        _seedDashboard(api);
        await _tap(t, _k('pc-retry'));
        expect(_k('pc-dashboard'), findsOneWidget);
      },
    );

    apiTest('loading state shows while the server is slow', (t, api) async {
      _seedDashboard(api);
      final gate = api.hold('GET $cBase/campaign-settings');
      await pumpPage(
        t,
        api,
        const PartnerCampaignsPage(gymId: cGym),
        user: cOwner,
        settle: false,
      );
      await t.pump();
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      gate.complete();
      await t.pumpAndSettle();
      expect(_k('pc-dashboard'), findsOneWidget);
    });

    for (final width in [320.0, 360.0, 390.0, 430.0, 820.0]) {
      for (final lang in ['en', 'sw']) {
        apiTest('fits $width wide, $lang, text at 200%', (t, api) async {
          _seedDashboard(
            api,
            rows: [
              cRow(attention: ['inventory_critical', 'changes_requested']),
              cRow(
                id: 'lcp_2',
                status: 'paused',
                name:
                    'A much longer campaign name that has to wrap on a small phone',
              ),
            ],
            notices: [cNotice('n1', 'handover_ready', action: true)],
          );
          await pumpPage(
            t,
            api,
            const PartnerCampaignsPage(gymId: cGym),
            user: cOwner,
            lang: lang,
            textScale: 2.0,
            size: Size(width, 740),
          );
          expect(t.takeException(), isNull);
          expect(_k('pc-dashboard'), findsOneWidget);
        });
      }
    }

    apiTest('dark theme renders', (t, api) async {
      _seedDashboard(api);
      t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpPage(
        t,
        api,
        const PartnerCampaignsPage(gymId: cGym),
        user: cOwner,
      );
      expect(t.takeException(), isNull);
    });
  });

  group('M7-5A notices', () {
    apiTest('read is personal; acknowledging is a separate step', (
      t,
      api,
    ) async {
      var items = [
        cNotice('n1', 'handover_ready', action: true, by: 'Asha M.'),
        cNotice('n2', 'inventory_low', ack: true),
        cNotice('n3', 'campaign_terminated', read: true, resolved: true),
      ];
      api.onCall('GET $cBase/campaign-notices', (_) => cNotices(items));
      final h = await pumpPage(
        t,
        api,
        const PartnerCampaignNoticesPage(gymId: cGym),
        user: cOwner,
      );
      expect(find.textContaining('Asha M.'), findsOneWidget);
      expect(find.text(h.tr('pcm.notice.actionRequired')), findsOneWidget);
      expect(find.text(h.tr('pc.notice.done')), findsOneWidget);
      expect(find.textContaining('EAT'), findsWidgets);
      expect(
        _k('pc-notice-ack-n1'),
        findsNothing,
        reason: 'a required action is not waved away',
      );

      items = [
        items[0],
        {...items[1], 'read': true},
        items[2],
      ];
      await _tap(t, _k('pc-notice-read-n2'));
      api.only('POST', '$cBase/campaign-notices/n2/read');
      expect(_k('pc-notice-read-n2'), findsNothing);
      expect(
        _k('pc-notice-ack-n2'),
        findsOneWidget,
        reason: 'reading did not resolve it',
      );

      items = [
        items[0],
        {...items[1], 'resolved': true},
        items[2],
      ];
      await _tap(t, _k('pc-notice-ack-n2'));
      expect(api.only('POST', '$cBase/campaign-notices/n2/resolve').body, {
        'resolution': 'acknowledged',
      });
      expect(_k('pc-notice-ack-n2'), findsNothing);
    });

    apiTest('empty, and a failed load', (t, api) async {
      api.on('GET $cBase/campaign-notices', cNotices([]));
      await pumpPage(
        t,
        api,
        const PartnerCampaignNoticesPage(gymId: cGym),
        user: cOwner,
      );
      expect(_k('pc-notices-empty'), findsOneWidget);
      api.fail('GET $cBase/campaign-notices', 500);
      await pumpPage(
        t,
        api,
        const PartnerCampaignNoticesPage(key: Key('b'), gymId: cGym),
        user: cOwner,
      );
      expect(_k('pc-load-error'), findsOneWidget);
    });
  });

  group('M7-5A detail (read)', () {
    void seed(
      RecordingApi api,
      Map<String, dynamic> campaign, {
      bool owner = true,
    }) {
      api.on('GET $cBase/campaign-settings', {
        'settings': cSettings(owner: owner),
      });
      api.on('GET $cBase/campaigns/lcp_1', {'campaign': campaign});
      // the warning level is the server's (D-R95)
      final inv = (campaign['inventory'] as Map?) ?? const {};
      final used = (inv['total'] ?? 0) == 0
          ? 0
          : (inv['committed'] as int) / (inv['total'] as int);
      api.on(
        'GET $cBase/campaign-overview',
        cOverview([
          cRow(
            warning: used >= 1
                ? 'full'
                : used >= 0.95
                ? 'critical'
                : used >= 0.8
                ? 'low'
                : null,
          ),
        ]),
      );
      api.on('GET $cBase/campaigns/lcp_1/handover', cHandover());
      api.on('GET $cBase/campaigns/lcp_1/history', {
        'history': [
          {
            'at': '2027-01-06T08:00:00.000Z',
            'entityType': 'campaign',
            'from': 'pending_approval',
            'to': 'scheduled',
            'actor': {'kind': 'fitflex_team', 'name': null},
          },
          {
            'at': '2027-01-05T08:00:00.000Z',
            'entityType': 'campaign',
            'from': null,
            'to': null,
            'actor': {'kind': 'gym_user', 'name': 'Demo Owner'},
          },
        ],
      });
    }

    apiTest(
      'running campaign: status in words, approved terms, stock, history',
      (t, api) async {
        seed(api, cCampaign(total: 50, committed: 48));
        final h = await pumpPage(
          t,
          api,
          const PartnerCampaignDetailPage(gymId: cGym, campaignId: 'lcp_1'),
          user: cOwner,
        );
        expect(_k('pc-detail-running'), findsOneWidget);
        expect(_k('pc-l-status-active'), findsOneWidget);
        expect(_k('pc-l-terms'), findsOneWidget);
        expect(find.text('TZS 5,000'), findsOneWidget);
        await _tap(t, _k('pc-view-manage'));
        expect(
          _k('pc-o-warn-critical'),
          findsOneWidget,
          reason: '96% committed',
        );
        expect(t.widget<Text>(_k('pc-o-inv-available')).data, '2');
        await _tap(t, _k('pc-view-history'));
        expect(find.text(h.tr('pc.h.created')), findsOneWidget);
        expect(
          find.textContaining(h.tr('pc.actor.fitflex_team')),
          findsOneWidget,
        );
        expect(find.textContaining('fitflex_team'), findsNothing);
      },
    );

    apiTest(
      'paused by the gym shows its reason; a FitFlex hold shows no internal reason',
      (t, api) async {
        seed(
          api,
          cCampaign(
            status: 'paused',
            extra: {
              'holdBy': 'partner',
              'holdReasonCategory': 'reward_unavailable',
              'holdReason': 'Blender broken',
            },
          ),
        );
        await pumpPage(
          t,
          api,
          const PartnerCampaignDetailPage(gymId: cGym, campaignId: 'lcp_1'),
          user: cOwner,
        );
        expect(_k('pc-l-status-pausedGym'), findsOneWidget);
        expect(find.textContaining('Blender broken'), findsOneWidget);

        seed(
          api,
          cCampaign(
            status: 'paused',
            extra: {
              'holdBy': 'admin',
              'holdReason': 'INTERNAL fraud note',
              'holdReasonCategory': 'x',
            },
          ),
        );
        await pumpPage(
          t,
          api,
          const PartnerCampaignDetailPage(
            key: Key('b'),
            gymId: cGym,
            campaignId: 'lcp_1',
          ),
          user: cOwner,
        );
        expect(_k('pc-l-status-pausedFitflex'), findsOneWidget);
        expect(find.textContaining('INTERNAL'), findsNothing);
      },
    );

    apiTest('stock warnings at 80, 95 and 100 percent', (t, api) async {
      for (final (committed, level) in [
        (40, 'low'),
        (48, 'critical'),
        (50, 'full'),
      ]) {
        seed(api, cCampaign(total: 50, committed: committed));
        await pumpPage(
          t,
          api,
          PartnerCampaignDetailPage(
            key: Key(level),
            gymId: cGym,
            campaignId: 'lcp_1',
          ),
          user: cOwner,
        );
        await _tap(t, _k('pc-view-manage'));
        expect(_k('pc-o-warn-$level'), findsOneWidget, reason: level);
      }
      seed(api, cCampaign(total: 50, committed: 10));
      await pumpPage(
        t,
        api,
        const PartnerCampaignDetailPage(
          key: Key('none'),
          gymId: cGym,
          campaignId: 'lcp_1',
        ),
        user: cOwner,
      );
      await _tap(t, _k('pc-view-manage'));
      expect(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith('pc-o-warn-'),
        ),
        findsNothing,
      );
    });

    apiTest('completed campaign is a read-only record', (t, api) async {
      seed(api, cCampaign(status: 'completed'));
      await pumpPage(
        t,
        api,
        const PartnerCampaignDetailPage(gymId: cGym, campaignId: 'lcp_1'),
        user: cOwner,
      );
      expect(_k('pc-detail-ended'), findsOneWidget);
      await _tap(t, _k('pc-view-manage'));
      expect(_k('pc-o-readonly'), findsOneWidget);
    });

    apiTest(
      'permission revoked while the screen is open: back to no access on resume',
      (t, api) async {
        seed(api, cCampaign(), owner: false);
        await pumpPage(
          t,
          api,
          const PartnerCampaignDetailPage(gymId: cGym, campaignId: 'lcp_1'),
          user: cManager,
        );
        expect(_k('pc-detail-running'), findsOneWidget);
        api.fail('GET $cBase/campaign-settings', 403, {
          'error': 'acl_forbidden',
        });
        api.fail('GET $cBase/campaigns/lcp_1', 403, {'error': 'acl_forbidden'});
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await t.pumpAndSettle();
        expect(_k('pc-no-access'), findsOneWidget);
        expect(_k('pc-detail-running'), findsNothing);
      },
    );

    for (final width in [320.0, 430.0]) {
      apiTest('detail fits $width wide in Swahili at 200%', (t, api) async {
        seed(
          api,
          cCampaign(
            total: 50,
            committed: 50,
            status: 'paused',
            extra: {
              'holdBy': 'partner',
              'holdReasonCategory': 'reward_unavailable',
            },
          ),
        );
        await pumpPage(
          t,
          api,
          const PartnerCampaignDetailPage(gymId: cGym, campaignId: 'lcp_1'),
          user: cOwner,
          lang: 'sw',
          textScale: 2.0,
          size: Size(width, 740),
        );
        expect(t.takeException(), isNull);
        await _tap(t, _k('pc-view-manage'));
        expect(t.takeException(), isNull);
      });
    }
  });
}
