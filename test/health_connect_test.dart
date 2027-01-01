import 'dart:io';

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/screens/member/widgets/health_connect_card.dart';
import 'package:fitflexmobile/screens/member/widgets/phone_steps_card.dart';
import 'package:fitflexmobile/shared/activity/activity.dart';
import 'package:fitflexmobile/shared/activity/activity_summary.dart';
import 'package:fitflexmobile/shared/activity/health_connect_flag.dart';
import 'package:fitflexmobile/shared/activity/health_source.dart';
import 'package:fitflexmobile/shared/activity/health_sync.dart';
import 'package:fitflexmobile/shared/activity/phone_step_counter.dart';
import 'package:fitflexmobile/shared/activity/phone_steps.dart';
import 'package:fitflexmobile/shared/activity/providers/health_connect_source.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/design_tokens.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _Source implements HealthSource {
  bool supported = true, access = false, grant = true;
  HealthStatus current = HealthStatus.available;
  List<HealthDay>? dayRows = [];
  List<HealthWorkout>? workoutRows = [];
  int asked = 0, settings = 0;
  DateTime? from;

  @override
  bool get isSupported => supported;
  @override
  Future<HealthStatus> status() async => current;
  @override
  Future<bool> hasAccess() async => access;
  @override
  Future<bool> requestAccess() async {
    asked += 1;
    return access = grant;
  }

  @override
  Future<void> openSettings() async => settings += 1;
  @override
  Future<List<HealthDay>?> days(DateTime from) async {
    this.from = from;
    return dayRows;
  }

  @override
  Future<List<HealthWorkout>?> workouts(DateTime from) async => workoutRows;
}

