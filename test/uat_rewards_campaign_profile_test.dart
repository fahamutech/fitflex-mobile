// D-R137: the UAT build's optional Rewards campaign profile. These read the
// workflow and the iOS Simulator script as text, so a later edit cannot turn
// campaign management on in the M6f baseline by accident.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final workflow = File(
    '.github/workflows/uat-rewards-apk.yml',
  ).readAsStringSync();
  final script = File('scripts/uat/ios-uat.sh').readAsStringSync();

  test('Android: the campaign profile is an opt-in input, off by default', () {
    final input = RegExp(
      r'rewards_campaigns:[\s\S]*?type: boolean\s+default: false',
    );
    expect(input.hasMatch(workflow), isTrue);
    // a push (no inputs) is the baseline
    expect(
      workflow,
      contains("inputs.rewards_campaigns == true && 'true' || 'false'"),
    );
  });

  test('Android: the campaign switch is added only inside the opt-in', () {
    final uses = 'LOYALTY_PARTNER_CAMPAIGNS'.allMatches(workflow).length;
    final guarded = RegExp(
      r'if \$campaigns == "true" then \{ LOYALTY_PARTNER_CAMPAIGNS: (true|"true") \} else \{\} end',
    ).allMatches(workflow).length;
    expect(guarded, 2, reason: 'defines and manifest');
    // every other mention is a comment or the input description
    for (final line in workflow.split('\n')) {
      if (!line.contains('LOYALTY_PARTNER_CAMPAIGNS')) continue;
      final code = line.trimLeft();
      expect(
        code.startsWith('#') ||
            code.startsWith('description:') ||
            line.contains(r'if $campaigns == "true"'),
        isTrue,
        reason: line,
      );
    }
    expect(uses, greaterThanOrEqualTo(guarded));
  });

  test('Android: the baseline switches and isolation checks are untouched', () {
    expect(
      workflow,
      contains(
        'LOYALTY_REWARDS: "true", LOYALTY_REDEMPTION: "true", LOYALTY_PARTNER_REDEMPTION: "true"',
      ),
    );
    for (final guard in [
      'UAT_API_ALLOWED_HOSTS',
      'UAT_FIREBASE_PROJECT_ID',
      'The UAT Firebase project is the production project',
      'fitflexUat=true',
      'secretsPrinted: false',
    ]) {
      expect(workflow, contains(guard), reason: guard);
    }
  });

  test(
    'iOS Simulator: opt-in by environment, anything but true/false refused',
    () {
      expect(
        script,
        contains(
          r'''case "${UAT_REWARDS_CAMPAIGNS:-}" in true) rcm=',"LOYALTY_PARTNER_CAMPAIGNS":"true"''',
        ),
      );
      expect(script, contains("''|false) rcm=''; rcms=''"));
      expect(script, contains('UAT_REWARDS_CAMPAIGNS must be true or false.'));
      expect(script, contains(r'"LOYALTY_PARTNER_REDEMPTION":"true"$rcm$pcc,'));
    },
  );
}
