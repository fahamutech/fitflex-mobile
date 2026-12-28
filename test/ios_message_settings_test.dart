// Push notifications reach Android only (`PushService.supported`). An
// iPhone member must not be shown an "Offer notifications" switch that
// changes nothing they can see (App Store guideline 2.1); Android and web
// keep the switch.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/screens/member/member_message_settings_page.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/push_service.dart';

class _Api extends ApiClient {
  _Api() : super(baseUrl: 'http://localhost:0');

  @override
  Future<Map<String, dynamic>> communicationPreferences() async => {
    'preferences': {
      'inAppMarketing': true,
      'pushMarketing': true,
      'whatsappMarketing': false,
      'whatsappAvailable': false,
      'smsMarketing': false,
      'smsTransactional': true,
    },
  };
}

const _otherSwitches = [
  'prefs-inapp-offers',
  'prefs-whatsapp-offers',
  'prefs-sms-offers',
  'prefs-sms-reminders',
];

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('only iPhone loses the offer notifications switch', () {
    for (final p in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = p;
      expect(showPushOffersSwitch, p != TargetPlatform.iOS, reason: '$p');
    }
    // Wherever push is registered, the switch is shown.
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(PushService.supported, isTrue);
    expect(showPushOffersSwitch, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(PushService.supported, isFalse);
  });

  testWidgets('iPhone hides the push switch; Android keeps every switch', (
    tester,
  ) async {
    Future<void> show() async {
      final api = _Api();
      await tester.pumpWidget(
        AppScope(
          api: api,
          auth: AuthState(api),
          child: FFLocaleScope(
            notifier: FFLocale(),
            child: const MaterialApp(home: MemberMessageSettingsPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await show();
      expect(find.byKey(const Key('prefs-push-offers')), findsNothing);
      expect(find.text('Offer notifications'), findsNothing);
      for (final k in _otherSwitches) {
        expect(find.byKey(Key(k), skipOffstage: false), findsOneWidget);
      }

      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await show();
      expect(
        find.byKey(const Key('prefs-push-offers'), skipOffstage: false),
        findsOneWidget,
      );
      for (final k in _otherSwitches) {
        expect(find.byKey(Key(k), skipOffstage: false), findsOneWidget);
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
