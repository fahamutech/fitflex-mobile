import 'package:fitflexmobile/screens/owner/owner_qr_scanner_page.dart';
import 'package:fitflexmobile/shared/gym_passes/gym_passes_flag.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('server gym selection requirement is shown even before gyms load', () {
    expect(
      ownerScanNeedsGymSelection(
        verifyResult: {'requiresGymSelection': true},
        gyms: const [],
        selectedGymId: null,
      ),
      true,
    );
  });

  test('selected gym satisfies gym selection requirement', () {
    expect(
      ownerScanNeedsGymSelection(
        verifyResult: {'requiresGymSelection': true},
        gyms: const [
          {'id': 'gym-1', 'name': 'Gym 1'},
        ],
        selectedGymId: 'gym-1',
      ),
      false,
    );
  });

  test('multiple owner gyms require selection when no gym is selected', () {
    expect(
      ownerScanNeedsGymSelection(
        verifyResult: {'requiresGymSelection': false},
        gyms: const [
          {'id': 'gym-1', 'name': 'Gym 1'},
          {'id': 'gym-2', 'name': 'Gym 2'},
        ],
        selectedGymId: null,
      ),
      true,
    );
  });

  group('custom pass at the door', () {
    setUp(() => debugGymCustomPassesOverride = true);
    tearDown(() => debugGymCustomPassesOverride = null);

    test(
      'the pass comes from the verify answer; absent, null or malformed means no pass',
      () {
        expect(
          ownerScanPass({
            'pass': {'name': 'Pair Pass', 'category': 'couples'},
          })?['name'],
          'Pair Pass',
        );
        expect(ownerScanPass({'pass': null}), isNull);
        expect(ownerScanPass({'eligible': true}), isNull);
        expect(ownerScanPass({'pass': 'x'}), isNull);
        expect(ownerScanPass(null), isNull);
      },
    );

    test('an unnamed pass falls back to the generic label', () {
      expect(ownerScanPassName({'name': 'Pair Pass'}, 'Gym pass'), 'Pair Pass');
      expect(ownerScanPassName({'name': null}, 'Gym pass'), 'Gym pass');
      expect(ownerScanPassName({'name': '  '}, 'Gym pass'), 'Gym pass');
      expect(ownerScanPassName({}, 'Gym pass'), 'Gym pass');
    });
  });

  group('the door answer is seen before it is read', () {
    Future<void> show(
      WidgetTester tester,
      Widget child, {
      String lang = 'sw',
      double scale = 1,
    }) => tester.pumpWidget(
      FFLocaleScope(
        notifier: FFLocale()..set(Locale(lang)),
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(body: Center(child: child)),
          ),
        ),
      ),
    );

    testWidgets('allowed in: a big tick and one word', (tester) async {
      await show(tester, const OwnerScanVerdict(eligible: true));
      expect(find.byKey(const Key('owner-scan-tick')), findsOneWidget);
      expect(find.byKey(const Key('owner-scan-cross')), findsNothing);
      expect(find.text('Anaruhusiwa'), findsOneWidget);
      expect(find.byKey(const Key('owner-scan-reason')), findsNothing);
    });

    testWidgets('turned away: an X, one word and why', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await show(
        tester,
        const OwnerScanVerdict(eligible: false, reason: 'No active pass'),
        lang: 'en',
        scale: 1.6,
      );
      expect(find.byKey(const Key('owner-scan-cross')), findsOneWidget);
      expect(find.byKey(const Key('owner-scan-tick')), findsNothing);
      expect(find.text('Not allowed in'), findsOneWidget);
      expect(find.text('No active pass'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
