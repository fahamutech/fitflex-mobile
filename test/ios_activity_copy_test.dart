import 'package:fitflexmobile/screens/member/widgets/activity_widgets.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Health Connect is an Android product. App Store review reads what the
// iPhone build says (guideline 2.3), so iPhone gets its own wording, which
// names no other platform and promises nothing.

const _keys = [
  'activity.getStarted.body',
  'origin.deviceBody',
  'origin.noDevicesYet',
];

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('only iPhone gets the iPhone wording', () {
    for (final p in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = p;
      for (final k in _keys) {
        expect(
          deviceCopyKey(k),
          p == TargetPlatform.iOS ? '$k.ios' : k,
          reason: '$p $k',
        );
      }
    }
  });

  test('the iPhone wording names no Android or unbuilt product', () {
    for (final lang in ['en', 'sw']) {
      for (final k in _keys) {
        final text = FFLocale.textOf(lang, '$k.ios')!;
        expect(text, isNot(contains('Health Connect')), reason: '$lang $k');
        expect(text, isNot(contains('Apple Health')), reason: '$lang $k');
        expect(text, isNot(contains('Android')), reason: '$lang $k');
      }
    }
    expect(
      FFLocale.textOf('en', 'activity.getStarted.body.ios'),
      contains('not available on iPhone yet'),
    );
    expect(
      FFLocale.textOf('en', 'origin.noDevicesYet.ios'),
      isNot(contains('coming')),
    );
  });

  testWidgets('an iPhone member with no activity is not told about Android', (
    tester,
  ) async {
    Future<void> show() async {
      await tester.pumpWidget(
        FFLocaleScope(
          notifier: FFLocale(),
          child: const MaterialApp(
            home: Scaffold(body: ActivityGetStartedCard(showAction: false)),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await show();
      expect(find.textContaining('Health Connect'), findsNothing);
      expect(
        find.textContaining('not available on iPhone yet'),
        findsOneWidget,
      );
      // Android keeps the wording it had.
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await show();
      expect(
        find.textContaining('Connecting Health Connect is coming'),
        findsOneWidget,
      );
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
