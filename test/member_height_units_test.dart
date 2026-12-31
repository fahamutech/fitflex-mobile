// Height at member sign-up and in Edit profile: typed in centimetres or, with
// the switch, in feet and inches (5'11"), always sent as centimetres. Weight
// the same way: kilograms or pounds, always sent as kilograms.
import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/screens/member/member_edit_profile_page.dart';
import 'package:fitflexmobile/screens/member/member_onboarding_controller.dart';
import 'package:fitflexmobile/screens/member/member_onboarding_page.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/design_tokens.dart';
import 'package:fitflexmobile/shared/height.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/models.dart';
import 'package:fitflexmobile/shared/theme_notifier.dart';
import 'package:fitflexmobile/shared/weight.dart';
import 'package:fitflexmobile/shared/widgets/height_field.dart';
import 'package:fitflexmobile/shared/widgets/weight_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApi extends ApiClient {
  _FakeApi() : super(baseUrl: 'http://x.local');

  final List<Map<String, dynamic>> profiles = [];

  @override
  Future<Map<String, dynamic>> updateProfile(
    Map<String, dynamic> profile,
  ) async {
    profiles.add(profile);
    return {'user': <String, dynamic>{}};
  }
}

Widget _app(Widget home, {_FakeApi? api, FFLocale? locale, double text = 1}) {
  final client = api ?? _FakeApi();
  return AppScope(
    api: client,
    auth: AuthState(client),
    child: ThemeScope(
      notifier: ThemeNotifier(),
      child: FFLocaleScope(
        notifier: locale ?? FFLocale(),
        child: MaterialApp(
          theme: buildTheme(),
          supportedLocales: const [Locale('en'), Locale('sw')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(text)),
            child: child!,
          ),
          home: home,
        ),
      ),
    ),
  );
}

final _cm = find.byKey(const Key('height-cm'));
final _feet = find.byKey(const Key('height-feet'));
final _inches = find.byKey(const Key('height-inches'));

String _textIn(WidgetTester tester, Finder field) => tester
    .widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    )
    .controller
    .text;

