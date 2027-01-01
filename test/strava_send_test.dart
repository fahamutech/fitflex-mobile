// Sending a recorded run to the member's own Strava (STRAVA_SEND;
// fitflex-functions docs/strava-send.md).
import 'dart:io';

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/screens/member/widgets/strava_send.dart';
import 'package:fitflexmobile/shared/activity/activity.dart';
import 'package:fitflexmobile/shared/activity/strava_flag.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/design_tokens.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

const _run = 'https://www.strava.com/activities/777';

class _Api extends ApiClient {
  Map<String, dynamic> run = {'connected': false, 'state': 'none'};
  Map<String, dynamic> answer = {'state': 'sent', 'url': _run};
  Object? fail;
  String link = 'https://www.strava.com/oauth/mobile/authorize?client_id=1';
  final calls = <String>[];

  Future<Map<String, dynamic>> _say(String what, Map<String, dynamic> r) async {
    calls.add(what);
    if (fail != null) throw fail!;
    return r;
  }

  @override
  Future<Map<String, dynamic>> runOnStrava(String id) => _say('look $id', run);
  @override
  Future<Map<String, dynamic>> connectStrava({bool web = false}) =>
      _say('connect', {'url': link});
  @override
  Future<Map<String, dynamic>> sendRunToStrava(String id) =>
      _say('send $id', answer);
  @override
  Future<Map<String, dynamic>> stravaStatus() =>
      _say('status', {'connected': run['connected']});
  @override
  Future<Map<String, dynamic>> disconnectStrava() =>
      _say('stop', {'connected': false});
}

Activity _activity({
  ActivitySource source = ActivitySource.fitflex,
  bool hasRoute = true,
}) => Activity(
  id: 'act_1',
  userId: 'u1',
  type: ActivityType.running,
  source: source,
  startedAt: DateTime.utc(2027, 1, 2, 5),
  distanceKm: 5,
  hasRoute: hasRoute,
);

void main() {
  late _Api api;
  late List<String> opened;
  final realOpen = openStravaPage;
  setUp(() {
    api = _Api();
    opened = [];
    debugStravaSendOverride = true;
    openStravaPage = (uri) async {
      opened.add('$uri');
      return true;
    };
  });
  tearDown(() {
    debugStravaSendOverride = null;
    openStravaPage = realOpen;
  });

  Future<void> pump(
    WidgetTester t,
    Widget child, {
    String lang = 'en',
    double scale = 1,
  }) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      AppScope(
        api: api,
        auth: AuthState(api),
        child: FFLocaleScope(
          notifier: FFLocale()..set(Locale(lang)),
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
    await t.pumpAndSettle();
  }

  final tile = find.byKey(const Key('strava-run'));

  test('off by default, and no workflow turns it on', () {
    debugStravaSendOverride = null;
    expect(stravaSendOn, isFalse);
    for (final f in Directory('.github/workflows').listSync()) {
      expect(
        File(f.path).readAsStringSync(),
        isNot(contains('STRAVA_SEND')),
        reason: f.path,
      );
    }
  });

  test('opens nothing but Strava itself', () {
    expect(stravaPage(_run), isNotNull);
    for (final bad in [
      null,
      '',
      'http://www.strava.com/x',
      'https://www.strava.com.example.test/x',
      'https://www.strava.com@example.test/x',
      'javascript:alert(1)',
    ]) {
      expect(stravaPage(bad), isNull, reason: '$bad');
    }
  });

  testWidgets('switch off: nothing shows and nothing is asked', (t) async {
    debugStravaSendOverride = false;
    await pump(
      t,
      Column(
        children: [
          StravaRunTile(activity: _activity()),
          const StravaPrivacyTile(),
        ],
      ),
    );
    expect(tile, findsNothing);
    expect(api.calls, isEmpty);
  });

  testWidgets('off on the server, or not a run FitFlex recorded: hidden', (
    t,
  ) async {
    api.fail = ApiException(404, {'error': 'feature_disabled'});
    await pump(t, StravaRunTile(activity: _activity()));
    expect(tile, findsNothing);
    api
      ..fail = null
      ..calls.clear();
    await pump(
      t,
      Column(
        children: [
          StravaRunTile(
            key: const Key('a'),
            activity: _activity(source: ActivitySource.device),
          ),
          StravaRunTile(
            key: const Key('b'),
            activity: _activity(hasRoute: false),
          ),
        ],
      ),
    );
    expect(tile, findsNothing);
    expect(api.calls, isEmpty);
  });

  for (final lang in ['en', 'sw']) {
    testWidgets('connect, come back, send, open ($lang, large text)', (
      t,
    ) async {
      await pump(
        t,
        StravaRunTile(activity: _activity()),
        lang: lang,
        scale: 1.6,
      );
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(opened, [api.link]);

      api.run = {'connected': true, 'state': 'none'};
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(api.calls, isNot(contains('send act_1')), reason: 'asks first');
      await t.tap(find.byKey(const Key('strava-send-yes')));
      await t.pumpAndSettle();
      expect(api.calls.last, 'send act_1');
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(opened.last, _run);
      expect(find.textContaining('strava.'), findsNothing);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 10));
      await t.pumpAndSettle();
    });
  }

  testWidgets('"Not now" sends nothing', (t) async {
    api.run = {'connected': true, 'state': 'none'};
    await pump(t, StravaRunTile(activity: _activity()));
    await t.tap(tile);
    await t.pumpAndSettle();
    await t.tap(find.text('Not now'));
    await t.pumpAndSettle();
    expect(api.calls, ['look act_1']);
  });

  testWidgets('still being read: a tap looks again and sends nothing', (
    t,
  ) async {
    api.run = {'connected': true, 'state': 'processing'};
    await pump(t, StravaRunTile(activity: _activity()));
    api.run = {'connected': true, 'state': 'sent'};
    await t.tap(tile);
    await t.pumpAndSettle();
    expect(find.text('On your Strava'), findsOneWidget);
    expect(api.calls, ['look act_1', 'look act_1']);
  });

  testWidgets('permission ended in Strava: says so and offers Connect', (
    t,
  ) async {
    api.run = {'connected': true, 'state': 'none'};
    await pump(t, StravaRunTile(activity: _activity()));
    await t.tap(tile);
    await t.pumpAndSettle();
    api.fail = ApiException(409, {'error': 'strava_reconnect'});
    await t.tap(find.byKey(const Key('strava-send-yes')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('no longer connected'), findsOneWidget);
    expect(find.text('Connect Strava'), findsOneWidget);
    await t.pump(const Duration(seconds: 10));
    await t.pumpAndSettle();
  });

  testWidgets('Privacy & data: shows only while connected, and stops it', (
    t,
  ) async {
    await pump(t, const StravaPrivacyTile());
    expect(find.byKey(const Key('strava-switch')), findsNothing);
    api.run = {'connected': true};
    await pump(t, const StravaPrivacyTile(key: Key('again')));
    await t.tap(find.byKey(const Key('strava-switch')));
    await t.pumpAndSettle();
    expect(api.calls.last, 'stop');
    expect(find.byKey(const Key('strava-switch')), findsNothing);
    await t.pump(const Duration(seconds: 10));
    await t.pumpAndSettle();
  });
}
