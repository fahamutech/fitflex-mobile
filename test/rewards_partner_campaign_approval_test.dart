// FitFlex Rewards M7-5C — handover, submission, corrections, withdrawal and
// the approved / proposed comparison in the app (synthetic data only).
import 'package:fitflexmobile/screens/owner/campaigns/partner_campaign_detail_page.dart';
import 'package:fitflexmobile/shared/rewards/rewards_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/campaign_fixtures.dart';
import 'support/recording_api.dart';

Finder _k(String key) => find.byKey(Key(key));
const _c = '$cBase/campaigns/lcp_1';

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> _type(WidgetTester t, String key, String text) async {
  final f = find.descendant(of: _k(key), matching: find.byType(EditableText));
  await t.ensureVisible(f);
  await t.enterText(f, text);
  await t.pump();
}

extension on RecordedRequest {
  Map<String, dynamic> get b => (body as Map).cast<String, dynamic>();
}

Map<String, dynamic> _draft({
  int version = 3,
  String display = 'draft',
  List<Map<String, dynamic>>? versions,
}) => cCampaign(
  status: 'draft',
  displayStatus: display,
  version: version,
  noCurrent: true,
  open: cTerms(status: 'draft', version: versions == null ? 1 : 2),
  versions: versions,
);

Map<String, dynamic> _ready({bool changed = false}) => {
  'id': 'lho_1',
  'termsVersion': 1,
  'status': 'ready',
  'note': 'Please check the dates',
  'preparedBy': {'kind': 'gym_user', 'name': 'Asha M.'},
  'preparedAt': '2027-01-04T08:00:00.000Z',
  'changedSince': changed,
};

class _World {
  _World(
    this.api, {
    required bool owner,
    required Map<String, dynamic> campaign,
    Map<String, dynamic>? handover,
  }) {
    this.campaign = campaign;
    this.handover = handover ?? cHandover();
    api.on('GET $cBase/campaign-settings', {
      'settings': cSettings(owner: owner),
    });
    api.onCall('GET $_c', (_) => {'campaign': this.campaign});
    api.onCall('GET $_c/handover', (_) => this.handover);
    api.on('GET $cBase/campaign-overview', cOverview([cRow()]));
  }
  final RecordingApi api;
  late Map<String, dynamic> campaign;
  late Map<String, dynamic> handover;
}

const _page = PartnerCampaignDetailPage(gymId: cGym, campaignId: 'lcp_1');