/// The field alone in a form; what it reported last is `sent.last`.
Future<(GlobalKey<FormState>, List<num?>)> _pumpField(
  WidgetTester tester, {
  num? initial,
  FFLocale? locale,
  double text = 1,
}) async {
  final form = GlobalKey<FormState>();
  final sent = <num?>[];
  await tester.pumpWidget(
    _app(
      locale: locale,
      text: text,
      Scaffold(
        body: SingleChildScrollView(
          child: Form(
            key: form,
            child: FFHeightField(
              label: 'Height',
              initialCm: initial,
              onChanged: sent.add,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (form, sent);
}

final _weight = find.byKey(const Key('weight-value'));

Future<void> _unit(WidgetTester tester, String label) =>
    _tapUnit(tester, 'height-unit', label);

Future<void> _tapUnit(WidgetTester tester, String key, String label) async {
  final option = find.descendant(
    of: find.byKey(Key(key)),
    matching: find.text(label),
  );
  await tester.ensureVisible(option);
  await tester.tap(option);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('conversion', () {
    test('feet and inches to whole centimetres', () {
      expect(cmFromFeetInches(5, 11), 180);
      expect(cmFromFeetInches(5, 6), 168);
      expect(cmFromFeetInches(4, 8), 142);
      expect(cmFromFeetInches(6, 0), 183);
    });

    test('centimetres to the nearest inch, never 12 inches', () {
      expect(formatFeetInches(180), '5\'11"');
      expect(formatFeetInches(168), '5\'6"');
      expect(formatFeetInches(142), '4\'8"');
      expect(formatFeetInches(182), '6\'0"');
    });

    test('every height in feet and inches comes back the same', () {
      for (var total = 24; total <= 98; total++) {
        final pair = (total ~/ 12, total % 12);
        expect(feetInchesFromCm(cmFromFeetInches(pair.$1, pair.$2)), pair);
      }
    });

    test('a height typed in the wrong unit is not possible', () {
      for (final wrong in [1.8, 5.11, 5.9, 511]) {
        expect(isPossibleHeightCm(wrong), isFalse, reason: '$wrong');
      }
    });
  });

  group('the field', () {
    testWidgets('5 ft 11 in is reported as 180 cm and shown both ways', (
      tester,
    ) async {
      final (form, sent) = await _pumpField(tester);
      await _unit(tester, 'ft, in');
      expect(_cm, findsNothing);
      await tester.enterText(_feet, '5');
      await tester.pump();
      expect(sent.last, 152, reason: 'feet alone are 5\'0"');
      await tester.enterText(_inches, '11');
      await tester.pump();
      expect(sent.last, 180);
      expect(find.text('5\'11" = 180 cm'), findsOneWidget);
      expect(form.currentState!.validate(), isTrue);
    });

    testWidgets('switching the unit alone never changes the height', (
      tester,
    ) async {
      final (_, sent) = await _pumpField(tester, initial: 181);
      expect(_textIn(tester, _cm), '181');
      await _unit(tester, 'ft, in');
      expect(_textIn(tester, _feet), '5');
      expect(_textIn(tester, _inches), '11');
      await _unit(tester, 'cm');
      expect(_textIn(tester, _cm), '181', reason: 'not 180');
      expect(sent, isEmpty);
    });

    testWidgets('empty is fine: height is optional', (tester) async {
      final (form, sent) = await _pumpField(tester, initial: 170);
      await tester.enterText(_cm, '');
      await tester.pump();
      expect(sent.last, isNull);
      expect(form.currentState!.validate(), isTrue);
      await _unit(tester, 'ft, in');
      expect(form.currentState!.validate(), isTrue);
    });

    testWidgets('a height that cannot be right is said, not sent', (
      tester,
    ) async {
      final (form, sent) = await _pumpField(tester);
      await tester.enterText(_cm, '5.11');
      await tester.pump();
      expect(sent.last, isNull);
      expect(form.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('Enter a height from 60 to 250 cm.'), findsOneWidget);

      await _unit(tester, 'ft, in');
      await tester.enterText(_feet, '5');
      await tester.enterText(_inches, '12');
      await tester.pump();
      expect(sent.last, isNull);
      expect(form.currentState!.validate(), isFalse);
      expect(find.text('Inches go from 0 to 11.'), findsOneWidget);

      await tester.enterText(_feet, '');
      await tester.enterText(_inches, '6');
      await tester.pump();
      expect(find.text('Add the feet too, for example 5.'), findsOneWidget);
      expect(form.currentState!.validate(), isFalse);
    });

    testWidgets('a stored height out of range does not block saving', (
      tester,
    ) async {
      final (form, _) = await _pumpField(tester, initial: 5.9);
      expect(form.currentState!.validate(), isTrue);
    });

    testWidgets('the unit is remembered on this device', (tester) async {
      await _pumpField(tester);
      await _unit(tester, 'ft, in');
      await tester.pumpWidget(const SizedBox());
      await _pumpField(tester, initial: 168);
      expect(_textIn(tester, _feet), '5');
      expect(_textIn(tester, _inches), '6');
    });

    for (final lang in ['en', 'sw']) {
      for (final text in [1.0, 2.0]) {
        testWidgets('fits a 360 wide phone ($lang, ${text}x text)', (
          tester,
        ) async {
          tester.view.physicalSize = const Size(360, 800);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await _pumpField(
            tester,
            initial: 180,
            text: text,
            locale: FFLocale()..set(Locale(lang)),
          );
          expect(tester.takeException(), isNull);
          await _unit(tester, 'ft, in');
          expect(tester.takeException(), isNull);
          expect(_feet, findsOneWidget);
        });
      }
    }
  });

  group('weight', () {
    Future<(GlobalKey<FormState>, List<num?>)> pump(
      WidgetTester tester, {
      num? initial,
      FFLocale? locale,
      double text = 1,
    }) async {
      final form = GlobalKey<FormState>();
      final sent = <num?>[];
      await tester.pumpWidget(
        _app(
          locale: locale,
          text: text,
          Scaffold(
            body: SingleChildScrollView(
              child: Form(
                key: form,
                child: FFWeightField(
                  label: 'Weight',
                  initialKg: initial,
                  onChanged: sent.add,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return (form, sent);
    }

    test('every whole pound comes back the same', () {
      expect(kgFromPounds(165), 74.8);
      expect(poundsFromKg(74), 163);
      for (var lbs = 56; lbs <= 661; lbs++) {
        expect(poundsFromKg(kgFromPounds(lbs)), lbs);
      }
    });

    testWidgets('165 lbs is reported as 74.8 kg', (tester) async {
      final (form, sent) = await pump(tester);
      await _tapUnit(tester, 'weight-unit', 'lbs');
      await tester.enterText(_weight, '165');
      await tester.pump();
      expect(sent.last, 74.8);
      expect(find.text('= 74.8 kg'), findsOneWidget);
      expect(form.currentState!.validate(), isTrue);
    });

    testWidgets('switching the unit alone never changes the weight', (
      tester,
    ) async {
      final (_, sent) = await pump(tester, initial: 74.5);
      expect(_textIn(tester, _weight), '74.5');
      await _tapUnit(tester, 'weight-unit', 'lbs');
      expect(_textIn(tester, _weight), '164');
      await _tapUnit(tester, 'weight-unit', 'kg');
      expect(_textIn(tester, _weight), '74.5');
      expect(sent, isEmpty);
    });

    testWidgets('empty is fine; a weight that cannot be right is said', (
      tester,
    ) async {
      final (form, sent) = await pump(tester, initial: 70);
      await tester.enterText(_weight, '');
      await tester.pump();
      expect(sent.last, isNull);
      expect(form.currentState!.validate(), isTrue);
      await tester.enterText(_weight, '7');
      await tester.pump();
      expect(sent.last, isNull);
      expect(form.currentState!.validate(), isFalse);
      expect(find.text('Enter a weight from 25 to 300 kg.'), findsOneWidget);
      await _tapUnit(tester, 'weight-unit', 'lbs');
      for (final edge in ['56', '661']) {
        await tester.enterText(_weight, edge);
        await tester.pump();
        expect(form.currentState!.validate(), isTrue, reason: edge);
      }
      await tester.enterText(_weight, '20');
      await tester.pump();
      expect(form.currentState!.validate(), isFalse);
      expect(find.text('Enter a weight from 56 to 661 lbs.'), findsOneWidget);
    });

    testWidgets('a stored weight out of range does not block saving', (
      tester,
    ) async {
      final (form, _) = await pump(tester, initial: 7);
      expect(form.currentState!.validate(), isTrue);
    });

    testWidgets('its unit is remembered apart from the height unit', (
      tester,
    ) async {
      await pump(tester);
      await _tapUnit(tester, 'weight-unit', 'lbs');
      await tester.pumpWidget(const SizedBox());
      await pump(tester, initial: 74.8);
      expect(_textIn(tester, _weight), '165');
      await tester.pumpWidget(const SizedBox());
      await _pumpField(tester, initial: 180);
      expect(_textIn(tester, _cm), '180');
    });

    for (final lang in ['en', 'sw']) {
      testWidgets('fits a 360 wide phone at 2x text ($lang)', (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pump(
          tester,
          initial: 74,
          text: 2,
          locale: FFLocale()..set(Locale(lang)),
        );
        await _tapUnit(tester, 'weight-unit', 'lbs');
        expect(tester.takeException(), isNull);
        expect(_textIn(tester, _weight), '163');
      });
    }
  });

  testWidgets('sign-up: height in feet and inches is sent as centimetres', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final loc = FFLocale();
    await tester.pumpWidget(_app(const MemberOnboardingPage(), locale: loc));
    await tester.pump();
    await tester.tap(find.text(loc.t('onboarding.goal_lose_weight')));
    await tester.pump();
    await tester.tap(find.text(loc.t('onboarding.next')));
    await tester.pumpAndSettle();
    expect(find.text('Height (optional)'), findsOneWidget);
    expect(find.text('Weight (optional)'), findsOneWidget);
    expect(find.byKey(const Key('onboarding-body-why')), findsOneWidget);
    await _unit(tester, 'ft, in');
    await tester.enterText(_feet, '5');
    await tester.enterText(_inches, '6');
    await tester.pump();
    expect(find.text('5\'6" = 168 cm'), findsOneWidget);
  });

  test('sign-up sends the height and weight it holds, or null', () async {
    final api = _FakeApi();
    final controller = MemberOnboardingController(
      api: api,
      auth: AuthState(api),
      locale: FFLocale(),
    );
    addTearDown(controller.dispose);
    await controller.submit(onSuccess: () {}, onError: (_) {});
    controller.heightCm = 180;
    controller.weightKg = 74.8;
    await controller.submit(onSuccess: () {}, onError: (_) {});
    expect(api.profiles.map((p) => p['heightCm']), [null, 180]);
    expect(api.profiles.map((p) => p['weightKg']), [null, 74.8]);
  });

  group('Edit profile', () {
    Future<_FakeApi> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = _FakeApi();
      await tester.pumpWidget(
        _app(
          api: api,
          MemberEditProfilePage(
            me: MemberMeResponse.fromJson({
              'user': {
                'id': 'u1',
                'displayName': 'Amina Said',
                'memberProfile': {'heightCm': 181, 'weightKg': 70},
              },
            }),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return api;
    }

    Future<void> save(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('edit-profile-save')));
      await tester.pumpAndSettle();
    }

    testWidgets('only looking in feet keeps the stored height', (tester) async {
      final api = await pump(tester);
      await _unit(tester, 'ft, in');
      await save(tester);
      expect(api.profiles.single['heightCm'], 181);
      expect(api.profiles.single['weightKg'], 70);
    });

    testWidgets('changed in feet and inches, saved in centimetres', (
      tester,
    ) async {
      final api = await pump(tester);
      await _unit(tester, 'ft, in');
      await tester.enterText(_feet, '4');
      await tester.enterText(_inches, '8');
      await tester.pump();
      await save(tester);
      expect(api.profiles.single['heightCm'], 142);
    });

    testWidgets('weight: only looking keeps it, a change is saved in kg', (
      tester,
    ) async {
      final api = await pump(tester);
      await _tapUnit(tester, 'weight-unit', 'lbs');
      expect(_textIn(tester, _weight), '154');
      await save(tester);
      expect(api.profiles.single['weightKg'], 70);
      await tester.pumpWidget(const SizedBox());
      final again = await pump(tester);
      await tester.enterText(_weight, '165');
      await tester.pump();
      await save(tester);
      expect(again.profiles.single['weightKg'], 74.8);
    });
  });

  test('the new lines exist in English and Swahili', () {
    for (final key in [
      'onboarding.heightOptional',
      'onboarding.weightOptional',
      'onboarding.bodyWhy',
      'height.unit',
      'height.cmProblem',
      'height.feetProblem',
      'height.feetMissing',
      'height.inchesProblem',
      'weight.unit',
      'weight.kilograms',
      'weight.problem',
    ]) {
      final loc = FFLocale();
      final en = loc.t(key);
      loc.set(const Locale('sw'));
      expect(en, isNot(key));
      expect(loc.t(key), isNot(anyOf(key, en)));
    }
  });
}
