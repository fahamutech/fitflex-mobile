// The light system look in the real builds: the testers' build
// (distribute-android.yml) reads a repository variable that is off by default,
// and the Play release (release-play-store.yml) has the look on, with its own
// variable to hold it back (owner, 2026-12-30). The web deploy, the iPhone
// build and the ordinary check build never read the switch, so their users
// keep today's look.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String name) => File('.github/workflows/$name').readAsStringSync();

void main() {
  test('the tester build reads its own variable, off by default', () {
    final wf = _read('distribute-android.yml');
    expect(
      wf,
      contains(
        "      LIGHT_SYSTEM_UI: \${{ vars.TESTERS_LIGHT_SYSTEM_UI || 'false' }}\n",
      ),
    );
    final joined = wf.replaceAll(RegExp(r'\\\n\s*'), ' ');
    final builds = joined
        .split('\n')
        .where((l) => l.contains('flutter build '))
        .toList();
    expect(builds, hasLength(1));
    expect(
      builds.single,
      contains('--dart-define=LIGHT_SYSTEM_UI="\$LIGHT_SYSTEM_UI"'),
    );
  });

  test('the Play release has it on, with a variable to hold it back', () {
    final wf = _read('release-play-store.yml');
    expect(
      wf,
      contains(
        "      LIGHT_SYSTEM_UI: \${{ vars.PLAY_LIGHT_SYSTEM_UI || 'true' }}\n",
      ),
    );
    final builds = wf
        .replaceAll(RegExp(r'\\\n\s*'), ' ')
        .split('\n')
        .where((l) => l.contains('flutter build '))
        .toList();
    expect(builds, hasLength(1));
    expect(
      builds.single,
      contains('--dart-define=LIGHT_SYSTEM_UI="\$LIGHT_SYSTEM_UI"'),
    );
  });

  test('no other user build mentions the switch', () {
    for (final name in [
      'deploy-web.yml',
      'ios-testflight.yml',
      'build-flutter.yml',
    ]) {
      expect(_read(name), contains('flutter build '), reason: name);
      expect(_read(name), isNot(contains('LIGHT_SYSTEM')), reason: name);
    }
  });
}
