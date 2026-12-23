// FitFlex Rewards M7-5E — owner grants and removes the two Rewards
// permissions independently; recipient-specific notices (synthetic data only).
import 'package:fitflexmobile/screens/owner/campaigns/partner_campaign_notices_page.dart';
import 'package:fitflexmobile/screens/owner/owner_staff_page.dart';
import 'package:fitflexmobile/shared/rewards/rewards_flag.dart';
import 'package:fitflexmobile/shared/widgets/staff_form_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/campaign_fixtures.dart';
import 'support/recording_api.dart';

Finder _k(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pumpAndSettle();
}

Map<String, dynamic> _staff(List<String> acl) => {
  'id': 'usr_s1',
  'displayName': 'Neema J.',
  'email': 'neema@example.test',
  'gymIds': [cGym],
  'aclPermissions': acl,
};

void _seedStaff(RecordingApi api, List<String> acl) {
  api.on('GET /owner/staff', [_staff(acl)]);
  api.on('GET /owner/gyms', [
    {'id': cGym, 'name': 'Gym A'},
  ]);
}

/// Opens the edit form and, when [to] is given, scrolls its lazy list until
/// that row exists.
Future<void> _openEdit(
  WidgetTester t, {
  String? to = 'staff-rewards-note',
}) async {
  await _tap(t, find.byIcon(Icons.edit).first);
  if (to == null) return;
  await t.scrollUntilVisible(
    _k(to),
    200,
    scrollable: find
        .descendant(
          of: find.byType(StaffFormPage),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await t.pumpAndSettle();
}

bool _ticked(WidgetTester t, String scope) =>
    t.widget<CheckboxListTile>(_k('staffPermission_$scope')).value == true;

extension on RecordedRequest {
  Map<String, dynamic> get b => (body as Map).cast<String, dynamic>();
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

  group('M7-5E staff permissions (owner)', () {
    test('which permissions the app offers follows the switches', () {
      expect(staffRewardScopes(), ['loyalty_redeem', 'loyalty_manage']);
      debugLoyaltyPartnerCampaignsOverride = false;
      expect(staffRewardScopes(), ['loyalty_redeem'], reason: 'M6d only');
      debugLoyaltyPartnerRedemptionOverride = false;
      expect(staffRewardScopes(), isEmpty);
    });

    apiTest(
      'grants campaign management alone: redeem is not added, other permissions stay',
      (t, api) async {
        _seedStaff(api, ['checkins', 'members']);
        final h = await pumpPage(t, api, const OwnerStaffPage(), user: cOwner);
        await _openEdit(t);
        expect(_ticked(t, 'loyalty_manage'), isFalse);
        expect(
          _ticked(t, 'loyalty_redeem'),
          isFalse,
          reason: 'nothing granted automatically',
        );
        expect(find.text(h.tr('om.staff.loyalty.note')), findsOneWidget);
        await _tap(t, _k('staffPermission_loyalty_manage'));
        expect(
          _ticked(t, 'loyalty_redeem'),
          isFalse,
          reason: 'independent (D-R119)',
        );
        await _tap(t, find.text(h.tr('member.save')).last);
        final sent = api.only('PUT', '/owner/staff/usr_s1').b;
        expect(sent['aclPermissions'], [
          'checkins',
          'members',
          'loyalty_manage',
        ]);
      },
    );

    apiTest('removes redeem and keeps manage and everything else', (
      t,
      api,
    ) async {
      _seedStaff(api, ['checkins', 'loyalty_redeem', 'loyalty_manage', 'shop']);
      final h = await pumpPage(t, api, const OwnerStaffPage(), user: cOwner);
      expect(
        find.textContaining(h.tr('om.staff.scope.loyalty_manage')),
        findsOneWidget,
        reason: 'the list names the permission in words',
      );
      expect(find.textContaining('loyalty_'), findsNothing);
      await _openEdit(t);
      await _tap(t, _k('staffPermission_loyalty_redeem'));
      await _tap(t, find.text(h.tr('member.save')).last);
      expect(api.only('PUT', '/owner/staff/usr_s1').b['aclPermissions'], [
        'checkins',
        'loyalty_manage',
        'shop',
      ]);
    });

    apiTest(
      'with campaigns switched off the form never drops a permission it does not show',
      (t, api) async {
        debugLoyaltyPartnerCampaignsOverride = false;
        debugLoyaltyPartnerRedemptionOverride = false;
        _seedStaff(api, ['checkins', 'loyalty_manage', 'loyalty_redeem']);
        final h = await pumpPage(t, api, const OwnerStaffPage(), user: cOwner);
        await _openEdit(t, to: null);
        await t.scrollUntilVisible(
          _k('staffPermission_communications'),
          200,
          scrollable: find
              .descendant(
                of: find.byType(StaffFormPage),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(_k('staffPermission_loyalty_manage'), findsNothing);
        expect(_k('staff-rewards-note'), findsNothing);
        await _tap(t, _k('staffPermission_members'));
        await _tap(t, find.text(h.tr('member.save')).last);
        expect(api.only('PUT', '/owner/staff/usr_s1').b['aclPermissions'], [
          'checkins',
          'loyalty_manage',
          'loyalty_redeem',
          'members',
        ]);
      },
    );

    for (final lang in ['en', 'sw']) {
      apiTest('the Rewards permissions fit 320 wide, $lang, text at 200%', (
        t,
        api,
      ) async {
        _seedStaff(api, ['checkins']);
        await pumpPage(
          t,
          api,
          const OwnerStaffPage(),
          user: cOwner,
          lang: lang,
          textScale: 2.0,
          size: const Size(320, 740),
        );
        await _openEdit(t);
        await t.ensureVisible(_k('staff-rewards-note'));
        await t.pump();
        expect(t.takeException(), isNull);
      });
    }
  });

  group('M7-5E notices', () {
    Map<String, dynamic> list({bool read = false, bool resolved = false}) =>
        cNotices([
          cNotice(
            'n1',
            'handover_ready',
            read: read,
            action: true,
            ack: true,
            resolved: resolved,
          ),
          cNotice('n2', 'inventory_low', read: true),
        ]);

    apiTest(
      'counts say what is unread and what still needs action; reading does not resolve',
      (t, api) async {
        var state = list();
        api.onCall('GET $cBase/campaign-notices', (_) => state);
        api.onCall('POST $cBase/campaign-notices/n1/read', (_) {
          state = list(read: true);
          return {};
        });
        final h = await pumpPage(
          t,
          api,
          const PartnerCampaignNoticesPage(gymId: cGym),
          user: cOwner,
        );
        expect(
          find.descendant(
            of: _k('pc-notices-unread'),
            matching: find.textContaining('1'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _k('pc-notices-actions'),
            matching: find.textContaining('1'),
          ),
          findsOneWidget,
        );
        await _tap(t, _k('pc-notice-read-n1'));
        expect(
          find.descendant(
            of: _k('pc-notices-unread'),
            matching: find.textContaining('0'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _k('pc-notices-actions'),
            matching: find.textContaining('1'),
          ),
          findsOneWidget,
          reason: 'still open for the gym',
        );
        expect(find.text(h.tr('pcm.notice.actionRequired')), findsOneWidget);
        expect(_k('pc-notice-ack-n1'), findsOneWidget);
      },
    );

    apiTest('dealt with on another device: coming back to the app shows it', (
      t,
      api,
    ) async {
      var state = list();
      api.onCall('GET $cBase/campaign-notices', (_) => state);
      await pumpPage(
        t,
        api,
        const PartnerCampaignNoticesPage(gymId: cGym),
        user: cManager,
      );
      expect(_k('pc-notice-ack-n1'), findsOneWidget);
      state = list(
        read: false,
        resolved: true,
      ); // the owner resolved it on the portal; this reader has not read it
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
      await t.pumpAndSettle();
      expect(_k('pc-notice-ack-n1'), findsNothing);
      expect(
        _k('pc-notice-read-n1'),
        findsOneWidget,
        reason: 'read stays personal (D-R100)',
      );
    });

    apiTest('someone else resolved it first: said in words, list refreshed', (
      t,
      api,
    ) async {
      var state = list();
      api.onCall('GET $cBase/campaign-notices', (_) => state);
      final h = await pumpPage(
        t,
        api,
        const PartnerCampaignNoticesPage(gymId: cGym),
        user: cOwner,
      );
      api.fail('POST $cBase/campaign-notices/n1/resolve', 409, {
        'error': 'version_conflict',
      });
      state = list(resolved: true);
      await _tap(t, _k('pc-notice-ack-n1'));
      expect(find.text(h.tr('pc.e.version_conflict')), findsOneWidget);
      expect(_k('pc-notice-ack-n1'), findsNothing);
    });

    apiTest(
      'permission removed mid-operation: the list closes, nothing stays',
      (t, api) async {
        api.on('GET $cBase/campaign-notices', list());
        await pumpPage(
          t,
          api,
          const PartnerCampaignNoticesPage(gymId: cGym),
          user: cManager,
        );
        api.fail('POST $cBase/campaign-notices/n1/read', 403, {
          'error': 'acl_forbidden',
        });
        api.fail('GET $cBase/campaign-notices', 403, {
          'error': 'acl_forbidden',
        });
        await _tap(t, _k('pc-notice-read-n1'));
        expect(_k('pc-no-access'), findsOneWidget);
        expect(_k('pc-notice-n1'), findsNothing);
      },
    );
  });
}
