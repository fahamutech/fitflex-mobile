// FitFlex Rewards M7-5B — the campaign wizard in the app (synthetic data only).
import 'dart:convert';

import 'package:fitflexmobile/screens/owner/campaigns/partner_campaign_builder_page.dart';
import 'package:fitflexmobile/shared/rewards/partner_campaigns.dart';
import 'package:fitflexmobile/shared/rewards/rewards_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/campaign_fixtures.dart';
import 'support/recording_api.dart';

Finder _k(String key) => find.byKey(Key(key));
final _now = DateTime.utc(2027, 1, 3, 9);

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
  await t.pump(const Duration(milliseconds: 450));
}

Future<void> _next(WidgetTester t) => _tap(t, _k('pc-next'));

extension on RecordedRequest {
  Map<String, dynamic> get b => (body as Map).cast<String, dynamic>();
}

Map<String, dynamic> _draft({
  int version = 1,
  String name = 'Five visits, one smoothie',
}) => cCampaign(
  status: 'draft',
  version: version,
  noCurrent: true,
  open: {
    ...cTerms(status: 'draft'),
    'name': cBi(name, 'Ziara tano, smoothie moja'),
  },
);

Map<String, dynamic> _preview({bool pass = false}) => {
  'preview': {
    'member': {
      'name': cBi('Five visits, one smoothie', 'Ziara tano, smoothie moja'),
      'description': cBi('Come in and collect stamps', 'Njoo ukusanye mihuri'),
      'rewardName': cBi('Free smoothie', 'Smoothie ya bure'),
      'rewardDescription': cBi(
        'One smoothie at the bar',
        'Smoothie moja kwenye baa',
      ),
      'terms': cBi(
        'One reward per member.',
        'Zawadi moja kwa kila mwanachama.',
      ),
      'stampsRequired': 5,
      'rewardValidityDays': 30,
      'eligibleCategories': ['direct', if (pass) 'platform_pass'],
      'passVisitsRequired': 2,
      'passWindowDays': 30,
      'welcomeCredits': 1,
    },
    'routes': {'direct': true, 'pass': pass},
    'rules': [],
    'scenarios': [
      {
        'id': 'E3_direct_member',
        'reason': 'eligible',
        'eligible': true,
        'route': 'direct',
        'welcomeCreditsUpTo': 1,
      },
      {
        'id': 'E2_pass_ended_visits_in_window',
        'reason': pass ? 'eligible' : 'category_excluded',
        'eligible': pass,
        'route': pass ? 'platform_pass' : null,
        'welcomeCreditsUpTo': 0,
      },
      {
        'id': 'E5_old_visits_only',
        'reason': 'visits_required',
        'eligible': false,
        'route': null,
        'welcomeCreditsUpTo': 0,
      },
    ],
  },
};

