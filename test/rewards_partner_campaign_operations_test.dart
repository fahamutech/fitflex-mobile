// FitFlex Rewards M7-5D — running a campaign from the app: stock, pause and
// resume, closing enrolment, cancelling (synthetic data only).
import 'package:fitflexmobile/screens/owner/campaigns/partner_campaign_detail_page.dart';
import 'package:fitflexmobile/shared/components/components.dart';
import 'package:fitflexmobile/shared/rewards/rewards_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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

Future<void> _pick(WidgetTester t, String key, String label) async {
  await _tap(t, _k(key));
  await t.tap(find.text(label).last);
  await t.pumpAndSettle();
}

bool _enabled(WidgetTester t, String key) =>
    t.widget<FFButton>(_k(key)).onPressed != null;

extension on RecordedRequest {
  Map<String, dynamic> get b => (body as Map).cast<String, dynamic>();
}

Map<String, dynamic> _closure({
  int committed = 10,
  bool canClose = true,
  String? refusal,
}) => {
  'preview': {
    'campaignId': 'lcp_1',
    'version': 4,
    'committed': committed,
    'asOf': '2027-02-01T09:00:00.000Z',
    'freshUntil': '2027-02-01T09:05:00.000Z',
    'canClose': canClose,
    'outcome': canClose ? 'closing' : 'not_allowed',
    'refusal': refusal,
    'effects': ['no_new_members', 'existing_continue', 'rewards_honoured'],
    'earningEndsAt': '2027-03-03T21:00:00.000Z',
    'cards': {
      'activeEnrolments': committed,
      'zeroProgress': 1,
      'welcomeCreditOnly': 0,
      'partialProgress': 6,
      'nearTarget': 2,
      'completedAwaitingIssue': 0,
      'issuedOutstanding': 1,
      'underReview': 0,
      'redeemed': 2,
      'openCases': 0,
      'openCorrections': 0,
    },
    'reasonCategories': ['reward_unavailable', 'business_change', 'other'],
    'pauseRecommendedFor': ['reward_unavailable'],
    'otherExplanationMin': 20,
    'pauseAvailable': true,
    'estimatedOutstandingCostTzs': 40000,
  },
};

class _World {
  _World(
    this.api, {
    bool owner = true,
    required this.campaign,
    String? warning,
  }) {
    api.on('GET $cBase/campaign-settings', {
      'settings': cSettings(owner: owner),
    });
    api.onCall('GET $_c', (_) => {'campaign': campaign});
    api.on('GET $_c/handover', cHandover());
    api.on('GET $cBase/campaign-overview', cOverview([cRow(warning: warning)]));
  }
  final RecordingApi api;
  Map<String, dynamic> campaign;
}

