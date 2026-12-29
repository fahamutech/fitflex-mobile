// FitFlex Rewards: the last step of partner onboarding, setting up the first
// reward campaign (synthetic data only).
import 'package:fitflexmobile/screens/owner/campaigns/first_campaign_card.dart';
import 'package:fitflexmobile/screens/owner/campaigns/partner_campaigns_page.dart';
import 'package:fitflexmobile/shared/rewards/rewards_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/campaign_fixtures.dart';
import 'support/recording_api.dart';

Finder _k(String key) => find.byKey(Key(key));

void _seed(
  RecordingApi api, {
  bool owner = true,
  bool enabled = true,
  String? state,
  List<Map<String, dynamic>> rows = const [],
}) {
  final settings = cSettings(owner: owner, enabled: enabled);
  settings['enablement'] = {
    ...settings['enablement'] as Map<String, dynamic>,
    'state': ?state,
  };
  api.on('GET $cBase/campaign-settings', {'settings': settings});
  api.on('GET $cBase/campaign-overview', cOverview(rows));
  api.on('GET /owner/gyms', [
    {'id': cGym, 'name': 'Zanzibar Fitness Centre'},
  ]);
}

Future<void> _pump(
  WidgetTester t,
  RecordingApi api,
  Widget page, {
  Map<String, dynamic> user = cOwner,
  String lang = 'en',
  double textScale = 1,
  List<String>? seen,
}) => pumpPage(
  t,
  api,
  page,
  user: user,
  lang: lang,
  textScale: textScale,
  keepRequests: true,
  extraRoutes: [
    for (final p in ['/new', '/c/:id/edit'])
      GoRoute(
        path: '/owner/rewards/:gym/campaigns$p',
        builder: (_, s) {
          seen?.add('${s.uri}');
          return const Scaffold(body: Text('BUILDER'));
        },
      ),
  ],
);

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

  const home = SingleChildScrollView(child: FirstCampaignCard(gymId: cGym));
  const centre = SingleChildScrollView(
    child: FirstCampaignCard(onboarding: true),
  );

  apiTest('an owner without a campaign is invited to the builder', (
    t,
    api,
  ) async {
    _seed(api);
    final seen = <String>[];
    await _pump(t, api, home, seen: seen);
    expect(_k('pc-setup-start'), findsOneWidget);
    expect(find.textContaining('only after FitFlex approves'), findsOneWidget);
    await t.tap(_k('pc-setup-go'));
    await t.pumpAndSettle();
    expect(seen.single, '/owner/rewards/gym_a/campaigns/new');
    expect(api.requests.where((r) => r.method != 'GET'), isEmpty);
  });

  apiTest('"Not now" is remembered at home, never in the centre', (
    t,
    api,
  ) async {
    _seed(api);
    await _pump(t, api, home);
    await t.tap(_k('pc-setup-not-now'));
    await t.pumpAndSettle();
    expect(_k('pc-setup-start'), findsNothing);
    await t.pumpWidget(const SizedBox());
    await _pump(t, api, home);
    expect(_k('pc-setup-start'), findsNothing);
    await t.pumpWidget(const SizedBox());
    await _pump(t, api, centre);
    expect(_k('pc-setup-start'), findsOneWidget);
    expect(_k('pc-setup-not-now'), findsNothing);
  });

  apiTest('a draft is offered to finish', (t, api) async {
    _seed(api, rows: [cRow(status: 'draft')]);
    final seen = <String>[];
    await _pump(t, api, home, seen: seen);
    await t.tap(_k('pc-setup-go'));
    await t.pumpAndSettle();
    expect(seen.single, '/owner/rewards/gym_a/campaigns/c/lcp_1/edit');
  });

  for (final status in ['pending_approval', 'active', 'completed']) {
    apiTest('a $status campaign ends the step', (t, api) async {
      _seed(
        api,
        rows: [
          cRow(status: 'draft', id: 'b'),
          cRow(status: status),
        ],
      );
      await _pump(t, api, centre);
      expect(_k('pc-setup-go'), findsNothing);
    });
  }

  apiTest('before approval only the centre says what comes next', (
    t,
    api,
  ) async {
    _seed(api, enabled: false, state: 'opens_on_approval');
    await _pump(t, api, centre);
    expect(_k('pc-setup-later'), findsOneWidget);
    expect(_k('pc-setup-go'), findsNothing);
    await t.pumpWidget(const SizedBox());
    await _pump(t, api, home);
    expect(_k('pc-setup-later'), findsNothing);
  });

  apiTest('switched off, or no answer: nothing is shown', (t, api) async {
    _seed(api, enabled: false, state: 'turned_off');
    await _pump(t, api, centre);
    expect(find.byIcon(Icons.redeem_outlined), findsNothing);
    api.on('GET $cBase/campaign-settings', const RawResponse(500, 'x'));
    await t.pumpWidget(const SizedBox());
    await _pump(t, api, centre);
    expect(find.byIcon(Icons.redeem_outlined), findsNothing);
  });

  apiTest('staff: a manager sees it; others ask the server nothing', (
    t,
    api,
  ) async {
    _seed(api, owner: false);
    for (final u in [cRedeemer, cPlainStaff]) {
      await _pump(t, api, home, user: u);
      expect(_k('pc-setup-start'), findsNothing);
      expect(api.requests.where((r) => r.path.contains('loyalty')), isEmpty);
      await t.pumpWidget(const SizedBox());
    }
    await _pump(t, api, home, user: cManager);
    expect(_k('pc-setup-start'), findsOneWidget);
  });

  apiTest('a build without partner campaigns shows and asks nothing', (
    t,
    api,
  ) async {
    debugLoyaltyPartnerCampaignsOverride = false;
    _seed(api);
    await _pump(t, api, home);
    expect(_k('pc-setup-start'), findsNothing);
    expect(api.requests.where((r) => r.path.contains('loyalty')), isEmpty);
  });

  apiTest('Swahili at 200% text fits a small phone', (t, api) async {
    _seed(api);
    await _pump(t, api, home, lang: 'sw', textScale: 2);
    expect(find.textContaining('Hatua inayofuata'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  for (final (state, words) in const [
    ('opens_on_approval', 'Rewards opens when your gym is approved'),
    ('turned_off', 'Reward campaigns are switched off for this gym'),
    (null, 'Reward campaigns are not switched on for this gym yet'),
  ]) {
    apiTest('the campaigns page explains a gym that is $state', (t, api) async {
      _seed(api, enabled: false, state: state);
      await _pump(t, api, const PartnerCampaignsPage(gymId: cGym));
      expect(find.text(words), findsOneWidget);
    });
  }
}
