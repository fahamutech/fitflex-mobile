// The feature tour in the real builds: the testers' build
// (distribute-android.yml) and the Play release (release-play-store.yml; owner,
// 2026-12-30) have it on, each with its own repository variable to switch it
// off. The iPhone build, the live web deploy and the ordinary check build never
// mention the switch, so their users see no tour.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String name) => File('.github/workflows/$name').readAsStringSync();

void main() {
  for (final (name, variable) in [
    ('distribute-android.yml', 'TESTERS_FEATURE_TOUR'),
    ('release-play-store.yml', 'PLAY_FEATURE_TOUR'),
  ]) {
    test('$name has the tour on, with a variable to stop it', () {
      final wf = _read(name);
      expect(
        wf,
        contains("      FEATURE_TOUR: \${{ vars.$variable || 'true' }}\n"),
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
  }

  test('no other user build mentions the switch', () {
    for (final name in [
      'deploy-web.yml',
      'ios-testflight.yml',
      'build-flutter.yml',
    ]) {
      expect(_read(name), contains('flutter build '), reason: name);
      expect(_read(name), isNot(contains('FEATURE_TOUR')), reason: name);
    }
  });
}
