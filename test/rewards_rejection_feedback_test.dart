// D-R129 (M75-D5): structured rejection feedback on the partner screens.
import 'package:fitflexmobile/screens/owner/campaigns/partner_campaign_builder_page.dart';
import 'package:fitflexmobile/screens/owner/campaigns/partner_campaign_detail_page.dart';
import 'package:fitflexmobile/shared/components/components.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/rewards/partner_campaigns.dart';
import 'package:fitflexmobile/shared/rewards/rewards_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/campaign_fixtures.dart';
import 'support/recording_api.dart';

Finder _k(String key) => find.byKey(Key(key));

const _page = PartnerCampaignDetailPage(gymId: cGym, campaignId: 'lcp_1');

Map<String, dynamic> _structured({int version = 1}) => {
  ...cTerms(status: 'rejected', version: version),
  'requiredChanges': [
    {'field': 'terms', 'message': 'Say which reception desk.'},
    {'field': null, 'message': 'Check the whole offer again.'},
    {'field': 'rewardImageUrl', 'message': 'Use a clearer picture.'},
  ],
  'rejection': {
    'category': 'reward_details',
    'explanation': 'The reward is not described clearly enough.',
    'explanationAvailable': true,
    'legacy': false,
    'correctable': true,
    'requiredChanges': [
      {
        'field': 'terms',
        'scope': 'field',
        'message': 'Say which reception desk.',
      },
      {
        'field': null,
        'scope': 'campaign',
        'message': 'Check the whole offer again.',
      },
      {
        'field': 'rewardImageUrl',
        'scope': 'field',
        'message': 'Use a clearer picture.',
      },
    ],
  },
};

Map<String, dynamic> _firstRejected(Map<String, dynamic> rejected) => cCampaign(
  status: 'draft',
  displayStatus: 'rejected',
  version: 3,
  noCurrent: true,
  open: cTerms(status: 'draft', version: 2),
  versions: [
    rejected,
    cTerms(status: 'draft', version: 2),
  ],
);

void _seed(
  RecordingApi api,
  Map<String, dynamic> campaign, {
  bool owner = true,
}) {
  api.on('GET $cBase/campaign-settings', {'settings': cSettings(owner: owner)});
  api.on('GET $cBase/campaigns/lcp_1', {'campaign': campaign});
  api.on('GET $cBase/campaign-overview', cOverview([cRow()]));
  api.on('GET $cBase/campaigns/lcp_1/handover', cHandover());
  api.on('GET $cBase/campaigns/lcp_1/history', {'history': []});
}

