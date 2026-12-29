import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:fitflexmobile/shared/feature_tour.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/light_system_flag.dart';
import 'package:fitflexmobile/shared/rewards/rewards_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Member extends Fake implements AuthState {
  @override
  bool get isSignedIn => true;
  @override
  Map<String, dynamic> get user => {'id': '42', 'userType': 'member'};
}

void main() {
  testWidgets('skipping persists across home visits in Swahili', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'FitFlex',
      packageName: 'test',
      version: '1',
      buildNumber: '2',
      buildSignature: '',
    );
    final locale = FFLocale()..set(const Locale('sw'));
    Future<void> arrive() async {
      await tester.pumpWidget(
        FFLocaleScope(
          notifier: locale,
          child: MaterialApp(
            home: TourArrival(auth: _Member(), child: const Scaffold()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await arrive();
    expect(find.text('Karibu FitFlex'), findsOneWidget);
    await tester.tap(find.text('Ruka'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await arrive();
    expect(find.byType(FeatureTour), findsNothing);
  });

  test(
    'first visit, build changes, 30 days away and account isolation',
    () async {
      final now = DateTime.utc(2026, 1, 1);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(tourReason(prefs, 'a', '1', now), 'tour.welcome');
      await prefs.setString('a.build', '1');
      await prefs.setInt('a.last', now.millisecondsSinceEpoch);
      expect(
        tourReason(prefs, 'a', '1', now.add(const Duration(days: 29))),
        isNull,
      );
      expect(
        tourReason(prefs, 'a', '1', now.add(const Duration(days: 30))),
        'tour.return',
      );
      expect(tourReason(prefs, 'a', '2', now), 'tour.update');
      expect(tourReason(prefs, 'b', '1', now), 'tour.welcome');
    },
  );

  test('staff only see their permissions and shared messages', () {
    expect(
      tourTips('gym_staff', {
        'aclPermissions': ['members'],
      }).map((t) => t.body),
      ['tour.members', 'tour.messages'],
    );
    expect(
      tourTips('vendor_staff', {
        'vendorPermissions': ['orders'],
      }).map((t) => t.body),
      ['tour.orders', 'tour.messages'],
    );
    for (final role in ['member', 'trainer', 'gym_operator', 'vendor']) {
      expect(tourTips(role, {}).length, greaterThan(1));
    }
  });

  test('members learn check-in, trainers and what Profile holds', () {
    addTearDown(() => debugLoyaltyRewardsOverride = null);
    List<TourTip> member() => tourTips('member', {});
    debugLoyaltyRewardsOverride = true;
    expect(member().map((t) => t.title), [
      'member.gyms',
      'pay.product.fitflexPass',
      'member.trainers',
      kLightSystemUi ? 'member.checkInNav' : 'member.showQr',
      'activity.title',
      'member.shop',
      'inbox.title',
      'member.profile',
    ]);
    expect(member().last.points.map((p) => p.label), [
      'member.editProfile',
      'community.title',
      'rewards.title',
      'sessions.title',
      'member.changePin',
      'member.help',
    ]);
    // A build without Rewards doesn't promise it.
    debugLoyaltyRewardsOverride = false;
    expect(
      member().last.points.map((p) => p.label),
      isNot(contains('rewards.title')),
    );
    // Every line exists in both languages.
    for (final lang in ['en', 'sw']) {
      final locale = FFLocale()..set(Locale(lang));
      for (final t in member()) {
        for (final key in [
          t.title,
          t.body,
          'tour.activityEvents',
          ...t.points.map((p) => p.label),
        ]) {
          expect(locale.t(key), isNot(key), reason: '$lang $key');
        }
      }
    }
  });

  test('events are mentioned only once the server has them on', () {
    var on = false;
    final activity = tourTips(
      'member',
      {},
      eventsOn: () => on,
    ).singleWhere((t) => t.title == 'activity.title');
    expect(activity.bodyNow, 'tour.activity');
    on = true;
    expect(activity.bodyNow, 'tour.activityEvents');
  });

  testWidgets('navigate, skip and finish the tour', (tester) async {
    await tester.pumpWidget(
      FFLocaleScope(
        notifier: FFLocale(),
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => FeatureTour(
                    reason: 'tour.welcome',
                    tips: tourTips('trainer', {}),
                  ),
                ),
                child: const Text('Start'),
              ),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('Start');
    await tap('Next');
    expect(find.text('Show my QR'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Clients'), findsOneWidget);
    await tap('Skip');
    await tap('Start');
    await tap('Next');
    await tap('Next');
    await tap('Get started');
    expect(find.byType(FeatureTour), findsNothing);
  });

  testWidgets('swipe moves between tips and Back returns', (tester) async {
    await tester.pumpWidget(
      FFLocaleScope(
        notifier: FFLocale(),
        child: MaterialApp(
          home: Scaffold(
            body: FeatureTour(
              reason: 'tour.welcome',
              tips: tourTips('member', {}),
            ),
          ),
        ),
      ),
    );
    expect(find.text('1 / 8'), findsOneWidget);
    await tester.fling(
      find.byKey(const Key('feature-tour-swipe')),
      const Offset(-300, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('2 / 8'), findsOneWidget);
    expect(find.text('FitFlex Pass'), findsOneWidget);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 8'), findsOneWidget);
    // No tip before the first one.
    await tester.fling(
      find.byKey(const Key('feature-tour-swipe')),
      const Offset(300, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('1 / 8'), findsOneWidget);
  });

  testWidgets('Take a tour stays hidden with the flag off', (tester) async {
    debugFeatureTourOverride = false;
    addTearDown(() => debugFeatureTourOverride = null);
    await tester.pumpWidget(
      FFLocaleScope(
        notifier: FFLocale(),
        child: const MaterialApp(
          home: Scaffold(body: Column(children: [TakeTourTile()])),
        ),
      ),
    );
    expect(find.byKey(const Key('take-tour')), findsNothing);
    debugFeatureTourOverride = true;
    await tester.pumpWidget(
      FFLocaleScope(
        notifier: FFLocale(),
        child: const MaterialApp(
          home: Scaffold(body: Column(children: [TakeTourTile()])),
        ),
      ),
    );
    expect(find.text('Take a tour'), findsOneWidget);
  });
}
