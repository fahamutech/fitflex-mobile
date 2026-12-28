import 'dart:convert';

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/shared/acquisition_source_prompt.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/components/ff_button.dart';
import 'package:fitflexmobile/shared/components/ff_filter_chip.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Person extends Fake implements AuthState {
  _Person(this.type);
  final String type;

  @override
  bool get isSignedIn => true;
  @override
  String get role => type;
  @override
  Map<String, dynamic> get user => {'id': '42', 'userType': type};
}

/// Answers the two acquisition calls. [isSet] null: the backend flag is off.
/// The first [failSaves] saves fail as a dropped connection does; with
/// [alreadySet] a save is answered "already set" (answered elsewhere since).
class _Api extends ApiClient {
  _Api({this.isSet, this.failSaves = 0, this.alreadySet = false})
    : super(baseUrl: 'http://localhost:0');

  final bool? isSet;
  int failSaves;
  final bool alreadySet;
  int asked = 0;

  /// Every save that was sent, and the ones the server took.
  int posts = 0;
  final saved = <AcquisitionAnswer>[];

  @override
  Future<Map<String, dynamic>> myAcquisitionSource() async {
    asked++;
    final answered = isSet;
    if (answered == null) {
      throw ApiException(404, {'error': 'feature_disabled'});
    }
    return {'set': answered};
  }

  @override
  Future<Map<String, dynamic>> saveAcquisitionSource({
    required String heardVia,
    String? ref,
  }) async {
    posts++;
    if (failSaves > 0) {
      failSaves--;
      throw http.ClientException('Connection closed');
    }
    if (alreadySet) return {'saved': false, 'reason': 'already_set'};
    saved.add((heardVia: heardVia, ref: ref));
    return {'saved': true};
  }
}

const _form = Key('acquisition-source-form');
const _error = Key('acquisition-error');
const _askedKey = 'ff.acquisition.asked.42';