Future<PageHost> _detail(
  WidgetTester t,
  RecordingApi api, {
  String lang = 'en',
  List<String>? seen,
  Map<String, dynamic> user = cOwner,
}) => pumpPage(
  t,
  api,
  _page,
  user: user,
  lang: lang,
  size: const Size(400, 3600),
  extraRoutes: [
    GoRoute(
      path: '/owner/rewards/:g/campaigns/c/:id/edit',
      builder: (_, s) {
        seen?.add('${s.uri}');
        return const Scaffold(body: Text('EDIT'));
      },
    ),
  ],
);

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

  group('reading the answer', () {
    test('a structured rejection: category, explanation, changes', () {
      final r = campaignRejectionOf(_structured())!;
      expect(r.category, 'reward_details');
      expect(r.explanation, 'The reward is not described clearly enough.');
      expect(r.legacy, isFalse);
      expect(r.changes.map((c) => c.field), ['terms', null, 'rewardImageUrl']);
    });

    test('an older record: changes only, no explanation, marked legacy', () {
      final r = campaignRejectionOf(
        cTerms(
          status: 'rejected',
          requiredChanges: [
            {'code': 'wording', 'message': 'Shorter name please.'},
          ],
        ),
      )!;
      expect(r.legacy, isTrue);
      expect(r.category, isNull);
      expect(r.explanation, isNull);
      expect(r.changes.single.field, isNull);
    });

    test(
      'an unknown category is not shown; a non-rejected version is null',
      () {
        final t = _structured();
        (t['rejection'] as Map)['category'] = 'internal_fraud_flag';
        expect(campaignRejectionOf(t)!.category, isNull);
        expect(campaignRejectionOf(cTerms()), isNull);
        expect(campaignRejectionOf(null), isNull);
      },
    );

    test('the step a change opens', () {
      expect(campaignStepOfChange('terms'), 'reward');
      expect(campaignStepOfChange('startsAt'), 'dates');
      expect(campaignStepOfChange('welcomeCredits'), 'who');
      expect(campaignStepOfChange(null), 'basics');
      expect(campaignStepOfChange('campaign'), 'basics');
    });
  });

  for (final lang in ['en', 'sw']) {
    apiTest(
      'first submission rejected ($lang): category, explanation, readable fields, way to each field',
      (t, api) async {
        final seen = <String>[];
        _seed(api, _firstRejected(_structured()));
        final h = await _detail(t, api, lang: lang, seen: seen);
        expect(_k('pc-changes'), findsOneWidget);
        expect(
          t.widget<Text>(_k('pc-changes-category')).data,
          contains(h.tr('pc.rj.cat.reward_details')),
        );
        expect(
          t.widget<Text>(_k('pc-changes-explanation')).data,
          'The reward is not described clearly enough.',
        );
        expect(_k('pc-changes-fallback'), findsNothing);
        // readable names, never the raw field
        expect(
          find.descendant(
            of: _k('pc-changes-field-0'),
            matching: find.text(h.tr('pc.f.terms')),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _k('pc-changes-field-1'),
            matching: find.text(h.tr('pc.rj.scope.campaign')),
          ),
          findsOneWidget,
        );
        expect(find.text('terms'), findsNothing);
        expect(find.text('rewardImageUrl'), findsNothing);
        expect(find.textContaining('pc.'), findsNothing);
        // a field the builder cannot open has no action
        expect(_k('pc-changes-goto-0'), findsOneWidget);
        expect(_k('pc-changes-goto-1'), findsOneWidget);
        expect(_k('pc-changes-goto-2'), findsNothing);
        await t.tap(_k('pc-changes-goto-0'));
        await t.pumpAndSettle();
        expect(
          seen.single,
          '/owner/rewards/gym_a/campaigns/c/lcp_1/edit?f=terms',
        );
      },
    );
  }

  apiTest('a change about the whole campaign opens the campaign to edit', (
    t,
    api,
  ) async {
    final seen = <String>[];
    _seed(api, _firstRejected(_structured()));
    await _detail(t, api, seen: seen);
    await t.tap(_k('pc-changes-goto-1'));
    await t.pumpAndSettle();
    expect(seen.single, endsWith('/edit?f=campaign'));
  });

  apiTest(
    'an older rejection: the safe sentence, the changes, no historical reason',
    (t, api) async {
      final old = {
        ...cTerms(
          status: 'rejected',
          requiredChanges: [
            {'code': 'wording', 'message': 'Shorter name please.'},
          ],
        ),
        'decisionReason': 'INTERNAL: suspected copy of competitor promo',
      };
      _seed(api, _firstRejected(old));
      final h = await _detail(t, api);
      expect(
        t.widget<Text>(_k('pc-changes-fallback')).data,
        h.tr('pc.rj.fallback'),
      );
      expect(_k('pc-changes-category'), findsNothing);
      expect(_k('pc-changes-explanation'), findsNothing);
      expect(find.textContaining('Shorter name'), findsOneWidget);
      expect(find.textContaining('INTERNAL'), findsNothing);
      expect(find.textContaining('competitor'), findsNothing);
    },
  );

  apiTest(
    'a rejected revision of a running campaign: same feedback, way to the field',
    (t, api) async {
      final seen = <String>[];
      _seed(api, cCampaign(versions: [cTerms(), _structured(version: 2)]));
      await _detail(t, api, seen: seen);
      expect(_k('pc-l-rev-rejected'), findsOneWidget);
      expect(_k('pc-l-rev-rejected-category'), findsOneWidget);
      expect(_k('pc-l-rev-rejected-explanation'), findsOneWidget);
      await t.tap(_k('pc-l-rev-rejected-goto-0'));
      await t.pumpAndSettle();
      expect(seen.single, endsWith('/edit?f=terms'));
    },
  );

  apiTest(
    'the builder opens on the step of the field and repeats what was asked',
    (t, api) async {
      _seed(api, _firstRejected(_structured()));
      final h = await pumpPage(
        t,
        api,
        PartnerCampaignBuilderPage(
          gymId: cGym,
          campaignId: 'lcp_1',
          focusField: 'terms',
          now: DateTime.utc(2027, 1, 3, 9),
        ),
        user: cOwner,
        size: const Size(400, 3600),
      );
      expect(t.widget<Text>(_k('pc-step-title')).data, h.tr('pc.s.reward'));
      final asked = t.widget<FFAlert>(_k('pc-asked-0'));
      expect(asked.message, contains('Say which reception desk.'));
      expect(asked.message, contains(h.tr('pc.f.terms')));
      expect(asked.message, isNot(contains('{')));
      // the campaign-level change belongs to the first editable step
      expect(_k('pc-asked-1'), findsNothing);
    },
  );

  apiTest('opened for a campaign-level change: first editable step', (
    t,
    api,
  ) async {
    _seed(api, _firstRejected(_structured()));
    final h = await pumpPage(
      t,
      api,
      PartnerCampaignBuilderPage(
        gymId: cGym,
        campaignId: 'lcp_1',
        focusField: 'campaign',
        now: DateTime.utc(2027, 1, 3, 9),
      ),
      user: cOwner,
      size: const Size(400, 3600),
    );
    expect(t.widget<Text>(_k('pc-step-title')).data, h.tr('pc.s.basics'));
    expect(_k('pc-asked-1'), findsOneWidget);
    expect(_k('pc-asked-0'), findsNothing);
  });

  test('every category has English and Swahili wording', () {
    for (final c in kCampaignRejectionCategories) {
      for (final lang in ['en', 'sw']) {
        final words = FFLocale().tIn(lang, 'pc.rj.cat.$c');
        expect(words, isNot('pc.rj.cat.$c'), reason: '$lang $c');
      }
    }
  });
}
