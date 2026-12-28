import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/shared/acquisition_source_prompt.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/install_referrer_attribution.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class _Person extends Fake implements AuthState {
  _Person({this.id = '42', this.signedIn = true});
  String? id;
  bool signedIn;

  @override
  bool get isSignedIn => signedIn;
  @override
  String get role => 'member';
  @override
  Map<String, dynamic>? get user =>
      id == null ? null : {'id': id, 'userType': 'member'};
}

/// What the phone answers, and how many times it was asked.
class _Reader implements InstallReferrerReader {
  _Reader(this.referrer, {this.confirmed = true, this.onRead});
  String referrer;
  bool confirmed;
  final void Function()? onRead;
  int reads = 0;

  @override
  Future<InstallReferrerRead> read() async {
    reads++;
    onRead?.call();
    return (confirmed: confirmed, referrer: referrer);
  }
}

class _BrokenReader implements InstallReferrerReader {
  @override
  Future<InstallReferrerRead> read() async => throw StateError('no Play');
}

/// Answers the acquisition calls. [gatewayOn] false: 404 feature_disabled.
class _Api extends ApiClient {
  _Api({
    this.gatewayOn = true,
    this.offline = false,
    this.alreadySet = false,
    this.refuse = false,
  }) : super(baseUrl: 'http://localhost:0');

  bool gatewayOn;
  bool offline;
  bool alreadySet;
  bool refuse;

  /// The server's one row for this account, once something is saved.
  bool rowExists = false;
  int statusAsked = 0;
  final linkBodies = <Map<String, String?>>[];

  @override
  Future<Map<String, dynamic>> myAcquisitionSource() async {
    statusAsked++;
    if (!gatewayOn) throw ApiException(404, {'error': 'feature_disabled'});
    return {'set': rowExists || alreadySet};
  }

  @override
  Future<Map<String, dynamic>> saveLinkAcquisitionSource({
    String? source,
    String? medium,
    String? campaign,
    String? partner,
    String? ref,
  }) async {
    linkBodies.add({
      'source': source,
      'medium': medium,
      'campaign': campaign,
      'partner': partner,
      'ref': ref,
    });
    if (offline) throw http.ClientException('Connection closed');
    if (!gatewayOn) throw ApiException(404, {'error': 'feature_disabled'});
    if (refuse) throw ApiException(400, {'error': 'nothing_to_save'});
    if (alreadySet || rowExists) {
      return {'saved': false, 'reason': 'already_set'};
    }
    rowExists = true;
    return {'saved': true};
  }
}

Future<bool> _done() async =>
    (await SharedPreferences.getInstance()).getBool(kInstallReferrerDoneKey) ==
    true;

/// The app is closed and opened again.
void _relaunch() => debugResetInstallReferrerAttempt();