/// Whether this device remembers having asked account 42.
Future<bool> _markedAsked() async =>
    (await SharedPreferences.getInstance()).getBool(_askedKey) == true;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    debugAcquisitionSourcePromptOverride = true;
  });
  tearDown(() => debugAcquisitionSourcePromptOverride = null);

  Future<void> arrive(
    WidgetTester tester,
    _Api api, {
    String type = 'member',
    FFLocale? locale,
  }) async {
    await tester.pumpWidget(
      AppScope(
        api: api,
        auth: _Person(type),
        child: FFLocaleScope(
          notifier: locale ?? FFLocale(),
          child: const MaterialApp(
            home: AcquisitionSourceArrival(child: Scaffold()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final target = find.byKey(Key(key));
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
    await tester.pump();
  }

  /// Leaves the home and comes back to it.
  Future<void> arriveAgain(
    WidgetTester tester,
    _Api api, {
    FFLocale? locale,
  }) async {
    await tester.pumpWidget(const SizedBox());
    await arrive(tester, api, locale: locale);
  }

  testWidgets('flag off: nothing is asked or shown', (tester) async {
    debugAcquisitionSourcePromptOverride = false;
    final api = _Api(isSet: false);
    await arrive(tester, api);
    expect(api.asked, 0);
    expect(find.byKey(_form), findsNothing);
  });

  testWidgets('not answered yet: choosing an option and Send saves it once', (
    tester,
  ) async {
    final api = _Api(isSet: false);
    await arrive(tester, api);
    expect(find.text('How did you hear about FitFlex?'), findsOneWidget);
    expect(
      find.text(FFLocale.textOf('en', 'acquisition.body')!),
      findsOneWidget,
    );
    // Send waits for a choice.
    expect(
      tester
          .widget<FFButton>(find.byKey(const Key('acquisition-send')))
          .onPressed,
      isNull,
    );
    await tap(tester, 'acquisition-via-gym');
    await tester.enterText(
      find.byKey(const Key('acquisition-code')),
      '  Kili-Gym.01 ',
    );
    await tester.pumpAndSettle();
    expect(
      find.text(FFLocale.textOf('en', 'acquisition.codeHint')!),
      findsNothing,
    );
    expect(await _markedAsked(), isFalse);
    await tap(tester, 'acquisition-send');
    expect(find.byKey(_form), findsNothing);
    expect(api.saved, [(heardVia: 'gym', ref: 'kili-gym.01')]);
    expect(api.posts, 1);
    expect(await _markedAsked(), isTrue);

    // Never again on this device: not even the question to the server.
    await arriveAgain(tester, api);
    expect(api.asked, 1);
    expect(find.byKey(_form), findsNothing);
  });

  testWidgets('a code that is not valid is hinted at and left out', (
    tester,
  ) async {
    final api = _Api(isSet: false);
    await arrive(tester, api);
    await tap(tester, 'acquisition-via-friend');
    await tester.enterText(
      find.byKey(const Key('acquisition-code')),
      'not a code!',
    );
    await tester.pumpAndSettle();
    expect(
      find.text(FFLocale.textOf('en', 'acquisition.codeHint')!),
      findsOneWidget,
    );
    await tap(tester, 'acquisition-send');
    expect(api.saved, [(heardVia: 'friend', ref: null)]);
  });

  testWidgets('Skip saves nothing and is not asked again, in Swahili', (
    tester,
  ) async {
    final api = _Api(isSet: false);
    final locale = FFLocale()..set(const Locale('sw'));
    await arrive(tester, api, locale: locale);
    expect(find.text('Ulisikiaje kuhusu FitFlex?'), findsOneWidget);
    expect(find.text('Gym yangu'), findsOneWidget);
    await tap(tester, 'acquisition-skip');
    expect(find.byKey(_form), findsNothing);
    expect(api.posts, 0);
    expect(api.saved, isEmpty);
    expect(await _markedAsked(), isTrue);

    await arriveAgain(tester, api, locale: locale);
    expect(api.asked, 1);
    expect(find.byKey(_form), findsNothing);
  });

  testWidgets(
    'a save that fails keeps the sheet and the answer; a retry that works '
    'is remembered',
    (tester) async {
      final api = _Api(isSet: false, failSaves: 1);
      await arrive(tester, api);
      await tap(tester, 'acquisition-via-gym');
      await tester.enterText(
        find.byKey(const Key('acquisition-code')),
        'Kili-Gym.01',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_error), findsNothing);

      await tap(tester, 'acquisition-send');
      expect(api.posts, 1);
      expect(api.saved, isEmpty);
      // Still open, says so, and nothing they picked is lost.
      expect(find.byKey(_form), findsOneWidget);
      expect(
        find.text(FFLocale.textOf('en', 'acquisition.saveFailed')!),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FFFilterChip>(find.byKey(const Key('acquisition-via-gym')))
            .selected,
        isTrue,
      );
      expect(find.text('Kili-Gym.01'), findsOneWidget);
      expect(await _markedAsked(), isFalse);

      await tap(tester, 'acquisition-send');
      expect(api.posts, 2);
      expect(api.saved, [(heardVia: 'gym', ref: 'kili-gym.01')]);
      expect(find.byKey(_form), findsNothing);
      expect(await _markedAsked(), isTrue);

      await arriveAgain(tester, api);
      expect(api.asked, 1);
      expect(find.byKey(_form), findsNothing);
    },
  );

  testWidgets('after a failed save Skip still closes it, in Swahili', (
    tester,
  ) async {
    final api = _Api(isSet: false, failSaves: 1);
    final locale = FFLocale()..set(const Locale('sw'));
    await arrive(tester, api, locale: locale);
    await tap(tester, 'acquisition-via-friend');
    await tap(tester, 'acquisition-send');
    expect(find.byKey(_form), findsOneWidget);
    expect(
      find.text(FFLocale.textOf('sw', 'acquisition.saveFailed')!),
      findsOneWidget,
    );
    expect(await _markedAsked(), isFalse);

    // Their choice to leave it: no second save, and not asked again.
    await tap(tester, 'acquisition-skip');
    expect(find.byKey(_form), findsNothing);
    expect(api.posts, 1);
    expect(api.saved, isEmpty);
    expect(await _markedAsked(), isTrue);
  });

  testWidgets('answered elsewhere meanwhile: "already set" counts as saved', (
    tester,
  ) async {
    final api = _Api(isSet: false, alreadySet: true);
    await arrive(tester, api);
    await tap(tester, 'acquisition-via-event');
    await tap(tester, 'acquisition-send');
    expect(api.posts, 1);
    expect(find.byKey(_form), findsNothing);
    expect(find.byKey(_error), findsNothing);
    expect(await _markedAsked(), isTrue);
  });

  testWidgets('backend flag off (404): nothing shown, nothing remembered', (
    tester,
  ) async {
    final api = _Api();
    await arrive(tester, api);
    expect(api.asked, 1);
    expect(find.byKey(_form), findsNothing);
    expect(api.saved, isEmpty);
    expect(await _markedAsked(), isFalse);

    // Not marked as asked: the next visit checks again.
    await arriveAgain(tester, api);
    expect(api.asked, 2);
    expect(find.byKey(_form), findsNothing);
  });

  testWidgets('already answered: nothing shown', (tester) async {
    final api = _Api(isSet: true);
    await arrive(tester, api);
    expect(find.byKey(_form), findsNothing);
    expect(api.saved, isEmpty);

    await arriveAgain(tester, api);
    expect(api.asked, 1);
  });

  testWidgets('only members are asked', (tester) async {
    final api = _Api(isSet: false);
    await arrive(tester, api, type: 'trainer');
    expect(api.asked, 0);
    expect(find.byKey(_form), findsNothing);
  });

  test('invite codes are trimmed and lower-cased, or dropped', () {
    expect(normaliseInviteCode(' Kili-Gym.01 '), 'kili-gym.01');
    expect(normaliseInviteCode('a'), 'a');
    expect(normaliseInviteCode(''), isNull);
    expect(normaliseInviteCode('   '), isNull);
    expect(normaliseInviteCode('-abc'), isNull);
    expect(normaliseInviteCode('has space'), isNull);
    expect(normaliseInviteCode('a' * 64), 'a' * 64);
    expect(normaliseInviteCode('a' * 65), isNull);
  });

  test('every option has a label in both languages', () {
    for (final lang in ['en', 'sw']) {
      expect(FFLocale.textOf(lang, 'acquisition.saveFailed'), isNotNull);
      for (final value in kAcquisitionHeardVia) {
        expect(
          FFLocale.textOf(lang, 'acquisition.via.$value'),
          isNotNull,
          reason: '$lang $value',
        );
      }
    }
  });

  test('the requests match the backend contract', () async {
    final sent = <String>[];
    await http.runWithClient(
      () async {
        final api = ApiClient(baseUrl: 'http://localhost:0');
        expect(await api.myAcquisitionSource(), {'set': false});
        await api.saveAcquisitionSource(heardVia: 'gym', ref: 'kili-gym.01');
        await api.saveAcquisitionSource(heardVia: 'other');
      },
      () => MockClient((req) async {
        sent.add('${req.method} ${req.url.path} ${req.body}');
        return http.Response(
          req.method == 'GET' ? '{"set":false}' : '{"saved":true}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    expect(sent, hasLength(3));
    expect(sent[0], startsWith('GET /me/acquisition-source'));
    expect(sent[1], startsWith('POST /me/acquisition-source '));
    expect(jsonDecode(sent[1].split(' ').skip(2).join(' ')), {
      'method': 'self_reported',
      'heardVia': 'gym',
      'ref': 'kili-gym.01',
    });
    expect(jsonDecode(sent[2].split(' ').skip(2).join(' ')), {
      'method': 'self_reported',
      'heardVia': 'other',
    });
  });
}
