// The feature tour over the real home of each role, with the real router: it
// opens by itself, every tip names something that is on that screen (tab,
// button or bell), it fits a small phone with large text, and it stays closed
// on the next start. Runs in whichever look the build has (LIGHT_SYSTEM_UI).

import 'dart:convert';
import 'dart:io';

import 'package:fitflexmobile/main.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/components/components.dart';
import 'package:fitflexmobile/shared/feature_tour.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/shop_home.dart';
import 'package:fitflexmobile/shared/theme_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

final Map<String, dynamic> _fixtures = _buildFixtures();

/// The recorded answers, with the member's pass still running today.
Map<String, dynamic> _buildFixtures() {
  final all =
      jsonDecode(File('test/fixtures/regression.json').readAsStringSync())
          as Map<String, dynamic>;
  final me = (all['member'] as Map)['GET /me'] as Map;
  final end = DateTime.now()
      .add(const Duration(days: 20))
      .toUtc()
      .toIso8601String();
  me['subscription'] = {
    ...me['subscription'] as Map,
    'renewsAt': end,
    'expiresAt': end,
  };
  return all;
}

/// Tips for something one tap away from the home; checked on its own page.
const _elsewhere = {'member.trainers'};

/// With the whole error, which names the widget that did not fit.
void _expectNoError(WidgetTester tester, String where) {
  final error = tester.takeException();
  expect(
    error,
    isNull,
    reason: '$where: ${error is FlutterError ? error.toStringDeep() : error}',
  );
}

/// Where the router is, by path.
String _at(WidgetTester tester) => GoRouter.of(
  tester.element(find.byType(Navigator).first),
).routerDelegate.currentConfiguration.uri.path;

/// Answers the geolocator plugin as a phone that was never asked, and counts
/// the location prompts.
int _locationPrompts = 0;
void _mockLocation(WidgetTester tester) {
  const channel = MethodChannel('flutter.baseflow.com/geolocator');
  final messenger = tester.binding.defaultBinaryMessenger;
  _locationPrompts = 0;
  messenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'requestPermission') _locationPrompts++;
    return call.method.endsWith('Permission') ? 0 : null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
}

MockClient _client() => MockClient((req) async {
  final role = (req.headers['authorization'] ?? '').replaceFirst('Bearer ', '');
  if (req.method != 'GET') return http.Response('{}', 200);
  final body = ((_fixtures[role] as Map?) ?? const {})['GET ${req.url.path}'];
  if (body == null) {
    return http.Response(jsonEncode({'error': 'not_recorded'}), 404);
  }
  return http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
});

/// Real metrics: the test font's very wide glyphs would never fit.
Future<void> _loadFonts() async {
  for (final (name, file) in [
    ('Inter', 'Inter'),
    ('Plus Jakarta Sans', 'PlusJakartaSans'),
  ]) {
    final loader = FontLoader(name);
    for (final w in [400, 500, 600, 700, 800]) {
      loader.addFont(rootBundle.load('assets/fonts/$file-$w.ttf'));
    }
    await loader.load();
  }
}

Future<void> _settle(WidgetTester tester, [int frames = 14]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
}

Future<void> _start(WidgetTester tester, String role, String lang) async {
  final api = ApiClient(baseUrl: 'http://fixtures.local');
  final auth = AuthState(api);
  await auth.hydrate();
  await tester.pumpWidget(
    FitFlexApp(
      key: UniqueKey(),
      api: api,
      auth: auth,
      locale: FFLocale()..set(Locale(lang)),
      themeNotifier: ThemeNotifier(),
    ),
  );
  await _settle(tester);
}

