// FBS-1.0b: a released staff member added back says the typed PIN was not
// used, and the new server refusals have their own words instead of the
// generic error.
import 'package:fitflexmobile/screens/owner/owner_staff_page.dart';
import 'package:fitflexmobile/screens/owner/owner_trainers_page.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<BuildContext> _context(WidgetTester tester) async {
  late BuildContext ctx;
  await tester.pumpWidget(
    FFLocaleScope(
      notifier: FFLocale(),
      child: MaterialApp(
        home: Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox();
          },
        ),
      ),
    ),
  );
  return ctx;
}

void main() {
  test('a reinstated answer is recognised; a plain create is not', () {
    expect(
      staffWasReinstated({
        'staff': {'id': 'st-9', 'reinstated': true},
      }),
      isTrue,
    );
    expect(
      staffWasReinstated({
        'staff': {'id': 'st-9'},
      }),
      isFalse,
    );
    // The usual answer for a new account is the row itself.
    expect(staffWasReinstated({'id': 'st-9', 'reinstated': true}), isFalse);
    expect(staffWasReinstated({}), isFalse);
  });

  testWidgets('a staff member shared with another owner: the edit refusal '
      'says why', (tester) async {
    final ctx = await _context(tester);
    final message = staffApiErrorMessage(
      ctx,
      ApiException(409, {'error': 'staff_shared_with_other_owner'}),
    );
    expect(message, ctx.tr('staff.errSharedWithOtherOwner'));
    expect(message, contains('also works at a gym owned by someone else'));
    expect(message, isNot(ctx.tr('owner.errorGeneric')));
  });

  testWidgets('a trainer no longer at the owner\'s gyms: the removal refusal '
      'says so', (tester) async {
    final ctx = await _context(tester);
    final message = ownerTrainerApiErrorMessage(
      ctx,
      ApiException(403, {'error': 'trainer_not_at_your_gym'}),
    );
    expect(message, 'This trainer no longer works at any of your gyms.');
  });

  testWidgets('the reinstated notice says the typed PIN was not used', (
    tester,
  ) async {
    final ctx = await _context(tester);
    expect(
      ctx.tr('staff.reinstated'),
      contains('the PIN you typed was not used'),
    );
  });

  test('every new key has a written Swahili draft, not a marker', () {
    // Drafted 28 Dec 2026 and tagged TODO(sw-review) in i18n.dart; a native
    // speaker has not reviewed these yet.
    for (final key in [
      'staff.reinstated',
      'staff.errSharedWithOtherOwner',
      'owner.errTrainerNotAtYourGym',
    ]) {
      final en = FFLocale.textOf('en', key);
      final sw = FFLocale.textOf('sw', key);
      expect(en, isNotNull, reason: key);
      expect(sw, isNotNull, reason: key);
      expect(sw!.trim(), isNotEmpty, reason: key);
      expect(sw, isNot(contains('[SW')), reason: key);
      expect(sw, isNot(en), reason: key);
    }
  });
}
