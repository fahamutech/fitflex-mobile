// FitFlex Rewards in the real builds: only the testers' build
// (distribute-android.yml) can turn Rewards on, through repository variables
// that are off by default. The Play release, the web deploy and the ordinary
// check build never read a Rewards switch, so their users see no Rewards.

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

  test('no other user build mentions a Rewards switch', () {
    for (final name in [
      'deploy-web.yml',
      'release-play-store.yml',
      'build-flutter.yml',
    ]) {
      expect(_builds(_read(name)), isNotEmpty, reason: name);
      expect(_read(name), isNot(contains('LOYALTY')), reason: name);
    }
  });
}
