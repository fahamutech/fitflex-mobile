// Choose who you are: gym staff are not an account type anyone can register
// as (the server refuses it). Their gym owner adds them, and they sign in.

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/router.dart';
import 'package:fitflexmobile/screens/role_screen.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/components/components.dart';
import 'package:fitflexmobile/shared/design_tokens.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/photo_hero_flag.dart';
import 'package:fitflexmobile/shared/theme_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester, {String lang = 'en'}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final api = ApiClient(baseUrl: 'http://localhost:0');
  final router = GoRouter(
    initialLocation: AppRoutes.role,
    routes: [
      GoRoute(path: AppRoutes.role, builder: (_, _) => const RoleScreen()),
      GoRoute(
        path: AppRoutes.auth,
        builder: (_, _) => const Scaffold(body: Text('sign-in page')),
      ),
      GoRoute(
        path: AppRoutes.signUp,
        builder: (_, _) => const Scaffold(body: Text('sign-up page')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    AppScope(
      api: api,
      auth: AuthState(api),
      child: ThemeScope(
        notifier: ThemeNotifier(),
        child: FFLocaleScope(
          notifier: FFLocale()..set(Locale(lang)),
          child: MaterialApp.router(
            theme: buildTheme(),
            supportedLocales: const [Locale('en'), Locale('sw')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            routerConfig: router,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => debugPhotoHeroUiOverride = null);

  for (final hero in [false, true]) {
    group('photo hero ${hero ? 'on' : 'off'}', () {
      setUp(() => debugPhotoHeroUiOverride = hero);

      testWidgets('four account types, and no gym staff tile', (tester) async {
        await _pump(tester);
        expect(find.byType(FFChoiceTile), findsNWidgets(4));
        for (final label in [
          'Gym Member',
          'Gym Owner',
          'Personal Trainer',
          'Fitness Vendor',
        ]) {
          expect(find.widgetWithText(FFChoiceTile, label), findsOneWidget);
        }
        expect(find.text('Gym Staff'), findsNothing);
      });

      testWidgets('tells staff their owner adds them, and opens sign-in', (
        tester,
      ) async {
        await _pump(tester);
        final signIn = find.byKey(const Key('role-staff-sign-in'));
        await tester.ensureVisible(signIn);
        await tester.pumpAndSettle();
        expect(
          find.text('Work at a gym? The gym owner adds you.'),
          findsOneWidget,
        );
        await tester.tap(signIn);
        await tester.pumpAndSettle();
        expect(find.text('sign-in page'), findsOneWidget);
      });

      testWidgets('the staff line fits in Swahili', (tester) async {
        await _pump(tester, lang: 'sw');
        await tester.ensureVisible(find.byKey(const Key('role-staff-hint')));
        await tester.pumpAndSettle();
        expect(find.text('Umeshaongezwa? Ingia'), findsOneWidget);
        expect(find.text('Mfanyakazi wa Gym'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    });
  }
}
