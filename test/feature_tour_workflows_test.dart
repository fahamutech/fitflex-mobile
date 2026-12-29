// The feature tour in the real builds: the testers' build
// (distribute-android.yml) has it on, and a repository variable can switch it
// off. The Play release, the iPhone build, the live web deploy and the
// ordinary check build never mention the switch, so their users see no tour.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String name) => File('.github/workflows/$name').readAsStringSync();

void main() {
  test('the tester build has the tour on, with a variable to stop it', () {
    final wf = _read('distribute-android.yml');
    expect(
      wf,
      contains(
        "      FEATURE_TOUR: \${{ vars.TESTERS_FEATURE_TOUR || 'true' }}\n",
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
      contains('--dart-define=FEATURE_TOUR="\$FEATURE_TOUR"'),
    );
  });

  test('no other user build mentions the switch', () {
    for (final name in [
      'deploy-web.yml',
      'release-play-store.yml',
      'ios-testflight.yml',
      'build-flutter.yml',
    ]) {
      expect(_read(name), contains('flutter build '), reason: name);
      expect(_read(name), isNot(contains('FEATURE_TOUR')), reason: name);
    }
  });
}
