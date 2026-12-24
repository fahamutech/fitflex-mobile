// FitFlex Rewards · D-R130 (M75-D6): the redeem screen behind its gate.
// Synthetic data only.
import 'package:fitflexmobile/screens/owner/rewards/partner_redeem_gate.dart';
import 'package:fitflexmobile/shared/rewards/rewards_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'support/recording_api.dart';

const _owner = {'id': 'usr_own', 'userType': 'gym_operator'};
const _redeemer = {
  'id': 'usr_stf',
  'userType': 'gym_staff',
  'aclPermissions': ['checkins', 'loyalty_redeem'],
};
const _both = {
  'id': 'usr_both',
  'userType': 'gym_staff',
  'aclPermissions': ['loyalty_redeem', 'loyalty_manage'],
};
const _manager = {
  'id': 'usr_mgr',
  'userType': 'gym_staff',
  'aclPermissions': ['members', 'loyalty_manage'],
};
const _plain = {
  'id': 'usr_plain',
  'userType': 'gym_staff',
  'aclPermissions': ['checkins'],
};
const _member = {'id': 'usr_mem', 'userType': 'member'};

const _ga = 'gym_a';
const _gb = 'gym_b';
String _list(String gym) => 'GET /owner/loyalty/gyms/$gym/redemptions';

Finder _k(String key) => find.byKey(Key(key));

/// The gate with a stand-in for the working screen: it shows which gym it
/// was built for and offers the two calls the real screen makes.
Widget _gate() => PartnerRedeemGate(
  gymId: _ga,
  pageBuilder: (context, gymId, authorise, onRefused) => Scaffold(
    body: Column(
      children: [
        Text('WORKING $gymId', key: const Key('working')),
        TextButton(
          key: const Key('to-b'),
          onPressed: () => authorise(_gb),
          child: const Text('b'),
        ),
        TextButton(
          key: const Key('refused'),
          onPressed: onRefused,
          child: const Text('r'),
        ),
      ],
    ),
  ),
);