class _Store implements StepStore {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

class _Api extends ApiClient {
  final sent = <List<Map<String, dynamic>>>[];
  bool offline = false;
  @override
  Future<Map<String, dynamic>> syncDeviceActivities(
    List<Map<String, dynamic>> records,
  ) async {
    if (offline) throw Exception('offline');
    sent.add(records);
    return {'created': records.length};
  }
}

class _Counter implements PhoneStepCounter {
  @override
  bool get isSupported => true;
  @override
  Future<bool> hasPermission() async => false;
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<bool> isPermanentlyDenied() async => false;
  @override
  Future<void> openSettings() async {}
  @override
  Future<int?> readSinceBoot() async => null;
}

DateTime at(int h, [int m = 0, int day = 24]) => DateTime(2026, 9, day, h, m);

HealthWorkout _w(
  String id, {
  DateTime? start,
  double minutes = 30,
  double? km = 5,
  String app = 'com.garmin.android.apps.connectmobile',
  ActivityType type = ActivityType.running,
}) => (
  id: id,
  type: type,
  start: start ?? at(6),
  minutes: minutes,
  distanceKm: km,
  app: app,
);

HealthDay _d(int day, int? steps, [double? km]) =>
    (day: DateTime(2026, 9, day), steps: steps, distanceKm: km);

FFLocale _locale(String lang) {
  return FFLocale()..set(Locale(lang));
}

void main() {
  group('healthRecords', () {
    test('a day, and a workout whose distance counts once', () {
      final r = healthRecords(days: [_d(24, 9000, 8.2)], workouts: [_w('run')]);
      expect(r, [
        {
          'devicePlatform': 'health_connect',
          'externalId': 'steps:2026-09-24',
          'type': 'walking',
          'startedAt': DateTime(2026, 9, 24).toUtc().toIso8601String(),
          'steps': 9000,
          'distanceKm': 3.2,
        },
        {
          'devicePlatform': 'health_connect',
          'externalId': 'run',
          'type': 'running',
          'startedAt': at(6).toUtc().toIso8601String(),
          'durationMinutes': 30,
          'distanceKm': 5.0,
          'deviceName': 'Garmin',
        },
      ]);
    });

    test('nothing is filled in, and nothing the server would refuse', () {
      final r = healthRecords(
        days: [_d(22, null), _d(23, 0), _d(24, 150000)],
        workouts: [
          _w('blip', minutes: 0.4),
          _w('forgotten', minutes: 3000),
          _w('gym', km: null, app: 'com.unknown', start: at(18)),
        ],
      );
      expect(r.map((x) => x['externalId']), ['steps:2026-09-24', 'gym']);
      expect(r.first['steps'], 100000);
      expect(r.first.containsKey('distanceKm'), isFalse);
      expect(r.last.containsKey('distanceKm'), isFalse);
      expect(r.last.containsKey('deviceName'), isFalse);
    });

    test('a day never goes below zero km', () {
      final r = healthRecords(days: [_d(24, 100, 4)], workouts: [_w('run')]);
      expect(r.first['distanceKm'], 0);
    });
  });

  group('the same workout from two apps', () {
    final garmin = _w('g', minutes: 30);
    final strava = _w('s', start: at(6, 1), minutes: 31, app: 'com.strava');

    test('is kept once: the one the server has, otherwise the longer', () {
      expect(withoutCopies([garmin, strava]).map((w) => w.id), ['s']);
      expect(withoutCopies([garmin, strava], sent: {'g'}).map((w) => w.id), [
        'g',
      ]);
    });

    test('two workouts stay two', () {
      final later = _w('later', start: at(6, 25), app: 'com.strava');
      expect(withoutCopies([garmin, later]), hasLength(2));
      // One app's own overlapping sessions are its business.
      final own = _w('own', start: at(6, 1));
      expect(withoutCopies([garmin, own]), hasLength(2));
    });
  });

  group('HealthSync', () {
    late _Source source;
    late _Store store;
    late _Api api;
    late DateTime now;
    HealthSync make() =>
        HealthSync(source: source, store: store, now: () => now);

    setUp(() {
      source = _Source();
      store = _Store();
      api = _Api();
      now = at(12);
    });

    test(
      'off until turned on; starts from that day; keeps across restarts',
      () async {
        final h = make();
        await h.load();
        expect((h.supported, h.enabled), (true, false));
        source.dayRows = [_d(24, 5000)];
        expect(await h.sync(api), isFalse);
        expect(source.asked, 0);

        expect(await h.enable(), isTrue);
        expect(source.asked, 1);
        expect(await h.sync(api), isTrue);
        expect(source.from, DateTime(2026, 9, 24));
        expect(api.sent.single.single['steps'], 5000);

        now = at(12, 0, 30);
        final again = make();
        await again.load();
        expect(again.enabled, isTrue);
        await again.sync(api);
        expect(source.from, DateTime(2026, 9, 24), reason: 'within the week');
        now = DateTime(2026, 10, 9, 12);
        await again.sync(api);
        expect(source.from, DateTime(2026, 10, 3), reason: 'the last 7 days');
      },
    );

    test('only changes are sent, paced, and retried after a failure', () async {
      final h = make();
      await h.load();
      await h.enable();
      source
        ..dayRows = [_d(24, 5000)]
        ..workoutRows = [_w('run')];
      api.offline = true;
      expect(await h.sync(api), isFalse);
      api.offline = false;
      expect(await h.sync(api, force: true), isTrue);
      expect(api.sent.single, hasLength(2));

      source.dayRows = [_d(24, 6000)];
      now = at(12, 2);
      expect(await h.sync(api), isFalse, reason: 'read 2 minutes ago');
      now = at(12, 6);
      expect(await h.sync(api), isTrue);
      expect(api.sent.last.single['steps'], 6000);
      now = at(12, 12);
      expect(await h.sync(api), isFalse, reason: 'nothing new');
    });

    test('a big first pass goes in batches the server takes', () async {
      final h = make();
      await h.load();
      await h.enable();
      source.workoutRows = [
        for (var i = 0; i < 70; i++)
          _w('w$i', start: at(0).add(Duration(minutes: 5 * i)), minutes: 5),
      ];
      await h.sync(api);
      expect(api.sent.map((b) => b.length), [50, 20]);
    });

    test('a failed reading sends nothing', () async {
      final h = make();
      await h.load();
      await h.enable();
      source
        ..dayRows = [_d(24, 5000, 8)]
        ..workoutRows = null;
      expect(await h.sync(api), isFalse);
      expect(api.sent, isEmpty);
    });

    test('access withdrawn in Health Connect turns it off', () async {
      final h = make();
      await h.load();
      await h.enable();
      source.access = false;
      expect(await h.sync(api), isFalse);
      expect(h.enabled, isFalse);
      final again = make();
      await again.load();
      expect(again.enabled, isFalse);
    });

    test('refused, needs an update, not on this phone', () async {
      source.grant = false;
      final h = make();
      await h.load();
      expect(await h.enable(), isFalse);
      expect((h.enabled, h.refused), (false, true));

      source.current = HealthStatus.needsUpdate;
      final old = make();
      await old.load();
      expect((old.supported, old.needsUpdate), (true, true));
      expect(await old.enable(), isFalse);
      expect(old.refused, isFalse);

      source.current = HealthStatus.unavailable;
      final none = make();
      await none.load();
      expect(none.supported, isFalse);
    });

    test('signing out stops it and forgets what was sent', () async {
      final h = make();
      await h.load();
      await h.enable();
      source.dayRows = [_d(24, 5000)];
      await h.sync(api);
      await h.forget();
      expect(h.enabled, isFalse);
      await h.enable();
      expect(await h.sync(api, force: true), isTrue);
      expect(api.sent, hasLength(2), reason: 'the next person\'s own record');
    });
  });

  group('one record a day', () {
    Activity day(DevicePlatform p, int steps) => Activity(
      id: 'a',
      userId: 'u',
      type: ActivityType.walking,
      source: ActivitySource.device,
      startedAt: DateTime(2026, 9, 24),
      steps: steps,
      devicePlatform: p,
      externalId: 'steps:2026-09-24',
    );

    test(
      'the phone\'s count laid over a watch\'s day is never added to it',
      () {
        final rows = [day(DevicePlatform.healthConnect, 6000)];
        int shown(int phone) => summarizeDay(
          withPhoneSteps(rows, {'2026-09-24': phone}),
          at(12),
        ).steps;
        expect(shown(4000), 6000);
        expect(shown(7000), 7000);
      },
    );

    test('a watch\'s day total isn\'t a session; its workout is', () {
      final s = summarizeDay([
        day(DevicePlatform.healthConnect, 6000),
        Activity(
          id: 'r',
          userId: 'u',
          type: ActivityType.running,
          source: ActivitySource.device,
          startedAt: at(6),
          durationMinutes: 30,
          devicePlatform: DevicePlatform.healthConnect,
          externalId: 'run',
        ),
      ], at(12));
      expect((s.steps, s.activityCount, s.workoutCount), (6000, 1, 1));
    });
  });

  group('HealthConnectSource', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() {
      debugHealthConnectOverride = null;
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(HealthConnectSource.channel, null);
    });

    test('Android only, and only with the switch on', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(const HealthConnectSource().isSupported, kHealthConnect);
      debugHealthConnectOverride = true;
      expect(const HealthConnectSource().isSupported, isTrue);
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(const HealthConnectSource().isSupported, isFalse);
    });