List<RouteBase> _routes(List<String> seen) => [
  for (final p in ['/owner/rewards/:g/campaigns/c/:id', '/back'])
    GoRoute(
      path: p,
      builder: (_, s) {
        seen.add('${s.uri}');
        return Scaffold(body: Text('ROUTE ${s.uri}'));
      },
    ),
];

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

  group('form rules', () {
    test(
      'blank form: defaults inside the limits, starts in a week (EAT days)',
      () {
        final f = CampaignForm.blank(cSettings(), today: _now);
        expect(f.text('startsAt'), '2027-01-10');
        expect(f.text('endsAt'), '2027-04-09');
        expect(f.text('passVisitsRequired'), '2');
        expect(f.categories, ['direct']);
      },
    );

    test(
      'eligibility and welcome credits stay separate; Pass fields only for Pass audiences',
      () {
        final f = CampaignForm.blank(cSettings(), today: _now)
          ..set('welcomeCredits', '2');
        var b = f.body(cSettings(), isNew: true);
        expect(b['eligibleCategories'], ['direct']);
        expect(b['welcomeCredits'], 2);
        expect(b.containsKey('passVisitsRequired'), isFalse);
        f.set('audience', 'both');
        b = f.body(cSettings(), isNew: true);
        expect(b['eligibleCategories'], ['direct', 'platform_pass']);
        expect(b['passVisitsRequired'], 2);
        expect(b['passWindowDays'], 30);
        expect(
          b['welcomeCredits'],
          2,
          reason: 'changing who may join does not touch welcome stamps',
        );
        // a gym without the welcome feature never sends the field
        expect(
          f
              .body(cSettings(welcome: false), isNew: true)
              .containsKey('welcomeCredits'),
          isFalse,
        );
        // a revision cannot move the start day or the stock
        final r = f.body(cSettings(), isNew: false);
        expect(r.containsKey('startsAt'), isFalse);
        expect(r.containsKey('inventoryTotal'), isFalse);
        expect(r['endsAt'], '2027-04-09');
      },
    );

    test('a half-typed number is sent as typed, never silently coerced', () {
      final f = CampaignForm.blank(cSettings(), today: _now)
        ..set('stampsRequired', '1x');
      expect(f.body(cSettings(), isNew: true)['stampsRequired'], '1x');
    });

    test(
      'D-R85 cost plan: adjustable share, nearest 100 TZS, never a charge',
      () {
        final f = CampaignForm.blank(cSettings(), today: _now)
          ..set('estimatedCostTzs', '3333')
          ..set('inventoryTotal', '50');
        expect(f.costPlan(100)!.max, 166650);
        expect(f.costPlan(50)!.expected, 83300);
        expect(f.costPlan(25)!.expected, 41700);
        f.set('estimatedCostTzs', '');
        expect(f.costPlan(50), isNull);
      },
    );

    test(
      'templates pre-fill only; an audience the gym may not use falls back to direct',
      () {
        final f = CampaignForm.blank(cSettings(), today: _now)
          ..applyTemplate('discover_classes', cSettings());
        expect(f.text('audience'), 'both');
        expect(f.text('stampsRequired'), '6');
        expect(
          f.text('endsAt'),
          '2027-03-10',
          reason: '60 days from the start day',
        );
        final g = CampaignForm.blank(
          cSettings(),
          today: _now,
        )..applyTemplate('discover_classes', cSettings(categories: ['direct']));
        expect(g.text('audience'), 'direct');
      },
    );

    test(
      'a form read back from approved terms keeps Pass eligibility and the last day',
      () {
        final c = cCampaign(
          current: cTerms(categories: ['direct', 'platform_pass']),
        );
        final f = CampaignForm.from(c, (c['currentTerms'] as Map).cast());
        expect(f.text('audience'), 'both');
        expect(f.text('startsAt'), '2027-01-10');
        expect(f.text('endsAt'), '2027-04-09');
        expect(CampaignForm.decode(f.encode()).same(f), isTrue);
      },
    );
  });

  group('M7-5B wizard', () {
    void seed(
      RecordingApi api, {
      bool owner = true,
      List<String> categories = const ['direct', 'platform_pass'],
    }) {
      api.on('GET $cBase/campaign-settings', {
        'settings': cSettings(owner: owner, categories: categories),
      });
      api.on('POST $cBase/campaigns', {'campaign': _draft()});
      api.on('PUT $cBase/campaigns/lcp_1/draft', {
        'campaign': _draft(version: 2),
      });
      api.on('GET $cBase/campaigns/lcp_1', {'campaign': _draft()});
      api.on('POST $cBase/campaigns/lcp_1/member-preview', _preview());
      api.on('POST $cBase/campaigns/lcp_1/validate', {
        'valid': true,
        'fields': [],
      });
    }

    apiTest(
      'manager creates a campaign step by step and reaches the member preview',
      (t, api) async {
        final seen = <String>[];
        seed(api, owner: false);
        final h = await pumpPage(
          t,
          api,
          PartnerCampaignBuilderPage(gymId: cGym, now: _now),
          user: cManager,
          extraRoutes: _routes(seen),
        );
        expect(find.textContaining('Step 1 of 6'), findsOneWidget);
        await _tap(t, _k('pc-tpl-welcome_back'));
        await _next(t);
        await _type(t, 'pc-name-en', 'Five visits, one smoothie');
        await _type(t, 'pc-name-sw', 'Ziara tano, smoothie moja');
        await _type(t, 'pc-desc-en', 'Come in and collect stamps');
        await _type(t, 'pc-desc-sw', 'Njoo ukusanye mihuri');
        await _next(t);
        await _tap(t, _k('pc-aud-both'));
        expect(find.textContaining('2'), findsWidgets);
        await _next(t);
        await _type(t, 'pc-reward-en', 'Free smoothie');
        await _type(t, 'pc-reward-sw', 'Smoothie ya bure');
        await _next(t);
        await _type(t, 'pc-cost', '5000');
        expect(t.widget<Text>(_k('pc-calc-max')).data, 'TSh 250,000');
        expect(t.widget<Text>(_k('pc-calc-expected')).data, 'TSh 125,000');
        await _tap(t, find.text('75%'));
        expect(t.widget<Text>(_k('pc-calc-expected')).data, 'TSh 187,500');
        await _next(t); // saves, then previews
        final sent = api.only('POST', '$cBase/campaigns').b;
        expect(sent['name'], {
          'en': 'Five visits, one smoothie',
          'sw': 'Ziara tano, smoothie moja',
        });
        expect(sent['eligibleCategories'], ['direct', 'platform_pass']);
        expect(sent['stampsRequired'], 4, reason: 'template');
        expect(sent['objective'], 'retention');
        expect(sent['estimatedCostTzs'], 5000);
        expect(sent['startsAt'], '2027-01-10');
        expect(
          sent.containsKey('redemptionPercent'),
          isFalse,
          reason: 'the planning share is never stored',
        );
        expect(_k('pc-check-ok'), findsOneWidget);
        expect(_k('pc-member-card'), findsOneWidget);
        expect(
          find.textContaining('TSh'),
          findsNothing,
          reason: 'members never see the partner cost',
        );
        // member wording in Swahili
        await _tap(
          t,
          find
              .descendant(
                of: _k('pc-pv-lang'),
                matching: find.text(h.tr('pc.f.sw')),
              )
              .first,
        );
        expect(
          t.widget<Text>(_k('pc-pv-name')).data,
          'Ziara tano, smoothie moja',
        );
        await _tap(t, _k('pc-done'));
        expect(seen.single, '/owner/rewards/gym_a/campaigns/c/lcp_1');
        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getKeys().where((k) => k.startsWith('ff.campaign.unsaved')),
          isEmpty,
          reason: 'saved work is not kept on the phone',
        );
      },
    );

    apiTest(
      'server validation is the authority: the field is named and its step opens',
      (t, api) async {
        seed(api);
        api.fail('POST $cBase/campaigns', 422, {
          'error': 'validation_failed',
          'fields': [
            {'path': 'name.sw', 'code': 'required'},
            {'path': 'stampsRequired', 'code': 'out_of_range'},
          ],
        });
        final h = await pumpPage(
          t,
          api,
          PartnerCampaignBuilderPage(gymId: cGym, now: _now),
          user: cOwner,
        );
        await _tap(t, _k('pc-save'));
        expect(t.widget<Text>(_k('pc-step-title')).data, h.tr('pc.s.basics'));
        expect(find.text(h.tr('pc.b.fixFields')), findsOneWidget);
        expect(find.text(h.tr('pc.fe.required')), findsWidgets);
        expect(find.textContaining('validation_failed'), findsNothing);
      },
    );

    apiTest(
      'a lost connection keeps the work on the phone and offers it back after a restart',
      (t, api) async {
        seed(api);
        api.fail('POST $cBase/campaigns', 503, {'error': 'unavailable'});
        final h = await pumpPage(
          t,
          api,
          PartnerCampaignBuilderPage(gymId: cGym, now: _now),
          user: cOwner,
        );
        await _next(t);
        await _type(t, 'pc-name-en', 'Kept through the outage');
        await _tap(t, _k('pc-save'));
        expect(find.text(h.tr('pc.err.save')), findsOneWidget);
        final prefs = await SharedPreferences.getInstance();
        final key = prefs.getKeys().singleWhere(
          (k) => k.startsWith('ff.campaign.unsaved'),
        );
        expect(
          key,
          'ff.campaign.unsaved.usr_own.gym_a.new',
          reason: 'bound to the account and the gym',
        );
        expect(
          jsonDecode(prefs.getString(key)!)['form']['name']['en'],
          'Kept through the outage',
        );

        // the app is closed and opened again
        api.heal('POST $cBase/campaigns');
        await pumpPage(
          t,
          api,
          PartnerCampaignBuilderPage(
            key: const Key('again'),
            gymId: cGym,
            now: _now,
          ),
          user: cOwner,
        );
        expect(_k('pc-recover'), findsOneWidget);
        await _tap(t, _k('pc-recover-use'));
        await _tap(t, _k('pc-save'));
        expect(
          api.only('POST', '$cBase/campaigns').b['name']['en'],
          'Kept through the outage',
        );
        expect(
          prefs.getKeys().where((k) => k.startsWith('ff.campaign.unsaved')),
          isEmpty,
        );
      },
    );

    apiTest('going to the background keeps typed work at once', (t, api) async {
      seed(api);
      await pumpPage(
        t,
        api,
        PartnerCampaignBuilderPage(gymId: cGym, now: _now),
        user: cOwner,
      );
      await _next(t);
      final f = find.descendant(
        of: _k('pc-name-en'),
        matching: find.byType(EditableText),
      );
      await t.enterText(f, 'Interrupted by a call');
      await t.pump(const Duration(milliseconds: 50)); // before the debounce
      for (final st in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        t.binding.handleAppLifecycleStateChanged(st);
      }
      await t.pump();
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getKeys().where((k) => k.startsWith('ff.campaign.unsaved')),
        hasLength(1),
      );
      for (final st in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        t.binding.handleAppLifecycleStateChanged(st);
      }
      await t.pumpAndSettle();
      expect(find.text('Interrupted by a call'), findsOneWidget);
    });

    apiTest(
      'version conflict: someone else changed it; work kept, latest loaded on request',
      (t, api) async {
        seed(api);
        api.fail('PUT $cBase/campaigns/lcp_1/draft', 409, {
          'error': 'version_conflict',
        });
        await pumpPage(
          t,
          api,
          PartnerCampaignBuilderPage(
            gymId: cGym,
            campaignId: 'lcp_1',
            now: _now,
          ),
          user: cOwner,
        );
        await _type(t, 'pc-name-en', 'My edit');
        await _tap(t, _k('pc-save'));
        expect(api.only('PUT', '$cBase/campaigns/lcp_1/draft').b['version'], 1);
        expect(_k('pc-conflict'), findsOneWidget);
        api.on('GET $cBase/campaigns/lcp_1', {
          'campaign': _draft(version: 7, name: 'Changed on the portal'),
        });
        await _tap(t, _k('pc-conflict-load'));
        expect(_k('pc-conflict'), findsNothing);
        expect(
          _k('pc-recover'),
          findsOneWidget,
          reason: 'my edit is offered back, not lost',
        );
        expect(find.text('Changed on the portal'), findsOneWidget);
      },
    );

    apiTest(
      'a draft started on the portal continues in the app (and saves with its version)',
      (t, api) async {
        seed(api);
        api.on('GET $cBase/campaigns/lcp_1', {
          'campaign': _draft(version: 3, name: 'Started on the portal'),
        });
        await pumpPage(
          t,
          api,
          PartnerCampaignBuilderPage(
            gymId: cGym,
            campaignId: 'lcp_1',
            now: _now,
          ),
          user: cManager,
        );
        expect(find.text('Started on the portal'), findsOneWidget);
        await _type(t, 'pc-name-en', 'Finished in the app');
        await _tap(t, _k('pc-save'));
        final b = api.only('PUT', '$cBase/campaigns/lcp_1/draft').b;
        expect(b['version'], 3);
        expect(b['name']['en'], 'Finished in the app');
      },
    );

    apiTest('leaving with unsaved changes asks first; back is not silent', (
      t,
      api,
    ) async {
      seed(api);
      await pumpPage(
        t,
        api,
        PartnerCampaignBuilderPage(gymId: cGym, now: _now),
        user: cOwner,
      );
      await _next(t);
      await _type(t, 'pc-name-en', 'Half done');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(_k('pc-leave'), findsOneWidget);
      await _tap(t, _k('pc-leave-stay'));
      expect(_k('pc-builder'), findsOneWidget);
      expect(find.text('Half done'), findsOneWidget);
    });

    apiTest('an audience the gym may not use cannot be chosen', (t, api) async {
      seed(api, categories: ['direct']);
      final h = await pumpPage(
        t,
        api,
        PartnerCampaignBuilderPage(gymId: cGym, now: _now),
        user: cOwner,
      );
      await _next(t);
      await _next(t);
      expect(find.text(h.tr('pc.who.notAllowed')), findsNWidgets(2));
      await _tap(t, _k('pc-aud-both'));
      expect(_k('pc-pass-more'), findsNothing, reason: 'still direct');
    });

    apiTest(
      'changing approved terms: start day and stock are locked; the first save creates the revision',
      (t, api) async {
        seed(api);
        api.on('GET $cBase/campaigns/lcp_1', {
          'campaign': cCampaign(version: 9),
        });
        api.on('POST $cBase/campaigns/lcp_1/revisions', {
          'campaign': cCampaign(
            version: 10,
            open: cTerms(id: 'ltm_2', version: 2, status: 'draft', stamps: 4),
          ),
          'changed': ['stampsRequired'],
          'material': true,
        });
        await pumpPage(
          t,
          api,
          PartnerCampaignBuilderPage(
            gymId: cGym,
            campaignId: 'lcp_1',
            now: _now,
          ),
          user: cOwner,
        );
        expect(_k('pc-b-revising'), findsOneWidget);
        await _next(t);
        await _next(t);
        await _type(t, 'pc-stamps', '4');
        await _next(t);
        expect(
          t
              .widget<TextField>(
                find.descendant(
                  of: _k('pc-inventory'),
                  matching: find.byType(TextField),
                ),
              )
              .enabled,
          isFalse,
        );
        await _tap(t, _k('pc-save'));
        final b = api.only('POST', '$cBase/campaigns/lcp_1/revisions').b;
        expect(b['version'], 9);
        expect(b['stampsRequired'], 4);
        expect(b.containsKey('startsAt'), isFalse);
        expect(b.containsKey('inventoryTotal'), isFalse);
      },
    );

    apiTest('a campaign that can no longer change says so', (t, api) async {
      seed(api);
      api.on('GET $cBase/campaigns/lcp_1', {
        'campaign': cCampaign(status: 'completed'),
      });
      await pumpPage(
        t,
        api,
        PartnerCampaignBuilderPage(gymId: cGym, campaignId: 'lcp_1', now: _now),
        user: cOwner,
      );
      expect(_k('pc-not-editable'), findsOneWidget);
      expect(_k('pc-save'), findsNothing);
    });

    apiTest(
      'redeem-only staff cannot open the wizard and nothing is requested',
      (t, api) async {
        await pumpPage(
          t,
          api,
          PartnerCampaignBuilderPage(gymId: cGym, now: _now),
          user: cRedeemer,
          keepRequests: true,
        );
        expect(_k('pc-no-access'), findsOneWidget);
        expect(_k('pc-save'), findsNothing);
      },
    );

    for (final width in [320.0, 360.0, 390.0, 430.0, 820.0]) {
      for (final lang in ['en', 'sw']) {
        apiTest('every step fits $width wide, $lang, text at 200%', (
          t,
          api,
        ) async {
          seed(api);
          api.on('GET $cBase/campaigns/lcp_1', {'campaign': _draft()});
          api.on(
            'POST $cBase/campaigns/lcp_1/member-preview',
            _preview(pass: true),
          );
          api.on('POST $cBase/campaigns/lcp_1/validate', {
            'valid': false,
            'fields': [
              {'path': 'rewardValidityDays', 'code': 'out_of_range'},
            ],
          });
          await pumpPage(
            t,
            api,
            PartnerCampaignBuilderPage(
              gymId: cGym,
              campaignId: 'lcp_1',
              now: _now,
            ),
            user: cOwner,
            lang: lang,
            textScale: 2.0,
            size: Size(width, 740),
          );
          expect(t.takeException(), isNull, reason: 'basics');
          for (final step in ['who', 'reward', 'dates', 'preview']) {
            await _next(t);
            expect(t.takeException(), isNull, reason: step);
          }
          expect(_k('pc-check-bad'), findsOneWidget);
          await _tap(t, _k('pc-prev'));
          expect(t.takeException(), isNull);
        });
      }
    }
  });
}
