// D-R76: the UAT device build is isolated or it does not start; production
// builds are unchanged.
import 'package:fitflexmobile/firebase_options.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/uat/uat_build.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('production defaults are unchanged (no defines set)', () {
    expect(kUatBuild, isFalse);
    expect(
      DefaultFirebaseOptions.android.projectId,
      kProductionFirebaseProject,
    );
    expect(
      DefaultFirebaseOptions.android.appId,
      '1:318978253903:android:be3d05f90368b60545f63a',
    );
    expect(DefaultFirebaseOptions.android.messagingSenderId, '318978253903');
  });

  test('a non-UAT build is never stopped', () {
    expect(
      uatIsolationProblem(
        uatBuild: false,
        apiBase: kLiveApiBase,
        firebaseProject: kProductionFirebaseProject,
        liveApiBase: kLiveApiBase,
      ),
      isNull,
    );
  });

  for (final (api, project, want) in [
    (kLiveApiBase, 'fitflex-uat', 'api'),
    ('$kLiveApiBase/', 'fitflex-uat', 'api'),
    (kLiveApiBase.toUpperCase(), 'fitflex-uat', 'api'),
    ('', 'fitflex-uat', 'api'),
    ('https://uat.example.test', kProductionFirebaseProject, 'firebase'),
    ('https://uat.example.test', '', 'firebase'),
    ('https://uat.example.test', 'fitflex-uat', null),
  ]) {
    test('UAT build: api "$api", firebase "$project" → ${want ?? 'runs'}', () {
      expect(
        uatIsolationProblem(
          uatBuild: true,
          apiBase: api,
          firebaseProject: project,
          liveApiBase: kLiveApiBase,
        ),
        want,
      );
    });
  }

  testWidgets('no UAT mark on a normal build', (t) async {
    await t.pumpWidget(const MaterialApp(home: UatMark(child: Text('app'))));
    expect(find.byKey(const Key('uat-mark')), findsNothing);
    expect(find.text('app'), findsOneWidget);
  });

  testWidgets('the stop screen says why, in English and Swahili', (t) async {
    await t.pumpWidget(const UatRefusedApp(problem: 'firebase'));
    final text = t.widget<Text>(find.byKey(const Key('uat-refused'))).data!;
    expect(text, contains('not isolated'));
    expect(text, contains('haijatenganishwa'));
  });

  const proof =
      '"uat":{"database":"fitflex_uat_rewards","databaseVerified":true,"integrations":"none","data":"synthetic"}';
  for (final (status, body, want) in [
    (200, '{"status":"ok","environment":"uat",$proof}', true),
    // A label alone is not proof (D-R76 as amended 2026-12-22).
    (200, '{"status":"ok","environment":"uat"}', false),
    (200, '{"status":"ok","uatProblem":"non_synthetic_accounts"}', false),
    (200, '{"status":"ok","environment":"uat","uatProblem":"x",$proof}', false),
    (
      200,
      '{"status":"ok","environment":"uat","uat":{"database":"fitflex","databaseVerified":true,"integrations":"none","data":"synthetic"}}',
      false,
    ),
    (
      200,
      '{"status":"ok","environment":"uat","uat":{"database":"fitflex_uat_rewards","databaseVerified":false,"integrations":"none","data":"synthetic"}}',
      false,
    ),
    (
      200,
      '{"status":"ok","environment":"uat","uat":{"database":"fitflex_uat_rewards","databaseVerified":true,"integrations":"azampay","data":"synthetic"}}',
      false,
    ),
    (
      200,
      '{"status":"ok","environment":"uat","uat":{"database":"fitflex_uat_rewards","databaseVerified":true,"integrations":"none","data":"live"}}',
      false,
    ),
    (503, '{"status":"ok","environment":"uat",$proof}', false),
    (
      200,
      '{"status":"ok","service":"fitflex-functions","version":"1.0"}',
      false,
    ),
    (200, '{"status":"ok","environment":"production"}', false),
    (200, 'not json', false),
    (503, '{"environment":"uat"}', false),
  ]) {
    test(
      'backend /health $status $body → ${want ? 'UAT' : 'refused'}',
      () async {
        Uri? asked;
        final c = MockClient((r) async {
          asked = r.url;
          return http.Response(body, status);
        });
        expect(
          await uatBackendDeclaresUat('https://uat.example.test/', client: c),
          want,
        );
        expect(asked.toString(), 'https://uat.example.test/health');
      },
    );
  }

  test('no answer from the backend → refused', () async {
    final c = MockClient((_) async => throw Exception('offline'));
    expect(
      await uatBackendDeclaresUat('http://192.168.1.20:4460', client: c),
      isFalse,
    );
  });

  test(
    'F-UAT-5: on Android a UAT build runs only as com.fitflexafrica.mobile.uat',
    () {
      expect(
        uatPackageProblem(
          uatBuild: true,
          android: true,
          packageName: 'com.fitflexafrica.mobile.uat',
        ),
        isNull,
      );
      expect(
        uatPackageProblem(
          uatBuild: true,
          android: true,
          packageName: 'com.fitflexafrica.mobile',
        ),
        'package',
      );
      expect(
        uatPackageProblem(
          uatBuild: true,
          android: false,
          packageName: 'com.fitflexafrica.mobile',
        ),
        isNull,
      );
      expect(
        uatPackageProblem(
          uatBuild: false,
          android: true,
          packageName: 'com.fitflexafrica.mobile',
        ),
        isNull,
      );
    },
  );

  test('D-R118: on iOS a UAT build runs only as com.fitflexafrica.app.uat', () {
    expect(
      uatPackageProblem(
        uatBuild: true,
        android: false,
        ios: true,
        packageName: 'com.fitflexafrica.app.uat',
      ),
      isNull,
    );
    for (final wrong in [
      'com.fitflexafrica.app',
      'com.example.fitflexmobile',
      '',
    ]) {
      expect(
        uatPackageProblem(
          uatBuild: true,
          android: false,
          ios: true,
          packageName: wrong,
        ),
        'package',
        reason: wrong,
      );
    }
    // the App Store build is never stopped
    expect(
      uatPackageProblem(
        uatBuild: false,
        android: false,
        ios: true,
        packageName: 'com.fitflexafrica.app',
      ),
      isNull,
    );
  });

  test(
    'D-R118: iOS Firebase defaults stay production when nothing is defined',
    () {
      expect(DefaultFirebaseOptions.ios.projectId, 'fitflex-af-pilot');
      expect(
        DefaultFirebaseOptions.ios.appId,
        '1:318978253903:ios:578eecbe0556347d45f63a',
      );
    },
  );

  group('D-P70-01: UAT Firebase options are validated before Firebase starts', () {
    // Synthetic, made-up values in the documented formats (not any real project).
    const key = 'AIzaFAKEfakeFAKEfakeFAKEfakeFAKEfake123';
    String? check({
      bool uat = true,
      String apiKey = key,
      String appId = '1:111122223333:ios:abcdef0123',
      String sender = '111122223333',
      String project = 'fitflex-uat-test',
      String bucket = 'fitflex-uat-test.appspot.com',
      String platform = 'ios',
    }) => uatFirebaseOptionsProblem(
      uatBuild: uat,
      apiKey: apiKey,
      appId: appId,
      senderId: sender,
      projectId: project,
      storageBucket: bucket,
      platform: platform,
    );

    test('well-formed, consistent, non-production options pass', () {
      expect(check(), isNull);
      expect(check(bucket: 'fitflex-uat-test.firebasestorage.app'), isNull);
      expect(
        check(platform: 'android', appId: '1:111122223333:android:abc123def'),
        isNull,
      );
    });
    test('never applies to a production build', () {
      expect(check(uat: false, apiKey: 'x'), isNull);
    });
    test('length alone is not enough: prefix and characters are checked', () {
      expect(check(apiKey: 'AIzaShort'), 'firebase');
      expect(
        check(apiKey: 'BBBBFAKEfakeFAKEfakeFAKEfakeFAKEfake123'),
        'firebase',
      );
      expect(
        check(apiKey: 'AIzaFAKEfakeFAKEfakeFAKEfakeFAKEfake1!3'),
        'firebase',
      );
    });
    test('the app id must be this project number and platform', () {
      expect(check(appId: '1:999999999999:ios:abcdef0123'), 'firebase');
      expect(check(appId: '1:111122223333:android:abcdef0123'), 'firebase');
      expect(check(appId: 'not-an-app-id'), 'firebase');
    });
    test(
      'production project, bad project id, foreign bucket, bad sender are refused',
      () {
        expect(
          check(
            project: 'fitflex-af-pilot',
            bucket: 'fitflex-af-pilot.appspot.com',
          ),
          'firebase',
        );
        expect(
          check(project: 'FitFlex_UAT', bucket: 'FitFlex_UAT.appspot.com'),
          'firebase',
        );
        expect(check(bucket: 'other.appspot.com'), 'firebase');
        expect(check(bucket: ''), 'firebase');
        expect(check(sender: '12ab'), 'firebase');
      },
    );
  });
}