    test('reads what the Android side sends', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      debugHealthConnectOverride = true;
      messenger.setMockMethodCallHandler(HealthConnectSource.channel, (
        c,
      ) async {
        return switch (c.method) {
          'status' => 'needs_update',
          'days' => [
            {'day': '2026-09-24', 'steps': 5000, 'distanceKm': 3.5},
            {'day': '2026-09-23', 'steps': null, 'distanceKm': null},
          ],
          'workouts' => [
            {
              'id': 'x',
              'type': 'cycling',
              'start': at(6).millisecondsSinceEpoch,
              'minutes': 41.5,
              'distanceKm': null,
              'app': 'com.strava',
            },
          ],
          _ => throw PlatformException(code: 'busy'),
        };
      });
      const s = HealthConnectSource();
      expect(await s.status(), HealthStatus.needsUpdate);
      expect(await s.days(at(0)), [_d(24, 5000, 3.5), _d(23, null)]);
      expect(await s.workouts(at(0)), [
        _w(
          'x',
          type: ActivityType.cycling,
          minutes: 41.5,
          km: null,
          app: 'com.strava',
        ),
      ]);
      expect(await s.hasAccess(), isFalse, reason: 'a failure is a no');
    });
  });

  group('packaging', () {
    String read(String p) => File('android/app/$p').readAsStringSync();

    test('the normal Android manifest asks for no health permission', () {
      for (final set in ['main', 'debug', 'profile']) {
        expect(
          read('src/$set/AndroidManifest.xml'),
          isNot(contains('permission.health')),
        );
      }
    });

    test(
      'with the switch on it asks to read three things, and writes none',
      () {
        final asked = RegExp(r'android\.permission\.health\.(\w+)')
            .allMatches(read('src/healthConnect/AndroidManifest.xml'))
            .map((m) => m.group(1));
        expect(asked, ['READ_STEPS', 'READ_DISTANCE', 'READ_EXERCISE']);
        expect(read('build.gradle.kts'), contains('"HEALTH_CONNECT=true"'));
      },
    );
  });

  group('screens', () {
    late _Source source;
    late HealthSync health;
    setUp(() async {
      source = _Source();
      health = HealthSync(source: source, store: _Store(), now: () => at(12));
      await health.load();
    });

    Future<void> pump(
      WidgetTester tester,
      Widget child, {
      String lang = 'en',
      double scale = 1,
      PhoneSteps? steps,
    }) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = ApiClient();
      await tester.pumpWidget(
        AppScope(
          api: api,
          auth: AuthState(api),
          healthSync: health,
          phoneSteps: steps,
          child: FFLocaleScope(
            notifier: _locale(lang),
            child: MaterialApp(
              theme: buildTheme(),
              locale: Locale(lang),
              supportedLocales: const [Locale('en'), Locale('sw')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: MediaQuery(
                data: MediaQueryData(
                  size: const Size(360, 800),
                  textScaler: TextScaler.linear(scale),
                ),
                child: Scaffold(body: SingleChildScrollView(child: child)),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final lang in ['en', 'sw']) {
      testWidgets('connect, then it says so ($lang, large text)', (t) async {
        await pump(t, const HealthConnectCard(), lang: lang, scale: 1.6);
        expect(t.takeException(), isNull);
        await t.tap(find.byKey(const Key('health-connect-enable')));
        await t.pumpAndSettle();
        expect(source.asked, 1);
        expect(find.byKey(const Key('health-connect-on')), findsOneWidget);
        expect(find.byKey(const Key('health-connect-prompt')), findsNothing);
        expect(find.textContaining('healthConnect.'), findsNothing);
      });
    }

    testWidgets('refused: says how, and opens Health Connect', (t) async {
      source.grant = false;
      await pump(t, const HealthConnectCard());
      await t.tap(find.byKey(const Key('health-connect-enable')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('health-connect-settings')));
      expect(source.settings, 1);
    });

    testWidgets('needs Health Connect first: leads to it, asks nothing', (
      t,
    ) async {
      source.current = HealthStatus.needsUpdate;
      await health.load();
      await pump(t, const HealthConnectCard());
      expect(find.text('Get Health Connect'), findsOneWidget);
      await t.tap(find.byKey(const Key('health-connect-enable')));
      await t.pumpAndSettle();
      expect((source.settings, source.asked), (1, 0));
    });

    testWidgets('hidden where the phone can\'t have it', (t) async {
      source.current = HealthStatus.unavailable;
      await health.load();
      await pump(
        t,
        const Column(children: [HealthConnectCard(), HealthConnectSwitch()]),
      );
      expect(find.byKey(const Key('health-connect-prompt')), findsNothing);
      expect(find.byKey(const Key('health-connect-switch')), findsNothing);
    });

    testWidgets('Privacy switch turns it on and off', (t) async {
      await pump(t, const HealthConnectSwitch());
      await t.tap(find.byKey(const Key('health-connect-switch')));
      await t.pumpAndSettle();
      expect(health.enabled, isTrue);
      await t.tap(find.byKey(const Key('health-connect-switch')));
      await t.pumpAndSettle();
      expect(health.enabled, isFalse);
    });

    testWidgets('a connected watch takes the phone\'s offer away', (t) async {
      final steps = PhoneSteps(counter: _Counter(), store: _Store());
      await steps.load();
      await pump(t, const PhoneStepsCard(), steps: steps);
      expect(find.byKey(const Key('phone-steps-prompt')), findsOneWidget);
      await health.enable();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('phone-steps-prompt')), findsNothing);
    });
  });
}