Future<PageHost> _open(
  WidgetTester t,
  RecordingApi api, {
  Map<String, dynamic>? user,
  String lang = 'en',
  double scale = 1,
  Size size = const Size(390, 844),
  Key? key,
}) async {
  final h = await pumpPage(
    t,
    api,
    PartnerCampaignDetailPage(key: key, gymId: cGym, campaignId: 'lcp_1'),
    user: user ?? cOwner,
    lang: lang,
    textScale: scale,
    size: size,
  );
  await _tap(t, _k('pc-view-manage'));
  return h;
}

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

  group('M7-5D pause and resume', () {
    apiTest(
      'manager pauses in an emergency with a structured reason, then resumes',
      (t, api) async {
        final w = _World(api, owner: false, campaign: cCampaign());
        final h = await _open(t, api, user: cManager);
        expect(
          _enabled(t, 'pc-o-pause-go'),
          isFalse,
          reason: 'a reason is required',
        );
        expect(find.text(h.tr('pc.o.pause.manager')), findsOneWidget);
        await _pick(t, 'pc-o-pause-cat', h.tr('pc.l.pc.equipment_failure'));
        await _type(t, 'pc-o-pause-reason', 'ab');
        expect(_enabled(t, 'pc-o-pause-go'), isFalse);
        await _type(t, 'pc-o-pause-reason', 'Blender is broken');
        api.onCall('POST $_c/pause', (_) {
          w.campaign = cCampaign(
            status: 'paused',
            version: 5,
            extra: {'holdBy': 'owner'},
          );
          return {'campaign': w.campaign};
        });
        await _tap(t, _k('pc-o-pause-go'));
        expect(api.only('POST', '$_c/pause').b, {
          'version': 4,
          'reasonCategory': 'equipment_failure',
          'reason': 'Blender is broken',
        });
        expect(find.text(h.tr('pc.o.pause.done')), findsOneWidget);

        await _tap(t, _k('pc-view-manage'));
        api.onCall('POST $_c/resume', (_) {
          w.campaign = cCampaign(version: 6);
          return {'campaign': w.campaign};
        });
        await _tap(t, _k('pc-o-resume'));
        expect(api.only('POST', '$_c/resume').b, {'version': 5});
        expect(find.text(h.tr('pc.o.resume.done')), findsOneWidget);
      },
    );

    apiTest('a FitFlex hold is explained and never offers resume', (
      t,
      api,
    ) async {
      for (final by in ['admin', 'system']) {
        _World(
          api,
          campaign: cCampaign(status: 'paused', extra: {'holdBy': by}),
        );
        await _open(t, api, key: Key(by));
        expect(_k('pc-o-resume-fitflex'), findsOneWidget, reason: by);
        expect(_k('pc-o-resume'), findsNothing, reason: by);
      }
    });

    apiTest(
      'a pause the server refuses is said in words and nothing stays stale',
      (t, api) async {
        final w = _World(api, owner: false, campaign: cCampaign());
        final h = await _open(t, api, user: cManager);
        await _pick(t, 'pc-o-pause-cat', h.tr('pc.l.pc.other'));
        await _type(t, 'pc-o-pause-reason', 'Something else');
        api.fail('POST $_c/pause', 409, {'error': 'version_conflict'});
        w.campaign = cCampaign(
          status: 'paused',
          version: 5,
          extra: {'holdBy': 'owner'},
        );
        await _tap(t, _k('pc-o-pause-go'));
        expect(find.text(h.tr('pc.e.version_conflict')), findsOneWidget);
        await _tap(t, _k('pc-view-manage'));
        expect(
          _k('pc-o-pause-go'),
          findsNothing,
          reason: 'the owner paused it on another device',
        );
        expect(_k('pc-o-resume'), findsOneWidget);
      },
    );
  });

  group('M7-5D stock', () {
    apiTest(
      'the breakdown, the server’s warning level and what is still owed',
      (t, api) async {
        for (final (level, tone) in [
          ('low', FFAlertTone.info),
          ('critical', FFAlertTone.warning),
          ('full', FFAlertTone.warning),
        ]) {
          _World(api, campaign: cCampaign(), warning: level);
          await _open(t, api, key: Key(level));
          expect(
            t.widget<FFAlert>(_k('pc-o-warn-$level')).tone,
            tone,
            reason: level,
          );
        }
        _World(api, campaign: cCampaign(total: 50, committed: 49));
        await _open(t, api, key: const Key('none'));
        expect(
          find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key as ValueKey<String>).value.startsWith('pc-o-warn-'),
          ),
          findsNothing,
          reason: 'never worked out on the phone',
        );
        expect(t.widget<Text>(_k('pc-o-inv-available')).data, '1');
        expect(_k('pc-o-outstanding'), findsOneWidget);
      },
    );

    apiTest('owner adds stock: the extra cost is shown first, then confirmed', (
      t,
      api,
    ) async {
      final w = _World(api, campaign: cCampaign());
      final h = await _open(t, api);
      expect(_enabled(t, 'pc-o-add-check'), isFalse);
      await _type(t, 'pc-o-add-input', '80');
      expect(api.sent('POST', '$_c/inventory'), isFalse);
      api.on('GET $_c/inventory-preview', {
        'preview': {
          'existingInventory': 50,
          'additional': 30,
          'revisedInventory': 80,
          'estimatedCostPerRewardTzs': 5000,
          'existingMaxCostTzs': 250000,
          'incrementalMaxCostTzs': 150000,
          'revisedMaxCostTzs': 400000,
          'allowed': true,
          'refusal': null,
        },
      });
      await _tap(t, _k('pc-o-add-check'));
      expect(
        api.where('GET', '$_c/inventory-preview').single.query,
        contains('inventoryTotal=80'),
      );
      expect(t.widget<Text>(_k('pc-o-add-cost')).data, 'TSh 150,000');
      expect(
        find.text(h.tr('pc.l.costNote')),
        findsOneWidget,
        reason: 'never a FitFlex charge',
      );
      api.onCall('POST $_c/inventory', (_) {
        w.campaign = cCampaign(total: 80, version: 5);
        return {'campaign': w.campaign};
      });
      await _tap(t, _k('pc-o-add-go'));
      expect(api.only('POST', '$_c/inventory').b, {
        'version': 4,
        'inventoryTotal': 80,
      });
      expect(find.textContaining('80'), findsWidgets);
      expect(_k('pc-d-msg'), findsOneWidget);
    });

    apiTest(
      'an increase that needs FitFlex review is refused with the reason; editing clears the old figures',
      (t, api) async {
        _World(api, campaign: cCampaign());
        final h = await _open(t, api);
        await _type(t, 'pc-o-add-input', '5000');
        api.on('GET $_c/inventory-preview', {
          'preview': {
            'existingInventory': 50,
            'additional': 4950,
            'revisedInventory': 5000,
            'incrementalMaxCostTzs': 24750000,
            'revisedMaxCostTzs': 25000000,
            'allowed': false,
            'refusal': 'commercial_review_required',
          },
        });
        await _tap(t, _k('pc-o-add-check'));
        expect(_k('pc-o-add-go'), findsNothing);
        expect(
          // D-R134: a refusal this build has no words for is shown in plain
          // general words, never as its code.
          find.text(h.tr('pc.e.generic')),
          findsOneWidget,
        );
        await _type(t, 'pc-o-add-input', '60');
        expect(_k('pc-o-add-refusal'), findsNothing);
        expect(_k('pc-o-add-cost'), findsNothing);
      },
    );

    apiTest(
      'a manager sees the stock but not the control; closed enrolment says why',
      (t, api) async {
        _World(api, owner: false, campaign: cCampaign());
        await _open(t, api, user: cManager);
        expect(_k('pc-o-add-owner'), findsOneWidget);
        expect(_k('pc-o-add-input'), findsNothing);
        _World(api, campaign: cCampaign(extra: {'enrolmentClosed': true}));
        await _open(t, api, key: const Key('closed'));
        expect(_k('pc-o-add-closed'), findsOneWidget);
        expect(_k('pc-o-add-input'), findsNothing);
        expect(_k('pc-o-close-open'), findsNothing, reason: 'already closed');
      },
    );
  });

  group('M7-5D closing enrolment', () {
    apiTest(
      'owner sees the impact, must give a reason and tick the irreversible confirmation',
      (t, api) async {
        final w = _World(api, campaign: cCampaign());
        final h = await _open(t, api);
        api.on('GET $_c/closure-preview', _closure());
        await _tap(t, _k('pc-o-close-open'));
        expect(_k('pc-o-close-preview-yes'), findsOneWidget);
        expect(t.widget<Text>(_k('pc-o-card-activeEnrolments')).data, '10');
        expect(t.widget<Text>(_k('pc-o-card-nearTarget')).data, '2');
        expect(
          _k('pc-o-card-openCases'),
          findsNothing,
          reason: 'zero rows that are not always shown are left out',
        );
        expect(
          find.textContaining('3 Mar 2027'),
          findsOneWidget,
          reason: 'last earning day, EAT',
        );
        expect(_k('pc-o-close-vs'), findsOneWidget);
        expect(_enabled(t, 'pc-o-close-go'), isFalse);

        await _pick(t, 'pc-o-close-cat', h.tr('pc.o.cc.reward_unavailable'));
        expect(
          _k('pc-o-close-pausefirst'),
          findsOneWidget,
          reason: 'pausing is suggested first',
        );
        await _type(t, 'pc-o-close-reason', 'Supplier has stopped');
        expect(_enabled(t, 'pc-o-close-go'), isFalse, reason: 'not ticked');
        await _tap(t, _k('pc-o-close-sure'));
        expect(_enabled(t, 'pc-o-close-go'), isTrue);

        api.onCall('POST $_c/close-enrolment', (_) {
          w.campaign = cCampaign(
            version: 5,
            extra: {
              'enrolmentClosed': true,
              'enrolmentClosedAt': '2027-02-01T09:01:00.000Z',
            },
          );
          return {'campaign': w.campaign};
        });
        await _tap(t, _k('pc-o-close-go'));
        expect(api.only('POST', '$_c/close-enrolment').b, {
          'version': 4,
          'previewCommitted': 10,
          'confirm': true,
          'reasonCategory': 'reward_unavailable',
          'reason': 'Supplier has stopped',
          'pauseConsidered': true,
        });
        expect(
          find.textContaining('3 Mar 2027'),
          findsWidgets,
          reason: 'the confirmation stays, with the last day',
        );
        expect(_k('pc-d-msg'), findsOneWidget);
      },
    );

    apiTest('“other” needs a fuller explanation', (t, api) async {
      _World(api, campaign: cCampaign());
      final h = await _open(t, api);
      api.on('GET $_c/closure-preview', _closure());
      await _tap(t, _k('pc-o-close-open'));
      await _pick(t, 'pc-o-close-cat', h.tr('pc.o.cc.other'));
      await _type(t, 'pc-o-close-reason', 'Too short');
      await _tap(t, _k('pc-o-close-sure'));
      expect(_enabled(t, 'pc-o-close-go'), isFalse);
      await _type(
        t,
        'pc-o-close-reason',
        'We are refitting the whole juice bar',
      );
      expect(_enabled(t, 'pc-o-close-go'), isTrue);
    });

    apiTest('figures changed while deciding: never closed on a stale picture', (
      t,
      api,
    ) async {
      _World(api, campaign: cCampaign());
      final h = await _open(t, api);
      api.on('GET $_c/closure-preview', _closure());
      await _tap(t, _k('pc-o-close-open'));
      await _pick(t, 'pc-o-close-cat', h.tr('pc.o.cc.business_change'));
      await _type(t, 'pc-o-close-reason', 'Changing the offer');
      await _tap(t, _k('pc-o-close-sure'));
      api.fail('POST $_c/close-enrolment', 409, {'error': 'preview_stale'});
      api.on('GET $_c/closure-preview', _closure(committed: 12));
      await _tap(t, _k('pc-o-close-go'));
      expect(find.text(h.tr('pc.o.close.stale')), findsOneWidget);
      expect(
        t.widget<Text>(_k('pc-o-card-activeEnrolments')).data,
        '12',
        reason: 'fresh figures',
      );
      expect(
        t.widget<CheckboxListTile>(_k('pc-o-close-sure')).value,
        isFalse,
        reason: 'confirmation asked again',
      );
      expect(_enabled(t, 'pc-o-close-go'), isFalse);
    });

    apiTest('a manager can read the impact but only the owner can close', (
      t,
      api,
    ) async {
      _World(api, owner: false, campaign: cCampaign());
      await _open(t, api, user: cManager);
      api.on('GET $_c/closure-preview', _closure());
      await _tap(t, _k('pc-o-close-open'));
      expect(_k('pc-o-close-owner'), findsOneWidget);
      expect(_k('pc-o-close-go'), findsNothing);
      expect(
        _k('pc-o-cancel'),
        findsNothing,
        reason: 'cancelling is owner only',
      );
    });

    apiTest('the server’s refusal to close is shown with no way round it', (
      t,
      api,
    ) async {
      _World(api, campaign: cCampaign());
      final h = await _open(t, api);
      api.on(
        'GET $_c/closure-preview',
        _closure(canClose: false, refusal: 'terminated'),
      );
      await _tap(t, _k('pc-o-close-open'));
      expect(_k('pc-o-close-preview-no'), findsOneWidget);
      // D-R134: no words for this code → plain general words, not the code.
      expect(find.text(h.tr('pc.e.generic')), findsOneWidget);
      expect(find.textContaining('pc.o.close.refusal'), findsNothing);
      expect(find.textContaining('terminated'), findsNothing);
      expect(_k('pc-o-close-go'), findsNothing);
    });
  });

  group('M7-5D cancelling', () {
    Map<String, dynamic> cancelPreview(
      String outcome, {
      bool can = false,
      int committed = 0,
    }) => {
      'preview': {
        'committed': committed,
        'canCancel': can,
        'outcome': outcome,
        'effects': can
            ? ['no_new_members']
            : ['existing_continue', 'rewards_honoured'],
        'alternative': outcome == 'use_close_enrolment'
            ? 'close_enrolment'
            : null,
        'outstandingRewards': 0,
        'estimatedOutstandingCostTzs': null,
      },
    };

    apiTest(
      'with members committed there is no cancel: the app leads to closing enrolment',
      (t, api) async {
        _World(api, campaign: cCampaign());
        await _open(t, api);
        api.on(
          'GET $_c/cancel-preview',
          cancelPreview('use_close_enrolment', committed: 10),
        );
        api.on('GET $_c/closure-preview', _closure());
        await _tap(t, _k('pc-o-cancel-open'));
        expect(_k('pc-o-cancel-preview-use_close_enrolment'), findsOneWidget);
        expect(
          _k('pc-o-cancel-go'),
          findsNothing,
          reason: 'no unrestricted cancellation',
        );
        await _tap(t, _k('pc-o-cancel-useclose'));
        expect(_k('pc-o-close-preview-yes'), findsOneWidget);
        expect(api.sent('POST', '$_c/cancel'), isFalse);
      },
    );

    apiTest(
      'nobody committed: cancel with a reason and a confirmation; then read-only',
      (t, api) async {
        final w = _World(
          api,
          campaign: cCampaign(status: 'scheduled', committed: 0),
        );
        final h = await _open(t, api);
        api.on(
          'GET $_c/cancel-preview',
          cancelPreview('cancelled_now', can: true),
        );
        await _tap(t, _k('pc-o-cancel-open'));
        expect(_enabled(t, 'pc-o-cancel-go'), isFalse);
        await _type(t, 'pc-o-cancel-reason', 'Opened by mistake');
        await _tap(t, _k('pc-o-cancel-sure'));
        api.onCall('POST $_c/cancel', (_) {
          w.campaign = cCampaign(status: 'cancelled', version: 5, committed: 0);
          return {'campaign': w.campaign};
        });
        await _tap(t, _k('pc-o-cancel-go'));
        expect(api.only('POST', '$_c/cancel').b, {
          'version': 4,
          'reason': 'Opened by mistake',
          'previewCommitted': 0,
        });
        expect(find.text(h.tr('pc.o.cancel.done')), findsOneWidget);
        await _tap(t, _k('pc-view-manage'));
        expect(_k('pc-o-readonly'), findsOneWidget);
        for (final gone in [
          'pc-o-pause',
          'pc-o-close-open',
          'pc-o-cancel',
          'pc-o-add-input',
        ]) {
          expect(_k(gone), findsNothing, reason: gone);
        }
      },
    );

    apiTest(
      'completed and terminated campaigns are read-only with their stock',
      (t, api) async {
        for (final c in [
          cCampaign(status: 'completed'),
          cCampaign(extra: {'terminated': true}),
        ]) {
          _World(api, campaign: c);
          await _open(t, api, key: Key('${c['status']}-${c['terminated']}'));
          expect(_k('pc-o-readonly'), findsOneWidget);
          expect(_k('pc-o-stock'), findsOneWidget);
          expect(_k('pc-o-pause'), findsNothing);
          expect(_k('pc-o-cancel'), findsNothing);
        }
      },
    );

    apiTest(
      'permission removed while confirming: refused in words, controls gone',
      (t, api) async {
        _World(api, campaign: cCampaign(status: 'scheduled', committed: 0));
        await _open(t, api);
        api.on(
          'GET $_c/cancel-preview',
          cancelPreview('cancelled_now', can: true),
        );
        await _tap(t, _k('pc-o-cancel-open'));
        await _type(t, 'pc-o-cancel-reason', 'Opened by mistake');
        await _tap(t, _k('pc-o-cancel-sure'));
        for (final k in [
          'POST $_c/cancel',
          'GET $cBase/campaign-settings',
          'GET $_c',
        ]) {
          api.fail(k, 403, {'error': 'acl_forbidden'});
        }
        await _tap(t, _k('pc-o-cancel-go'));
        expect(_k('pc-no-access'), findsOneWidget);
        expect(_k('pc-o-cancel-go'), findsNothing);
      },
    );
  });

  for (final width in [320.0, 360.0, 390.0, 430.0, 820.0]) {
    for (final lang in ['en', 'sw']) {
      apiTest('operations fit $width wide, $lang, text at 200%', (
        t,
        api,
      ) async {
        _World(
          api,
          campaign: cCampaign(total: 50, committed: 48),
          warning: 'critical',
        );
        api.on('GET $_c/closure-preview', _closure());
        api.on('GET $_c/cancel-preview', {
          'preview': {
            'committed': 48,
            'canCancel': false,
            'outcome': 'use_close_enrolment',
            'effects': ['existing_continue'],
            'alternative': 'close_enrolment',
          },
        });
        api.on('GET $_c/inventory-preview', {
          'preview': {
            'existingInventory': 50,
            'additional': 30,
            'revisedInventory': 80,
            'incrementalMaxCostTzs': 150000,
            'revisedMaxCostTzs': 400000,
            'allowed': true,
          },
        });
        await _open(t, api, lang: lang, scale: 2.0, size: Size(width, 740));
        expect(t.takeException(), isNull);
        await _type(t, 'pc-o-add-input', '80');
        await _tap(t, _k('pc-o-add-check'));
        expect(t.takeException(), isNull, reason: 'stock');
        await _tap(t, _k('pc-o-close-open'));
        expect(t.takeException(), isNull, reason: 'closure');
        await _tap(t, _k('pc-o-cancel-open'));
        expect(t.takeException(), isNull, reason: 'cancel');
      });
    }
  }
}
