// The light system look in the real builds: only the testers' build
// (distribute-android.yml) can turn it on, through a repository variable that
// is off by default. The Play release, the web deploy and the ordinary check
// build never read the switch, so their users keep today's look.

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

  test('no other user build mentions the switch', () {
    for (final name in [
      'deploy-web.yml',
      'release-play-store.yml',
      'build-flutter.yml',
    ]) {
      expect(_read(name), contains('flutter build '), reason: name);
      expect(_read(name), isNot(contains('LIGHT_SYSTEM')), reason: name);
    }
  });
}