const _campaign =
    'utm_source=instagram&utm_medium=social&utm_campaign=jan-launch'
    '&utm_content=reel-2&ff_partner=gym-msasani&ff_ref=amina01';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('parseInstallReferrer', () {
    test('what the /join page writes becomes the request fields', () {
      expect(parseInstallReferrer(_campaign), {
        'source': 'instagram',
        'medium': 'social',
        'campaign': 'jan-launch',
        'partner': 'gym-msasani',
        'ref': 'amina01',
      });
    });

    test('a single code is enough', () {
      expect(parseInstallReferrer('ff_partner=gym-msasani'), {
        'partner': 'gym-msasani',
      });
      expect(parseInstallReferrer('utm_source=flyer'), {'source': 'flyer'});
    });

    test('no referrer, or an install that did not come from a link', () {
      expect(parseInstallReferrer(null), isEmpty);
      expect(parseInstallReferrer(''), isEmpty);
      expect(
        parseInstallReferrer('utm_source=google-play&utm_medium=organic'),
        isEmpty,
      );
      // Play's placeholders for an unknown source.
      expect(
        parseInstallReferrer('utm_source=(not%20set)&utm_medium=(not%20set)'),
        isEmpty,
      );
      expect(parseInstallReferrer('gclid=abc123'), isEmpty);
    });

    test('google-play with a campaign is a link, not organic', () {
      expect(
        parseInstallReferrer(
          'utm_source=google-play&utm_medium=organic&utm_campaign=store-listing',
        ),
        {
          'source': 'google-play',
          'medium': 'organic',
          'campaign': 'store-listing',
        },
      );
    });

    test('a medium alone is not sent: the backend refuses it', () {
      expect(parseInstallReferrer('utm_medium=social'), isEmpty);
      expect(
        parseInstallReferrer('utm_medium=social&utm_content=reel'),
        isEmpty,
      );
    });

    test('unknown keys are ignored, also ones that look like ours', () {
      expect(
        parseInstallReferrer(
          'utm_campaign=jan&utm_term=gym&gclid=x&source=evil&campaign=evil'
          '&partner=evil&ref=evil&method=self_reported&heardVia=friend'
          '&UTM_SOURCE=shout&utm_source%20=x& ff_ref=y&deviceId=1',
        ),
        {'campaign': 'jan'},
      );
    });

    test('values are trimmed and lower-cased as the backend does', () {
      expect(parseInstallReferrer('utm_campaign= Jan-Launch &ff_ref=AMINA01'), {
        'campaign': 'jan-launch',
        'ref': 'amina01',
      });
    });

    test('a value outside the charset is dropped, the rest is kept', () {
      const hostile = <String>[
        '<script>alert(1)</script>',
        "x' OR '1'='1",
        '../../etc/passwd',
        'a b',
        'a+b',
        'a%20b',
        '%3Cb%3E',
        '%',
        '%zz',
        '-leading',
        '.leading',
        '_leading',
        'émoji',
        'a\nb',
        'a\u0000b',
        'a,b',
        'https://evil.example/x',
        '',
      ];
      for (final value in hostile) {
        expect(
          parseInstallReferrer('utm_source=$value&utm_campaign=jan'),
          {'campaign': 'jan'},
          reason: value,
        );
        expect(
          parseInstallReferrer('utm_campaign=$value'),
          isEmpty,
          reason: value,
        );
      }
    });

    test('64 characters at most, as on the backend', () {
      final longest = 'a' * 64;
      expect(parseInstallReferrer('utm_campaign=$longest'), {
        'campaign': longest,
      });
      expect(parseInstallReferrer('utm_campaign=${'a' * 65}'), isEmpty);
      expect(
        parseInstallReferrer('ff_ref=${'a' * 500}&utm_campaign=jan'),
        {'campaign': 'jan'},
      );
    });

    test('a phone number or a mailbox is never sent', () {
      for (final value in const [
        '255712345678',
        '0712345678',
        '0712-345-678',
        '255.712.345.678',
        'amina.gmail.com',
        'amina-yahoo.co.tz',
        'gmail.com',
        'someone_outlook.com',
      ]) {
        expect(looksPersonalAttribution(value), isTrue, reason: value);
        expect(cleanAttributionValue(value), isNull, reason: value);
        expect(
          parseInstallReferrer('ff_ref=$value&utm_campaign=jan'),
          {'campaign': 'jan'},
          reason: value,
        );
      }
      // Short numbers and ordinary codes are fine.
      expect(cleanAttributionValue('12345678'), '12345678');
      expect(cleanAttributionValue('gym-2027'), 'gym-2027');
      expect(cleanAttributionValue('mygmail'), 'mygmail');
    });

    test('the first copy of a key counts, valid or not', () {
      expect(parseInstallReferrer('utm_campaign=one&utm_campaign=two'), {
        'campaign': 'one',
      });
      expect(
        parseInstallReferrer('utm_campaign=<bad>&utm_campaign=two'),
        isEmpty,
      );
    });

    test('over-long or malformed text gives nothing and does not throw', () {
      expect(
        parseInstallReferrer(
          'utm_campaign=jan&${'x' * kInstallReferrerMaxLength}',
        ),
        isEmpty,
      );
      expect(parseInstallReferrer('&' * 500), isEmpty);
      expect(parseInstallReferrer('====&&&=&=a&b='), isEmpty);
      expect(parseInstallReferrer('utm_campaign'), isEmpty);
      expect(parseInstallReferrer('=jan'), isEmpty);
      expect(parseInstallReferrer('%'), isEmpty);
      expect(parseInstallReferrer('%E0%A4%A'), isEmpty);
      expect(parseInstallReferrer('utm_campaign=a=b'), isEmpty);
      // Only the first pairs are looked at.
      final padded = '${'x=1&' * kInstallReferrerMaxPairs}utm_campaign=jan';
      expect(parseInstallReferrer(padded), isEmpty);
    });

    test('text that is still encoded as a whole is decoded once', () {
      expect(
        parseInstallReferrer('utm_source%3Dinstagram%26utm_campaign%3Djan'),
        {'source': 'instagram', 'campaign': 'jan'},
      );
      // Encoded twice: not decoded again, so nothing is read.
      expect(parseInstallReferrer('utm_campaign%253Djan'), isEmpty);
    });
  });

  group('sendInstallReferrerOnce', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      debugAcquisitionInstallReferrerOverride = true;
      debugResetInstallReferrerAttempt();
    });
    tearDown(() {
      debugAcquisitionInstallReferrerOverride = null;
      debugDefaultTargetPlatformOverride = null;
      debugResetInstallReferrerAttempt();
    });

    test('flag off: Play is not asked and nothing is sent', () async {
      debugAcquisitionInstallReferrerOverride = false;
      final api = _Api();
      final reader = _Reader(_campaign);
      expect(
        await sendInstallReferrerOnce(
          api: api,
          auth: _Person(),
          reader: reader,
        ),
        InstallReferrerOutcome.off,
      );
      expect(reader.reads, 0);
      expect(api.linkBodies, isEmpty);
      expect(await _done(), isFalse);
    });

    test('the flag is off unless the build turns it on', () {
      debugAcquisitionInstallReferrerOverride = null;
      expect(kAcquisitionInstallReferrer, isFalse);
      expect(acquisitionInstallReferrerEnabled, isFalse);
    });

    test('iPhone: never asked, never sent', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final api = _Api();
      final reader = _Reader(_campaign);
      final outcome = await sendInstallReferrerOnce(
        api: api,
        auth: _Person(),
        reader: reader,
      );
      debugDefaultTargetPlatformOverride = null;
      expect(outcome, InstallReferrerOutcome.off);
      expect(reader.reads, 0);
      expect(api.linkBodies, isEmpty);
    });

    test('nobody signed in: Play is not asked yet', () async {
      final api = _Api();
      final reader = _Reader(_campaign);
      for (final person in [_Person(signedIn: false), _Person(id: null)]) {
        expect(
          await sendInstallReferrerOnce(api: api, auth: person, reader: reader),
          InstallReferrerOutcome.notSignedIn,
        );
      }
      expect(reader.reads, 0);
      expect(api.linkBodies, isEmpty);
      // Signing in later in the same launch still gets its one attempt.
      expect(
        await sendInstallReferrerOnce(api: api, auth: _Person(), reader: reader),
        InstallReferrerOutcome.saved,
      );
    });

    test('a campaign link is sent once as method link, then never again', () async {
      final api = _Api();
      final reader = _Reader(_campaign);
      final auth = _Person();
      expect(
        await sendInstallReferrerOnce(api: api, auth: auth, reader: reader),
        InstallReferrerOutcome.saved,
      );
      // utm_content has no field on the endpoint and is not sent.
      expect(api.linkBodies, [
        {
          'source': 'instagram',
          'medium': 'social',
          'campaign': 'jan-launch',
          'partner': 'gym-msasani',
          'ref': 'amina01',
        },
      ]);
      expect(await _done(), isTrue);

      expect(
        await sendInstallReferrerOnce(api: api, auth: auth, reader: reader),
        InstallReferrerOutcome.done,
      );
      _relaunch();
      expect(
        await sendInstallReferrerOnce(api: api, auth: auth, reader: reader),
        InstallReferrerOutcome.done,
      );
      expect(reader.reads, 1);
      expect(api.linkBodies, hasLength(1));
    });

    test('organic install: nothing is sent and Play is not asked again', () async {
      final api = _Api();
      final reader = _Reader('utm_source=google-play&utm_medium=organic');
      final auth = _Person();
      expect(
        await sendInstallReferrerOnce(api: api, auth: auth, reader: reader),
        InstallReferrerOutcome.nothingToSend,
      );
      expect(await _done(), isTrue);
      _relaunch();
      expect(
        await sendInstallReferrerOnce(api: api, auth: auth, reader: reader),
        InstallReferrerOutcome.done,
      );
      expect(reader.reads, 1);
      expect(api.linkBodies, isEmpty);
    });

    test('empty or hostile referrer: nothing is sent, marked done', () async {
      for (final referrer in ['', '<script>&utm_campaign=%00', 'x' * 5000]) {
        SharedPreferences.setMockInitialValues({});
        _relaunch();
        final api = _Api();
        expect(
          await sendInstallReferrerOnce(
            api: api,
            auth: _Person(),
            reader: _Reader(referrer),
          ),
          InstallReferrerOutcome.nothingToSend,
        );
        expect(api.linkBodies, isEmpty);
        expect(await _done(), isTrue);
      }
    });

    test('backend switched off (404): not marked; tried again next launch, '
        'not again in this one', () async {
      final api = _Api(gatewayOn: false);
      final reader = _Reader(_campaign);
      final auth = _Person();
      expect(
        await sendInstallReferrerOnce(api: api, auth: auth, reader: reader),
        InstallReferrerOutcome.notSaved,
      );
      expect(await _done(), isFalse);
      expect(
        await sendInstallReferrerOnce(api: api, auth: auth, reader: reader),
        InstallReferrerOutcome.triedThisLaunch,
      );
      expect(reader.reads, 1);
      expect(api.linkBodies, hasLength(1));

      _relaunch();
      api.gatewayOn = true;
      expect(
        await sendInstallReferrerOnce(api: api, auth: auth, reader: reader),
        InstallReferrerOutcome.saved,
      );
      expect(reader.reads, 2);
      expect(await _done(), isTrue);
    });

    test('offline or refused: not marked, tried again next launch', () async {
      final api = _Api(offline: true);
      final reader = _Reader(_campaign);
      final auth = _Person();
      expect(
        await sendInstallReferrerOnce(api: api, auth: auth, reader: reader),
        InstallReferrerOutcome.notSaved,
      );
      expect(await _done(), isFalse);

      _relaunch();
      api
        ..offline = false
        ..refuse = true;
      expect(
        await sendInstallReferrerOnce(api: api, auth: auth, reader: reader),
        InstallReferrerOutcome.notSaved,
      );
      expect(await _done(), isFalse);

      _relaunch();
      api.refuse = false;
      expect(
        await sendInstallReferrerOnce(api: api, auth: auth, reader: reader),
        InstallReferrerOutcome.saved,
      );
      expect(await _done(), isTrue);
    });

    test('the account already has an answer: marked done, first one stays', () async {
      final api = _Api(alreadySet: true);
      final reader = _Reader(_campaign);
      expect(
        await sendInstallReferrerOnce(
          api: api,
          auth: _Person(),
          reader: reader,
        ),
        InstallReferrerOutcome.alreadySet,
      );
      expect(await _done(), isTrue);
      expect(api.rowExists, isFalse);
    });

    test('Play cannot be asked: not marked, tried again next launch', () async {
      final api = _Api();
      final reader = _Reader('', confirmed: false);
      final auth = _Person();
      expect(
        await sendInstallReferrerOnce(api: api, auth: auth, reader: reader),
        InstallReferrerOutcome.unread,
      );
      expect(await _done(), isFalse);
      expect(api.linkBodies, isEmpty);

      _relaunch();
      reader
        ..confirmed = true
        ..referrer = 'ff_ref=amina01';
      expect(
        await sendInstallReferrerOnce(api: api, auth: auth, reader: reader),
        InstallReferrerOutcome.saved,
      );
      expect(api.linkBodies.single['ref'], 'amina01');
    });

    test('a reader that throws is swallowed', () async {
      final api = _Api();
      expect(
        await sendInstallReferrerOnce(
          api: api,
          auth: _Person(),
          reader: _BrokenReader(),
        ),
        InstallReferrerOutcome.notSaved,
      );
      expect(api.linkBodies, isEmpty);
      expect(await _done(), isFalse);
    });

    test('signed out while Play was answering: nothing is sent', () async {
      final api = _Api();
      final auth = _Person();
      final reader = _Reader(_campaign, onRead: () => auth.signedIn = false);
      expect(
        await sendInstallReferrerOnce(api: api, auth: auth, reader: reader),
        InstallReferrerOutcome.notSignedIn,
      );
      expect(api.linkBodies, isEmpty);
      expect(await _done(), isFalse);
    });

    test('another account signed in while Play was answering: nothing is sent', () async {
      final api = _Api();
      final auth = _Person();
      final reader = _Reader(_campaign, onRead: () => auth.id = '43');
      expect(
        await sendInstallReferrerOnce(api: api, auth: auth, reader: reader),
        InstallReferrerOutcome.notSignedIn,
      );
      expect(api.linkBodies, isEmpty);
    });
  });

  group('PlatformInstallReferrerReader', () {
    const channel = MethodChannel('fitflex/install_referrer');
    var calls = 0;
    Object? answer;

    setUp(() {
      calls = 0;
      answer = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls++;
            final value = answer;
            if (value is Exception) throw value;
            return value;
          });
    });
    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('Android: the referrer Play gave', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      answer = {'status': 'ok', 'referrer': 'ff_ref=amina01'};
      final read = await const PlatformInstallReferrerReader().read();
      debugDefaultTargetPlatformOverride = null;
      expect(read, (confirmed: true, referrer: 'ff_ref=amina01'));
      expect(calls, 1);
    });

    test('Android: unavailable, an odd answer or an error is "not known"', () async {
      for (final value in <Object?>[
        {'status': 'unavailable', 'referrer': null},
        {'referrer': 'ff_ref=amina01'},
        null,
        PlatformException(code: 'x'),
      ]) {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        answer = value;
        final read = await const PlatformInstallReferrerReader().read();
        debugDefaultTargetPlatformOverride = null;
        expect(read.confirmed, isFalse, reason: '$value');
        expect(read.referrer, '');
      }
      // Confirmed, with no text: an empty referrer.
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      answer = {'status': 'ok', 'referrer': null};
      final read = await const PlatformInstallReferrerReader().read();
      debugDefaultTargetPlatformOverride = null;
      expect(read, (confirmed: true, referrer: ''));
    });

    test('iPhone and other platforms: the channel is never called', () async {
      answer = {'status': 'ok', 'referrer': 'ff_ref=amina01'};
      for (final platform in TargetPlatform.values) {
        if (platform == TargetPlatform.android) continue;
        debugDefaultTargetPlatformOverride = platform;
        final read = await const PlatformInstallReferrerReader().read();
        debugDefaultTargetPlatformOverride = null;
        expect(read.confirmed, isFalse, reason: '$platform');
      }
      expect(calls, 0);
    });
  });

  group('with the "How did you hear" question', () {
    const form = Key('acquisition-source-form');
    const channel = MethodChannel('fitflex/install_referrer');
    // What the phone answers in these tests.
    Map<String, Object?> phone = const {'status': 'unavailable'};

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      debugAcquisitionSourcePromptOverride = true;
      debugAcquisitionInstallReferrerOverride = true;
      debugResetInstallReferrerAttempt();
      phone = const {'status': 'unavailable'};
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => phone);
    });
    tearDown(() {
      debugAcquisitionSourcePromptOverride = null;
      debugAcquisitionInstallReferrerOverride = null;
      debugResetInstallReferrerAttempt();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    Future<void> arrive(WidgetTester tester, _Api api) async {
      await tester.pumpWidget(
        AppScope(
          api: api,
          auth: _Person(),
          child: FFLocaleScope(
            notifier: FFLocale(),
            child: const MaterialApp(
              home: AcquisitionSourceArrival(child: Scaffold()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<bool> asked() async =>
        (await SharedPreferences.getInstance()).getBool(
          'ff.acquisition.asked.42',
        ) ==
        true;

    testWidgets('Play cannot be asked: the question is asked as before', (
      tester,
    ) async {
      final api = _Api();
      await arrive(tester, api);
      expect(api.linkBodies, isEmpty);
      expect(api.statusAsked, 1);
      expect(find.byKey(form), findsOneWidget);
    });

    testWidgets('organic install: the question is asked as before', (
      tester,
    ) async {
      phone = const {
        'status': 'ok',
        'referrer': 'utm_source=google-play&utm_medium=organic',
      };
      final api = _Api();
      await arrive(tester, api);
      expect(api.linkBodies, isEmpty);
      expect(api.statusAsked, 1);
      expect(find.byKey(form), findsOneWidget);
    });

    testWidgets('link saved first: the server says a source is set, so the '
        'question is not asked', (tester) async {
      phone = const {'status': 'ok', 'referrer': _campaign};
      final api = _Api();
      await arrive(tester, api);
      expect(api.linkBodies, hasLength(1));
      expect(api.linkBodies.single['campaign'], 'jan-launch');
      // The sheet still goes by what the server answers, not by the save.
      expect(api.statusAsked, 1);
      expect(find.byKey(form), findsNothing);
      expect(await asked(), isTrue);
      expect(await _done(), isTrue);
    });

    testWidgets('backend switched off: nothing saved, nothing asked, nothing '
        'remembered', (tester) async {
      phone = const {'status': 'ok', 'referrer': _campaign};
      final api = _Api(gatewayOn: false);
      await arrive(tester, api);
      expect(api.linkBodies, hasLength(1));
      expect(api.statusAsked, 1);
      expect(find.byKey(form), findsNothing);
      expect(await asked(), isFalse);
      expect(await _done(), isFalse);
    });

    testWidgets('link not saved (offline): the question is still asked', (
      tester,
    ) async {
      phone = const {'status': 'ok', 'referrer': _campaign};
      final api = _Api(offline: true);
      await arrive(tester, api);
      expect(api.linkBodies, hasLength(1));
      expect(api.statusAsked, 1);
      expect(find.byKey(form), findsOneWidget);
      expect(await _done(), isFalse);
    });

    testWidgets('referrer flag on, question flag off: the link is saved and '
        'nothing is asked', (tester) async {
      debugAcquisitionSourcePromptOverride = false;
      phone = const {'status': 'ok', 'referrer': _campaign};
      final api = _Api();
      await arrive(tester, api);
      expect(api.linkBodies, hasLength(1));
      expect(api.statusAsked, 0);
      expect(find.byKey(form), findsNothing);
    });

    testWidgets('question flag on, referrer flag off: Play is not asked', (
      tester,
    ) async {
      debugAcquisitionInstallReferrerOverride = false;
      phone = const {'status': 'ok', 'referrer': _campaign};
      final api = _Api();
      await arrive(tester, api);
      expect(api.linkBodies, isEmpty);
      expect(find.byKey(form), findsOneWidget);
    });
  });
}
