// FitFlex Rewards in the real builds. The testers' build
// (distribute-android.yml) reads its own TESTERS_ variables. The builds for
// everyone read theirs (founder, 2026-12-30: Rewards in the production app, not
// only tester builds), so trying something on testers never turns it on for
// everyone: the Play release has Rewards on unless a variable is false, the
// TestFlight and web builds have it off unless it is true. The ordinary check
// build reads no Rewards switch.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _dir = '.github/workflows';

const _switches = [
  'LOYALTY_REWARDS',
  'LOYALTY_REDEMPTION',
  'LOYALTY_PARTNER_REDEMPTION',
  'LOYALTY_PARTNER_CAMPAIGNS',
];

String _read(String name) => File('$_dir/$name').readAsStringSync();

/// Each `flutter build …` command, joined across `\\` line breaks.
List<String> _builds(String wf) {
  final joined = wf.replaceAll(RegExp(r'\\\n\s*'), ' ');
  return [
    for (final l in joined.split('\n'))
      if (l.contains('flutter build ')) l.trim(),
  ];
}

void main() {
  test('the tester build reads its own variables, off by default', () {
    final wf = _read('distribute-android.yml');
    final builds = _builds(wf);
    expect(builds, hasLength(1));
    for (final s in _switches) {
      expect(wf, contains("      $s: \${{ vars.TESTERS_$s || 'false' }}\n"));
      expect(builds.single, contains('--dart-define=$s="\$$s"'));
    }
  });

  test('the builds for everyone read their own variables', () {
    for (final (name, byDefault) in [
      ('release-play-store.yml', 'true'),
      ('ios-testflight.yml', 'false'),
      ('deploy-web.yml', 'false'),
    ]) {
      final wf = _read(name);
      final builds = _builds(wf);
      expect(builds, hasLength(1), reason: name);
      expect(wf, isNot(contains('vars.TESTERS_LOYALTY')), reason: name);
      for (final s in _switches) {
        expect(
          wf,
          contains("      $s: \${{ vars.$s || '$byDefault' }}\n"),
          reason: name,
        );
        expect(builds.single, contains('--dart-define=$s="\$$s"'));
      }
    }
  });

  test('the ordinary check build mentions no Rewards switch', () {
    final wf = _read('build-flutter.yml');
    expect(_builds(wf), isNotEmpty);
    expect(wf, isNot(contains('LOYALTY')));
  });
}
