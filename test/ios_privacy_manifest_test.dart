import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The app privacy manifest Apple reads from the iOS bundle (required-reason
// APIs and collected data). It must exist, be a property list, be copied
// into the app by the Xcode project, and say the same as the privacy answers
// in App Store Connect. Change both together.

void main() {
  const path = 'ios/Runner/PrivacyInfo.xcprivacy';
  final manifest = File(path).readAsStringSync();
  final project = File(
    'ios/Runner.xcodeproj/project.pbxproj',
  ).readAsStringSync();

  List<String> stringsAfter(String key) {
    final block = RegExp(
      '<key>$key</key>\\s*<array>(.*?)</array>',
      dotAll: true,
    ).allMatches(manifest);
    return [
      for (final b in block)
        for (final s in RegExp(
          '<string>([^<]*)</string>',
        ).allMatches(b.group(1)!))
          s.group(1)!,
    ];
  }

  test('the manifest is a property list', () {
    expect(manifest, startsWith('<?xml version="1.0" encoding="UTF-8"?>'));
    expect(manifest, contains('<!DOCTYPE plist PUBLIC'));
    expect(manifest, contains('<plist version="1.0">'));
    expect(manifest.trimRight(), endsWith('</plist>'));
    for (final tag in ['dict', 'array', 'plist']) {
      expect(
        RegExp('<$tag[ >]').allMatches(manifest).length,
        RegExp('</$tag>').allMatches(manifest).length,
        reason: tag,
      );
    }
    expect(
      RegExp('<key>').allMatches(manifest).length,
      RegExp('</key>').allMatches(manifest).length,
    );
    expect(
      RegExp('<string>').allMatches(manifest).length,
      RegExp('</string>').allMatches(manifest).length,
    );
  });

  test('the Xcode project copies it into the app', () {
    expect(
      RegExp(
        r'(\w{24}) /\* PrivacyInfo\.xcprivacy \*/ = \{isa = PBXFileReference; '
        r'lastKnownFileType = text\.xml; path = PrivacyInfo\.xcprivacy; '
        r'sourceTree = "<group>"; \};',
      ).allMatches(project).length,
      1,
    );
    final ref = RegExp(
      r'(\w{24}) /\* PrivacyInfo\.xcprivacy \*/ = \{isa = PBXFileReference',
    ).firstMatch(project)!.group(1)!;
    final build = RegExp(
      r'(\w{24}) /\* PrivacyInfo\.xcprivacy in Resources \*/ = '
      r'\{isa = PBXBuildFile; fileRef = (\w{24}) /\* PrivacyInfo\.xcprivacy \*/; \};',
    ).firstMatch(project);
    expect(build, isNotNull);
    expect(build!.group(2), ref);
    final buildId = build.group(1)!;
    expect(buildId, isNot(ref));
    // No other object in the project has either id.
    expect(RegExp('\\b$ref /\\* (?!PrivacyInfo)').hasMatch(project), isFalse);
    expect(
      RegExp('\\b$buildId /\\* (?!PrivacyInfo)').hasMatch(project),
      isFalse,
    );

    // In the Runner group and in the Resources build phase.
    final group = RegExp(
      r'/\* Runner \*/ = \{\s*isa = PBXGroup;\s*children = \((.*?)\);',
      dotAll: true,
    ).firstMatch(project)!.group(1)!;
    expect(group, contains('$ref /* PrivacyInfo.xcprivacy */,'));
    final resources = RegExp(
      r'97C146EC1CF9000F007C117D /\* Resources \*/ = \{\s*isa = PBXResourcesBuildPhase;'
      r'.*?files = \((.*?)\);',
      dotAll: true,
    ).firstMatch(project)!.group(1)!;
    expect(
      resources,
      contains('$buildId /* PrivacyInfo.xcprivacy in Resources */,'),
    );
  });

  test('no tracking and no tracking domains', () {
    expect(
      RegExp(r'<key>NSPrivacyTracking</key>\s*<false/>').hasMatch(manifest),
      isTrue,
    );
    expect(
      RegExp(
        r'<key>NSPrivacyTrackingDomains</key>\s*<array/>',
      ).hasMatch(manifest),
      isTrue,
    );
    expect(
      RegExp(
        r'<key>NSPrivacyCollectedDataTypeTracking</key>\s*<true/>',
      ).hasMatch(manifest),
      isFalse,
    );
    final purposes = stringsAfter('NSPrivacyCollectedDataTypePurposes').toSet();
    expect(purposes, {
      'NSPrivacyCollectedDataTypePurposeAppFunctionality',
      'NSPrivacyCollectedDataTypePurposeAnalytics',
    });
  });

  test('the collected data is what the app sends to FitFlex', () {
    final types = RegExp(
      r'<key>NSPrivacyCollectedDataType</key>\s*<string>NSPrivacyCollectedDataType(\w+)</string>',
    ).allMatches(manifest).map((m) => m.group(1)!).toList();
    expect(types, [
      'Name',
      'EmailAddress',
      'PhoneNumber',
      'PhysicalAddress',
      'Health',
      'Fitness',
      'PaymentInfo',
      'PreciseLocation',
      'CoarseLocation',
      'Contacts',
      'EmailsOrTextMessages',
      'PhotosorVideos',
      'OtherUserContent',
      'UserID',
      'PurchaseHistory',
      'ProductInteraction',
      'OtherDataTypes',
    ]);
    // Every one is tied to the account, and none is used to track.
    expect(
      RegExp(
        r'<key>NSPrivacyCollectedDataTypeLinked</key>\s*<true/>',
      ).allMatches(manifest).length,
      types.length,
    );
    expect(
      RegExp(
        r'<key>NSPrivacyCollectedDataTypeTracking</key>\s*<false/>',
      ).allMatches(manifest).length,
      types.length,
    );
    // No device identifier leaves an iPhone: push tokens are Android only.
    expect(types, isNot(contains('DeviceID')));
    expect(
      File('lib/shared/push_service.dart').readAsStringSync(),
      contains('!kIsWeb && defaultTargetPlatform == TargetPlatform.android'),
    );
  });

  test('each required-reason API has its reason, and is really used', () {
    final apis = RegExp(
      r'<key>NSPrivacyAccessedAPIType</key>\s*<string>NSPrivacyAccessedAPICategory(\w+)</string>'
      r'\s*<key>NSPrivacyAccessedAPITypeReasons</key>\s*<array>\s*<string>([^<]+)</string>\s*</array>',
    ).allMatches(manifest);
    expect({for (final m in apis) m.group(1)!: m.group(2)!}, {
      'UserDefaults': 'CA92.1',
      'FileTimestamp': 'C617.1',
      'DiskSpace': 'E174.1',
    });
    // Disk space: the app's own Swift asks for free storage before it
    // downloads photos.
    expect(
      File('ios/Runner/AppDelegate.swift').readAsStringSync(),
      contains('volumeAvailableCapacityForImportantUsageKey'),
    );
    // User defaults and files in the app's own folders.
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('shared_preferences:'));
    expect(pubspec, contains('path_provider:'));
  });
}
