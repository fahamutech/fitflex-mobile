import 'dart:convert';
import 'dart:io';

import 'package:fitflexmobile/shared/app_update/app_update.dart';
import 'package:fitflexmobile/shared/app_update/app_update_notice.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Client _answers(Object body, {int status = 200}) =>
    MockClient((_) async => http.Response(jsonEncode(body), status));

PackageInfo _installed({String version = '1.0.5', String build = '280'}) =>
    PackageInfo(
      appName: 'FitFlex',
      packageName: 'com.fitflexafrica.mobile',
      version: version,
      buildNumber: build,
    );

class _Source extends AppUpdateSource {
  AppUpdate? next = AppUpdate(
    id: 'testers-281',
    version: '1.0.5 (281)',
    page: Uri.parse('https://example.com'),
  );
  bool starts = true;
  Object? fails;
  int asked = 0;
  int started = 0;

  @override
  String get hint => 'update.hint.testers';

  @override
  String nameOf(PackageInfo i) => '${i.version} (${i.buildNumber})';

  @override
  Future<AppUpdate?> newerThan(PackageInfo installed) async {
    asked++;
    if (fails != null) throw fails!;
    return next;
  }

  @override
  Future<bool> start(AppUpdate update) async {
    started++;
    return starts;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'FitFlex',
      packageName: 'com.fitflexafrica.mobile',
      version: '1.0.5',
      buildNumber: '280',
      buildSignature: '',
    );
  });

  test('version names are compared number by number', () {
    expect(isNewerVersion('1.0.10', '1.0.9'), isTrue);
    expect(isNewerVersion('1.1', '1.0.9'), isTrue);
    expect(isNewerVersion('1.0.5', '1.0.5'), isFalse);
    expect(isNewerVersion('1.0', '1.0.0'), isFalse);
    expect(isNewerVersion('1.0.4', '1.0.5'), isFalse);
  });

  group('testers', () {
    Future<AppUpdate?> check(Object body, {String build = '280'}) =>
        TestersUpdateSource(_answers(body)).newerThan(_installed(build: build));
    const newest = {'build': 281, 'version': '1.0.5', 'release': '7fencer8'};

    test('a newer build opens its own page in Firebase', () async {
      final update = (await check(newest))!;
      expect(update.version, '1.0.5 (281)');
      expect(
        update.page.toString(),
        'https://appdistribution.firebase.google.com/testerapps/'
        '1:318978253903:android:be3d05f90368b60545f63a/releases/7fencer8',
      );
    });

    test('the same build or an older one is not an update', () async {
      expect(await check(newest, build: '281'), isNull);
      expect(await check(newest, build: '282'), isNull);
    });

    test('the list can send nobody anywhere else', () async {
      for (final release in ['../../evil', 'a?b=c', '//evil.com', '']) {
        expect(await check({...newest, 'release': release}), isNull);
      }
    });
  });

  group('App Store', () {
    Future<AppUpdate?> check(List<Object> results) => AppStoreUpdateSource(
      _answers({'resultCount': results.length, 'results': results}),
    ).newerThan(_installed());

    test('a higher version in the store', () async {
      final update = (await check([
        {'version': '1.0.6'},
      ]))!;
      expect(update.version, '1.0.6');
      expect(AppStoreUpdateSource(_answers({})).nameOf(_installed()), '1.0.5');
      expect('${update.page}', 'https://apps.apple.com/app/id6828055385');
    });

    test('the same version, or not in the store yet', () async {
      expect(
        await check([
          {'version': '1.0.5'},
        ]),
        isNull,
      );
      expect(await check([]), isNull);
    });
  });

  group('Google Play', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('fitflex/play_updates');
    void answer(Object? Function(MethodCall) f) =>
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async => f(call));
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('Play says whether there is a newer build, and updates it', () async {
      final calls = <String>[];
      answer((call) {
        calls.add(call.method);
        return call.method == 'newerBuild' ? 1009 : true;
      });
      const play = PlayUpdateSource();
      final update = (await play.newerThan(_installed()))!;
      expect(update.id, 'play-1009');
      expect(
        '${update.page}',
        'https://play.google.com/store/apps/details?id=com.fitflexafrica.mobile',
      );
      expect(await play.start(update), isTrue);
      expect(calls, ['newerBuild', 'start']);
    });

    test('nothing newer', () async {
      answer((_) => null);
      expect(await const PlayUpdateSource().newerThan(_installed()), isNull);
    });
  });

  group('when to speak', () {
    test('asks at most once an hour, and a build is quiet for a day', () async {
      var now = DateTime(2027, 1, 1, 9);
      final source = _Source();
      final updates = AppUpdates(source, clock: () => now);
      final first = (await updates.due())!;
      expect((await updates.due())!.id, first.id);
      expect(source.asked, 1);

      await updates.offered(first);
      expect(await updates.due(), isNull);
      now = now.add(const Duration(hours: 23));
      expect(await updates.due(), isNull);
      expect(source.asked, 2);

      // A build that came out meanwhile is not held back by the older one.
      source.next = AppUpdate(id: 'testers-282', page: first.page);
      now = now.add(const Duration(minutes: 59));
      expect(await updates.due(), isNull);
      now = now.add(const Duration(minutes: 1));
      expect((await updates.due())!.id, 'testers-282');
    });

    test('the same build is offered again the next day', () async {
      var now = DateTime(2027, 1, 1, 9);
      final updates = AppUpdates(_Source(), clock: () => now);
      await updates.offered((await updates.due())!);
      now = now.add(const Duration(hours: 24));
      expect(await updates.due(), isNotNull);
    });

    test('no answer, no notice', () async {
      final source = _Source()..fails = const SocketException('offline');
      final updates = AppUpdates(source);
      expect(await updates.due(), isNull);
      // Back online: no need to wait for the hour.
      source.fails = null;
      expect(await updates.due(), isNotNull);
      final gone = TestersUpdateSource(_answers({}, status: 404));
      expect(await AppUpdates(gone).due(), isNull);
      final odd = TestersUpdateSource(_answers({'build': 'x'}));
      expect(await AppUpdates(odd).due(), isNull);
    });

    test('a build that names no source never looks', () {
      expect(kAppUpdates, isEmpty);
      expect(AppUpdates.instance, isNull);
    });
  });

  group('the notice', () {
    final nav = GlobalKey<NavigatorState>();
    Future<void> arrive(
      WidgetTester tester,
      AppUpdates updates, {
      String lang = 'en',
    }) async {
      await tester.pumpWidget(
        FFLocaleScope(
          notifier: FFLocale()..set(Locale(lang)),
          child: MaterialApp(
            navigatorKey: nav,
            // Home sits in a shell with a navigator of its own.
            home: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => AppUpdateArrival(
                  updates: updates,
                  child: const Scaffold(body: Text('home')),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final sheet = find.byKey(const Key('app-update'));

    testWidgets('Later closes it, and Home stays quiet', (tester) async {
      final source = _Source();
      final updates = AppUpdates(source);
      await arrive(tester, updates);
      expect(find.text('A new version is ready'), findsOneWidget);
      expect(
        find.text('FitFlex 1.0.5 (281) is out. You have 1.0.5 (280).'),
        findsOneWidget,
      );
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(source.started, 0);

      await tester.pumpWidget(const SizedBox());
      await arrive(tester, updates);
      expect(sheet, findsNothing);
    });

    testWidgets('Update now starts it, in Swahili', (tester) async {
      final source = _Source();
      await arrive(tester, AppUpdates(source), lang: 'sw');
      expect(find.text('Kuna update mpya'), findsOneWidget);
      expect(
        find.text('FitFlex 1.0.5 (281) imetoka. Wewe una 1.0.5 (280).'),
        findsOneWidget,
      );
      await tester.tap(find.text('Update sasa'));
      await tester.pumpAndSettle();
      expect(source.started, 1);
      expect(sheet, findsNothing);
    });

    testWidgets('says so when the update page does not open', (tester) async {
      final source = _Source()..starts = false;
      await arrive(tester, AppUpdates(source));
      await tester.tap(find.byKey(const Key('app-update-now')));
      await tester.pumpAndSettle();
      expect(
        find.text("The update page didn't open. Please try again."),
        findsOneWidget,
      );
      source.starts = true;
      await tester.tap(find.byKey(const Key('app-update-now')));
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
    });

    testWidgets('never opens over another page; waits for the next time', (
      tester,
    ) async {
      final source = _Source()..next = null;
      var now = DateTime(2027, 1, 1, 9);
      final updates = AppUpdates(source, clock: () => now);
      await arrive(tester, updates);
      nav.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Scaffold()),
      );
      await tester.pumpAndSettle();

      Future<void> comeBack() async {
        now = now.add(const Duration(hours: 1));
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
      }

      source.next = _Source().next;
      await comeBack();
      expect(sheet, findsNothing);

      nav.currentState!.pop();
      await tester.pumpAndSettle();
      await comeBack();
      expect(sheet, findsOneWidget);
    });

    testWidgets('fits a small phone with large text, in both languages', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      for (final lang in ['en', 'sw']) {
        SharedPreferences.setMockInitialValues({});
        await arrive(tester, AppUpdates(_Source()), lang: lang);
        expect(tester.takeException(), isNull);
        expect(sheet, findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    test('every text is there in both languages', () {
      for (final lang in ['en', 'sw']) {
        final locale = FFLocale()..set(Locale(lang));
        for (final key in [
          'update.title',
          'update.body',
          'update.bodyVersion',
          'update.hint.testers',
          'update.hint.play',
          'update.hint.appStore',
          'update.now',
          'update.later',
          'update.failed',
        ]) {
          expect(locale.t(key), isNot(key), reason: '$lang $key');
          expect(locale.t(key), isNot(contains('[')), reason: '$lang $key');
        }
      }
    });
  });

  group('release workflows', () {
    String read(String name) =>
        File('.github/workflows/$name').readAsStringSync();

    for (final (name, variable, source) in [
      ('distribute-android.yml', 'TESTERS_APP_UPDATES', 'testers'),
      ('release-play-store.yml', 'PLAY_APP_UPDATES', 'play'),
      ('ios-testflight.yml', 'IOS_APP_UPDATES', 'app_store'),
    ]) {
      test('$name names where its updates come from', () {
        final wf = read(name);
        expect(
          wf,
          contains("      APP_UPDATES: \${{ vars.$variable || '$source' }}\n"),
        );
        expect(
          '--dart-define=APP_UPDATES="\$APP_UPDATES"'.allMatches(wf),
          hasLength(1),
        );
      });
    }

    test('other builds have no notice', () {
      for (final name in ['deploy-web.yml', 'build-flutter.yml']) {
        expect(read(name), isNot(contains('APP_UPDATES')), reason: name);
      }
    });

    test('the announce job writes what the app reads', () {
      final wf = read('distribute-android.yml');
      final job = wf.substring(wf.indexOf('\n  announce:'));
      expect(job, contains('needs: distribute'));
      expect(
        job,
        contains('{build: \$build, version: \$version, release: \$release}'),
      );
      final path = TestersUpdateSource.list.pathSegments;
      expect(path[2], 'app-version');
      expect(job, contains('refs/heads/${path[2]}'));
      expect(job, contains('path: "${path[3]}"'));
      // Only this job may write to the repository.
      expect('contents: write'.allMatches(wf), hasLength(1));
    });
  });
}