/// Leaves no timers behind.
Future<void> _stop(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 31));
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    debugShopHomeV2Override = false;
    debugFeatureTourOverride = true;
  });
  tearDownAll(() {
    debugShopHomeV2Override = null;
    debugFeatureTourOverride = null;
  });

  for (final role in ['member', 'trainer', 'gym_operator', 'vendor']) {
    for (final lang in ['en', 'sw']) {
      testWidgets('$role ($lang): the tour opens once and fits a small phone', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        _mockLocation(tester);
        // The app caps this at 1.3.
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(() {
          tester.platformDispatcher.clearTextScaleFactorTestValue();
          tester.view.reset();
        });
        PackageInfo.setMockInitialValues(
          appName: 'FitFlex',
          packageName: 'test',
          version: '1',
          buildNumber: '2',
          buildSignature: '',
        );
        final user = ((_fixtures[role] as Map)['GET /me'] as Map)['user'];
        SharedPreferences.setMockInitialValues({
          'token': role,
          'role': role,
          'user': jsonEncode(user),
          'locale': lang,
          'lang_selected': true,
        });
        await http.runWithClient(() async {
          await _start(tester, role, lang);
          expect(tester.takeException(), isNull);
          final tour = find.byType(FeatureTour);
          expect(tour, findsOneWidget);

          final tips = tester.widget<FeatureTour>(tour).tips;
          for (final (i, tip) in tips.indexed) {
            final context = tester.element(tour);
            final title = context.tr(tip.title);
            expect(find.text('${i + 1} / ${tips.length}'), findsOneWidget);
            expect(
              find.descendant(of: tour, matching: find.text(title)),
              findsOneWidget,
            );
            // The same words are on the screen behind it.
            final behind =
                [
                  ...find.text(title, skipOffstage: false).evaluate(),
                  ...find.byTooltip(title, skipOffstage: false).evaluate(),
                ].where(
                  (e) =>
                      e.findAncestorWidgetOfExactType<FeatureTour>() == null,
                );
            if (!_elsewhere.contains(tip.title)) {
              expect(behind, isNotEmpty, reason: '"$title" is not on the home');
            }
            // A member sees the page itself behind the card, with the button
            // that opens it lit up and clear of the card.
            expect(litTourTarget, tip.target);
            if (tip.route != null) expect(_at(tester), tip.route);
            if (tip.target case final target?) {
              final lit = tourTargetRect(target)!;
              final card = tester.getRect(
                find.descendant(
                  of: tour,
                  matching: find.byKey(const Key('feature-tour-swipe')),
                ),
              );
              expect(lit.isEmpty, isFalse);
              expect(card.overlaps(lit), isFalse, reason: title);
              // A tap on it does not end the tour.
              await tester.tapAt(lit.center);
              await _settle(tester, 1);
              expect(tour, findsOneWidget);
            }
            // Its buttons can be reached and are not cut off.
            final next = find.byKey(const Key('feature-tour-next'));
            await tester.ensureVisible(next);
            await _settle(tester, 1);
            final box = tester.getRect(next);
            expect(box.left, greaterThanOrEqualTo(0));
            expect(box.right, lessThanOrEqualTo(320));
            expect(box.bottom, lessThanOrEqualTo(568));
            _expectNoError(tester, title);
            await tester.tap(next);
            await _settle(tester, 2);
          }
          expect(tour, findsNothing);
          // Back where it opened, with nothing left lit and nothing asked.
          await _settle(tester, 4);
          expect(tour, findsNothing);
          expect(litTourTarget, isNull);
          expect(_locationPrompts, 0);
          if (role == 'member') expect(_at(tester), '/member');
          await _stop(tester);

          // The next start of the same build leaves the person alone.
          await _start(tester, role, lang);
          expect(tour, findsNothing);

          // "Take a tour" brings it back; for a member it is on Profile.
          if (role == 'member') {
            final ctx = tester.element(find.byType(Navigator).first);
            final locale = FFLocale.active;
            // Trainers is a button on the Gyms tab.
            GoRouter.of(ctx).go('/member/gyms');
            await _settle(tester, 6);
            // Opened by the person, the tab asks where they are as before.
            expect(_locationPrompts, 1);
            expect(
              find.widgetWithText(
                FFButton,
                locale.t('member.trainers'),
                skipOffstage: false,
              ),
              findsOneWidget,
            );
            // Everything the last tip lists is on Profile, in that order.
            GoRouter.of(ctx).go('/member/profile');
            await _settle(tester, 6);
            for (final point in tips.last.points) {
              final row = find.text(locale.t(point.label));
              for (var i = 0; row.evaluate().isEmpty && i < 40; i++) {
                await tester.drag(
                  find.byType(Scrollable).first,
                  const Offset(0, -150),
                );
                await tester.pump();
              }
              expect(row, findsWidgets, reason: point.label);
            }
          }
          if (role == 'member' || role == 'vendor') {
            final take = find.byKey(const Key('take-tour'));
            if (role == 'member') {
              await tester.scrollUntilVisible(
                take,
                200,
                scrollable: find.byType(Scrollable).first,
              );
            }
            await tester.ensureVisible(take);
            await _settle(tester, 1);
            await tester.tap(take);
            await _settle(tester, 2);
            expect(tour, findsOneWidget);
          }
          await _stop(tester);
        }, _client);
      });
    }
  }
}