void main() {
  setUp(() {
    debugLoyaltyRewardsOverride = true;
    debugLoyaltyRedemptionOverride = true;
    debugLoyaltyPartnerRedemptionOverride = true;
  });
  tearDown(() {
    debugLoyaltyRewardsOverride = null;
    debugLoyaltyRedemptionOverride = null;
    debugLoyaltyPartnerRedemptionOverride = null;
  });

  for (final (name, user) in [
    ('manage-only staff', _manager),
    ('staff without a Rewards permission', _plain),
    ('a member account', _member),
  ]) {
    apiTest(
      '$name: no-permission screen, no request, no camera, no code field',
      (t, api) async {
        await pumpPage(t, api, _gate(), user: user, keepRequests: true);
        expect(_k('prewards-redeem-no-access'), findsOneWidget);
        expect(_k('working'), findsNothing);
        expect(find.byType(MobileScanner), findsNothing);
        expect(find.byType(TextField), findsNothing);
        expect(_k('prewards-code'), findsNothing);
        expect(api.requests, isEmpty, reason: 'the device already knows');
      },
    );
  }

  for (final (name, user) in [
    ('owner', _owner),
    ('redeem-only staff', _redeemer),
    ('staff with both permissions', _both),
  ]) {
    apiTest('$name: the working screen opens after the server says yes', (
      t,
      api,
    ) async {
      api.on(_list(_ga), {'redemptions': []});
      await pumpPage(t, api, _gate(), user: user, keepRequests: true);
      expect(find.text('WORKING $_ga'), findsOneWidget);
      expect(_k('prewards-redeem-no-access'), findsNothing);
      expect(
        api.where('GET', '/owner/loyalty/gyms/$_ga/redemptions'),
        hasLength(1),
      );
    });
  }

  apiTest('nothing of the working screen exists while the check is running', (
    t,
    api,
  ) async {
    api.on(_list(_ga), {'redemptions': []});
    final hold = api.hold(_list(_ga));
    await pumpPage(t, api, _gate(), user: _redeemer, settle: false);
    await t.pump();
    expect(_k('prewards-redeem-checking'), findsOneWidget);
    expect(_k('working'), findsNothing);
    expect(find.byType(MobileScanner), findsNothing);
    expect(find.byType(TextField), findsNothing);
    hold.complete();
    await t.pumpAndSettle();
    expect(_k('working'), findsOneWidget);
  });

  apiTest(
    'the device says yes but the server refuses (permission removed, or another gym): no-permission screen',
    (t, api) async {
      api.fail(_list(_ga), 403, {'error': 'acl_forbidden'});
      await pumpPage(t, api, _gate(), user: _redeemer);
      expect(_k('prewards-redeem-no-access'), findsOneWidget);
      expect(_k('working'), findsNothing);
    },
  );

  apiTest(
    'no answer from the server: the screen stays closed and offers a retry',
    (t, api) async {
      api.fail(_list(_ga), 500);
      await pumpPage(t, api, _gate(), user: _owner);
      expect(_k('prewards-redeem-unknown'), findsOneWidget);
      expect(_k('working'), findsNothing);
      api.heal(_list(_ga));
      api.on(_list(_ga), {'redemptions': []});
      await t.tap(find.text(FFLocaleText.retry));
      await t.pumpAndSettle();
      expect(_k('working'), findsOneWidget);
    },
  );

  apiTest(
    'permission taken away during the session: the next refusal closes the screen',
    (t, api) async {
      api.on(_list(_ga), {'redemptions': []});
      await pumpPage(t, api, _gate(), user: _redeemer);
      expect(_k('working'), findsOneWidget);
      api.fail(_list(_ga), 403, {'error': 'acl_forbidden'});
      await t.tap(_k('refused'));
      await t.pumpAndSettle();
      expect(_k('prewards-redeem-no-access'), findsOneWidget);
      expect(_k('working'), findsNothing);
    },
  );

  apiTest('coming back to the app checks again', (t, api) async {
    api.on(_list(_ga), {'redemptions': []});
    await pumpPage(t, api, _gate(), user: _redeemer);
    expect(_k('working'), findsOneWidget);
    api.fail(_list(_ga), 403, {'error': 'acl_forbidden'});
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(_k('prewards-redeem-no-access'), findsOneWidget);
  });

  apiTest(
    'changing gym asks for that gym first; a refusal there shows no working screen',
    (t, api) async {
      api.on(_list(_ga), {'redemptions': []});
      api.fail(_list(_gb), 403, {'error': 'not_your_gym'});
      await pumpPage(t, api, _gate(), user: _redeemer);
      await t.tap(_k('to-b'));
      await t.pumpAndSettle();
      expect(_k('prewards-redeem-no-access'), findsOneWidget);
      expect(_k('working'), findsNothing);
    },
  );

  apiTest(
    'changing gym where the person may give rewards moves the working screen there',
    (t, api) async {
      api.on(_list(_ga), {'redemptions': []});
      api.on(_list(_gb), {'redemptions': []});
      await pumpPage(t, api, _gate(), user: _owner, keepRequests: true);
      await t.tap(_k('to-b'));
      await t.pumpAndSettle();
      expect(
        api.where('GET', '/owner/loyalty/gyms/$_gb/redemptions'),
        hasLength(1),
      );
      expect(_k('prewards-redeem-no-access'), findsNothing);
    },
  );

  apiTest(
    'another account signs in on the same screen: checked again from nothing',
    (t, api) async {
      api.on(_list(_ga), {'redemptions': []});
      final host = await pumpPage(t, api, _gate(), user: _redeemer);
      expect(_k('working'), findsOneWidget);
      await host.auth.signIn('token2', Map<String, dynamic>.from(_manager));
      await t.pumpAndSettle();
      expect(_k('prewards-redeem-no-access'), findsOneWidget);
      expect(_k('working'), findsNothing);
    },
  );

  apiTest('redemption switched off: no working screen for anyone', (
    t,
    api,
  ) async {
    debugLoyaltyPartnerRedemptionOverride = false;
    await pumpPage(t, api, _gate(), user: _owner, keepRequests: true);
    expect(_k('prewards-redeem-no-access'), findsOneWidget);
    expect(api.requests, isEmpty);
  });
}

/// The retry label as the app shows it in English.
abstract final class FFLocaleText {
  static const retry = 'Try again';
}
