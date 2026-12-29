import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// What App Store review reads from the iOS project. The prompts must describe
// what the iPhone build really does, so these move with the code.

void main() {
  final plist = File('ios/Runner/Info.plist').readAsStringSync();
  final en = File('ios/Runner/en.lproj/InfoPlist.strings').readAsStringSync();
  final sw = File('ios/Runner/sw.lproj/InfoPlist.strings').readAsStringSync();

  test('the home screen says FitFlex', () {
    for (final key in ['CFBundleDisplayName', 'CFBundleName']) {
      expect(
        RegExp('<key>$key</key>\\s*<string>FitFlex</string>').hasMatch(plist),
        isTrue,
        reason: key,
      );
    }
  });

  test('runs record on iPhone with the location background mode', () {
    final gps = File(
      'lib/shared/activity/providers/geolocator_gps_source.dart',
    ).readAsStringSync();
    expect(gps, contains('defaultTargetPlatform == TargetPlatform.iOS'));
    expect(
      RegExp(
        r'<key>UIBackgroundModes</key>\s*<array>\s*<string>location</string>\s*</array>',
      ).hasMatch(plist),
      isTrue,
    );
    // Location only: no audio, fetch or processing modes slipped in.
    final modes = RegExp(
      r'<key>UIBackgroundModes</key>\s*<array>(.*?)</array>',
      dotAll: true,
    ).firstMatch(plist)!.group(1)!;
    expect(RegExp('<string>').allMatches(modes).length, 1);
  });

  test('the Always purpose text is there and says the truth', () {
    // App Store Connect refuses the build without it (ITMS-90683): geolocator
    // links the Always API, though the app never asks for it.
    const key = 'NSLocationAlwaysAndWhenInUseUsageDescription';
    expect(plist, contains(key));
    for (final text in [plist, en]) {
      expect(text, contains('only while recording a run you started'));
      expect(text, isNot(contains('does not track your location')));
    }
    expect(sw, contains('$key" = "'));
    // Never a Swahili text that still says nothing runs in the background.
    expect(sw, isNot(contains('chinichini')));
  });

  test('the location prompt says runs are recorded', () {
    for (final text in [plist, en]) {
      expect(text, contains('record the distance and pace of a run you start'));
      expect(text, contains('pickup gyms'));
    }
  });

  test('the Swahili location prompts are drafts and mention runs', () {
    // Both are Swahili drafts awaiting native review; neither is an English
    // placeholder any more, and both mention runs as the English does.
    expect(sw, isNot(contains('PLACEHOLDER (English)')));
    expect(sw, isNot(contains('FitFlex uses your location')));
    expect('Draft, needs native review'.allMatches(sw).length, 2);
    expect(sw, contains('kukadiria eneo lako kwa ajili ya duka'));
    expect(sw, contains('kurekodi umbali na mwendo wa mbio unazozianzisha'));
    expect(sw, contains('pale tu inaporekodi mbio ulizozianzisha'));
  });

  test('only keys the app needs are declared', () {
    expect(plist, isNot(contains('NSUserTrackingUsageDescription')));
    expect(plist, isNot(contains('NSMicrophoneUsageDescription')));
    expect(plist, contains('NSPhotoLibraryAddUsageDescription'));
  });

  test('no motion prompt: steps are counted on Android only', () {
    // A purpose text for something the iPhone app does not do misleads
    // review (guidelines 5.1.1, 2.3). Without the text, iOS ends an app that
    // reads motion data, so the sensor must stay unreachable off Android.
    for (final text in [plist, en, sw]) {
      expect(text, isNot(contains('NSMotionUsageDescription"')));
      expect(text, isNot(contains('<key>NSMotionUsageDescription</key>')));
      expect(text, isNot(contains('counts your steps')));
    }
    final counter = File(
      'lib/shared/activity/providers/phone_step_counter.dart',
    ).readAsStringSync();
    expect(
      counter,
      contains('!kIsWeb && defaultTargetPlatform == TargetPlatform.android'),
    );
    // The only read of the sensor comes after the platform check.
    expect('Pedometer.'.allMatches(counter).length, 1);
    final read = counter.substring(counter.indexOf('readSinceBoot()'));
    expect(
      read.indexOf('if (!isSupported) return null;'),
      inInclusiveRange(0, read.indexOf('Pedometer.') - 1),
    );
  });

  test('every purpose text has an English and a Swahili prompt', () {
    final keys = RegExp(
      r'<key>(NS\w+UsageDescription)</key>',
    ).allMatches(plist).map((m) => m.group(1)!).toList();
    expect(keys, isNotEmpty);
    for (final key in keys) {
      expect(en, contains('"$key" = "'), reason: key);
      expect(sw, contains('"$key" = "'), reason: key);
    }
  });
}