void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    debugLoyaltyRewardsOverride = true;
    debugLoyaltyPartnerCampaignsOverride = true;
  });
  tearDown(() {
    debugLoyaltyRewardsOverride = null;
    debugLoyaltyPartnerCampaignsOverride = null;
  });

  group('M7-5C manager', () {
    apiTest(
      'sends prepared terms to the owner with a note; cannot submit to FitFlex',
      (t, api) async {
        final w = _World(api, owner: false, campaign: _draft());
        final h = await pumpPage(t, api, _page, user: cManager);
        expect(_k('pc-detail-draft'), findsOneWidget);
        expect(_k('pc-submit'), findsNothing, reason: 'owner only (D-R81)');
        expect(find.text(h.tr('pc.d.ownerOnly')), findsOneWidget);
        await _type(t, 'pc-ho-note', 'Please check the dates');
        api.onCall('POST $_c/handover', (_) {
          w.handover = cHandover(current: _ready());
          return {'handover': _ready()};
        });
        await _tap(t, _k('pc-ho-send'));
        expect(api.only('POST', '$_c/handover').b, {
          'version': 3,
          'note': 'Please check the dates',
        });
        expect(find.text(h.tr('pc.d.handover.sent')), findsOneWidget);
        expect(_k('pc-ho-waiting'), findsOneWidget);
        expect(
          _k('pc-ho-send'),
          findsNothing,
          reason: 'already with the owner',
        );
        expect(_k('pc-detail-with_owner'), findsOneWidget);
      },
    );

    apiTest(
      'sees the owner’s return reason and can send again; an edit since marks the handover stale',
      (t, api) async {
        _World(
          api,
          owner: false,
          campaign: _draft(),
          handover: cHandover(
            history: [
              {
                'id': 'lho_0',
                'status': 'returned',
                'termsVersion': 1,
                'closeReason': 'Reward is too generous',
              },
            ],
          ),
        );
        await pumpPage(t, api, _page, user: cManager);
        expect(find.textContaining('Reward is too generous'), findsOneWidget);
        expect(_k('pc-ho-send'), findsOneWidget);

        _World(
          api,
          owner: false,
          campaign: _draft(),
          handover: cHandover(current: _ready(changed: true)),
        );
        await pumpPage(
          t,
          api,
          const PartnerCampaignDetailPage(
            key: Key('b'),
            gymId: cGym,
            campaignId: 'lcp_1',
          ),
          user: cManager,
        );
        expect(_k('pc-ho-changed'), findsOneWidget);
        expect(_k('pc-ho-send'), findsOneWidget);
      },
    );

    apiTest(
      'a handover the server calls stale is explained in words and the screen refreshes',
      (t, api) async {
        final w = _World(api, owner: false, campaign: _draft());
        final h = await pumpPage(t, api, _page, user: cManager);
        api.fail('POST $_c/handover', 409, {'error': 'version_conflict'});
        w.campaign = _draft(version: 4);
        await _tap(t, _k('pc-ho-send'));
        expect(find.text(h.tr('pc.e.version_conflict')), findsOneWidget);
        api.heal('POST $_c/handover');
        await _tap(t, _k('pc-ho-send'));
        expect(
          api.where('POST', '$_c/handover').last.b['version'],
          4,
          reason: 'the fresh version is used next time',
        );
      },
    );

    apiTest(
      'cannot withdraw a change that is with FitFlex (owner only), and says so',
      (t, api) async {
        _World(
          api,
          owner: false,
          campaign: cCampaign(
            open: cTerms(
              id: 'ltm_2',
              version: 2,
              status: 'pending_approval',
              stamps: 4,
            ),
          ),
        );
        final h = await pumpPage(t, api, _page, user: cManager);
        expect(_k('pc-l-withdraw'), findsNothing);
        expect(find.text(h.tr('pc.l.withdraw.ownerOnly')), findsOneWidget);
      },
    );
  });

  group('M7-5C owner', () {
    apiTest(
      'reviews a manager handover made on another device and returns it with a reason',
      (t, api) async {
        final w = _World(
          api,
          owner: true,
          campaign: _draft(),
          handover: cHandover(current: _ready()),
        );
        final h = await pumpPage(t, api, _page, user: cOwner);
        expect(find.textContaining('Asha M.'), findsOneWidget);
        expect(find.textContaining('Please check the dates'), findsOneWidget);
        expect(
          _k('pc-ho-send'),
          findsNothing,
          reason: 'owners do not hand over to themselves',
        );
        await _type(t, 'pc-return-reason', 'ok');
        expect(api.sent('POST', '$_c/handover/return'), isFalse);
        await _type(t, 'pc-return-reason', 'Reward is too generous');
        api.onCall('POST $_c/handover/return', (_) {
          w.handover = cHandover(
            history: [
              {
                'id': 'lho_1',
                'status': 'returned',
                'termsVersion': 1,
                'closeReason': 'Reward is too generous',
              },
            ],
          );
          return {};
        });
        await _tap(t, _k('pc-return'));
        expect(api.only('POST', '$_c/handover/return').b, {
          'handoverId': 'lho_1',
          'reason': 'Reward is too generous',
        });
        expect(find.text(h.tr('pc.d.return.done')), findsOneWidget);
        expect(_k('pc-return'), findsNothing);
      },
    );

    apiTest(
      'submits to FitFlex after an explicit confirmation, then tracks approval',
      (t, api) async {
        final w = _World(
          api,
          owner: true,
          campaign: _draft(),
          handover: cHandover(current: _ready()),
        );
        final h = await pumpPage(t, api, _page, user: cOwner);
        await _tap(t, _k('pc-submit'));
        expect(
          api.sent('POST', '$_c/submit'),
          isFalse,
          reason: 'one tap never submits',
        );
        api.onCall('POST $_c/submit', (_) {
          w.campaign = cCampaign(
            status: 'pending_approval',
            version: 4,
            noCurrent: true,
            open: cTerms(status: 'pending_approval'),
          );
          return {'campaign': w.campaign};
        });
        await _tap(t, _k('pc-submit-confirm'));
        expect(api.only('POST', '$_c/submit').b, {'version': 3});
        expect(find.text(h.tr('pc.d.submitted')), findsOneWidget);
        expect(_k('pc-detail-with_fitflex'), findsOneWidget);
        expect(_k('pc-pending'), findsOneWidget);
        expect(_k('pc-submit'), findsNothing);
        expect(
          _k('pc-edit'),
          findsNothing,
          reason: 'nothing to edit while FitFlex reviews',
        );
      },
    );

    apiTest(
      'FitFlex asked for changes: the reasons show, the owner corrects and resubmits',
      (t, api) async {
        final seen = <String>[];
        final rejected = cTerms(
          status: 'rejected',
          requiredChanges: [
            {
              'code': 'wording',
              'message': 'Say clearly that the smoothie is small size.',
            },
          ],
        );
        _World(
          api,
          owner: true,
          campaign: _draft(
            display: 'rejected',
            versions: [
              rejected,
              cTerms(status: 'draft', version: 2),
            ],
          ),
        );
        final h = await pumpPage(
          t,
          api,
          _page,
          user: cOwner,
          extraRoutes: [
            GoRoute(
              path: '/owner/rewards/:g/campaigns/c/:id/edit',
              builder: (_, s) {
                seen.add('${s.uri}');
                return const Scaffold(body: Text('EDIT'));
              },
            ),
          ],
        );
        expect(_k('pc-detail-changes_requested'), findsOneWidget);
        expect(_k('pc-changes'), findsOneWidget);
        expect(find.textContaining('small size'), findsOneWidget);
        expect(find.text(h.tr('pc.status.rejected')), findsWidgets);
        expect(_k('pc-submit'), findsOneWidget, reason: 'resubmission');
        await _tap(t, _k('pc-edit'));
        expect(seen.single, '/owner/rewards/gym_a/campaigns/c/lcp_1/edit');
      },
    );

    apiTest(
      'a proposed change: approved beside proposed, changed rows named, members protected, withdrawal',
      (t, api) async {
        final w = _World(
          api,
          owner: true,
          campaign: cCampaign(
            committed: 12,
            open: cTerms(
              id: 'ltm_2',
              version: 2,
              status: 'pending_approval',
              stamps: 4,
              reward: 'Large smoothie',
              proposedEndsAt: '2027-05-09T21:00:00.000Z',
            ),
          ),
        );
        final h = await pumpPage(t, api, _page, user: cOwner);
        expect(_k('pc-l-rev-pending'), findsOneWidget);
        expect(_k('pc-l-row-stamps-changed'), findsOneWidget);
        expect(_k('pc-l-row-reward-changed'), findsOneWidget);
        expect(_k('pc-l-row-end-changed'), findsOneWidget);
        expect(
          _k('pc-l-row-validity'),
          findsOneWidget,
          reason: 'unchanged row is not marked',
        );
        expect(_k('pc-l-row-inventory'), findsOneWidget);
        expect(find.text(h.tr('pc.l.terms.changed')), findsNWidgets(3));
        expect(find.textContaining('12'), findsWidgets);
        expect(find.textContaining(h.tr('pc.l.protect.end')), findsOneWidget);
        expect(_k('pc-l-revise'), findsNothing, reason: 'one change at a time');

        await _tap(t, _k('pc-l-withdraw'));
        expect(api.sent('POST', '$_c/withdraw'), isFalse);
        api.onCall('POST $_c/withdraw', (_) {
          w.campaign = cCampaign(version: 5);
          return {'campaign': w.campaign};
        });
        await _tap(t, _k('pc-l-withdraw-confirm'));
        expect(api.only('POST', '$_c/withdraw').b, {'version': 4});
        expect(find.text(h.tr('pc.l.withdraw.done')), findsOneWidget);
        expect(
          _k('pc-l-revise'),
          findsOneWidget,
          reason: 'a new change may be prepared again',
        );
      },
    );

    apiTest(
      'a rejected change shows what FitFlex asked; the approved terms keep running',
      (t, api) async {
        final rejected = cTerms(
          id: 'ltm_2',
          version: 2,
          status: 'rejected',
          stamps: 3,
          requiredChanges: [
            {
              'code': 'value',
              'message': 'Three visits is too few for this reward.',
            },
          ],
        );
        _World(
          api,
          owner: true,
          campaign: cCampaign(versions: [cTerms(), rejected]),
        );
        await pumpPage(t, api, _page, user: cOwner);
        expect(_k('pc-l-rev-rejected'), findsOneWidget);
        expect(find.textContaining('too few'), findsOneWidget);
        expect(_k('pc-l-status-active'), findsOneWidget);
        expect(_k('pc-l-revise'), findsOneWidget);
      },
    );

    apiTest(
      'enrolment closed: no further changes are offered, with the reason',
      (t, api) async {
        _World(
          api,
          owner: true,
          campaign: cCampaign(
            extra: {
              'enrolmentClosed': true,
              'enrolmentClosedAt': '2027-02-01T09:00:00.000Z',
            },
          ),
        );
        await pumpPage(t, api, _page, user: cOwner);
        expect(_k('pc-l-revise'), findsNothing);
        expect(_k('pc-l-revise-closed'), findsOneWidget);
      },
    );

    apiTest(
      'permission removed mid-action: the refusal is shown in words and no control stays',
      (t, api) async {
        _World(api, owner: true, campaign: _draft());
        await pumpPage(t, api, _page, user: cOwner);
        await _tap(t, _k('pc-submit'));
        api.fail('POST $_c/submit', 403, {'error': 'acl_forbidden'});
        api.fail('GET $cBase/campaign-settings', 403, {
          'error': 'acl_forbidden',
        });
        api.fail('GET $_c', 403, {'error': 'acl_forbidden'});
        await _tap(t, _k('pc-submit-confirm'));
        expect(_k('pc-no-access'), findsOneWidget);
        expect(_k('pc-submit'), findsNothing);
      },
    );
  });

  for (final width in [320.0, 390.0, 820.0]) {
    for (final lang in ['en', 'sw']) {
      apiTest('comparison and approval fit $width wide, $lang, text at 200%', (
        t,
        api,
      ) async {
        _World(
          api,
          owner: true,
          campaign: cCampaign(
            open: cTerms(
              id: 'ltm_2',
              version: 2,
              status: 'pending_approval',
              stamps: 4,
              categories: ['direct', 'platform_pass'],
            ),
          ),
        );
        await pumpPage(
          t,
          api,
          _page,
          user: cOwner,
          lang: lang,
          textScale: 2.0,
          size: Size(width, 740),
        );
        expect(t.takeException(), isNull);
        _World(
          api,
          owner: true,
          campaign: _draft(),
          handover: cHandover(current: _ready()),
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
          lang: lang,
          textScale: 2.0,
          size: Size(width, 740),
        );
        expect(t.takeException(), isNull);
      });
    }
  }
}
