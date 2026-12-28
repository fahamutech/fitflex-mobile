// Links sent by SMS come back with "§" where the token had "_" (live test,
// 15 Dec 2026). repairSmsLinkToken puts the "_" back.
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/sms_link_token.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    '"§" raw or percent-encoded becomes "_"; other tokens are untouched',
    () {
      expect(repairSmsLinkToken('ab§cd'), 'ab_cd');
      expect(repairSmsLinkToken('ab%C2%A7cd%c2%a7ef'), 'ab_cd_ef');
      expect(repairSmsLinkToken('abcDEF123-_'), 'abcDEF123-_');
    },
  );

  test('the invalid-link help has English and a written Swahili draft', () {
    // Drafted 28 Dec 2026 and tagged TODO(sw-review) in i18n.dart; a native
    // speaker has not reviewed these yet.
    final slot = RegExp(r'\{[A-Za-z]+\}');
    Set<String?> slots(String s) => slot.allMatches(s).map((m) => m[0]).toSet();
    for (final k in ['events.claim.invalidAsk', 'friendInvite.invalidBody']) {
      final en = FFLocale.textOf('en', k);
      final sw = FFLocale.textOf('sw', k);
      expect(en, isNotNull, reason: k);
      expect(en, isNot(k), reason: k);
      expect(sw, isNotNull, reason: k);
      expect(sw!.trim(), isNotEmpty, reason: k);
      expect(sw, isNot(contains('[SW')), reason: k);
      expect(sw, isNot(en), reason: k);
      expect(slots(sw), slots(en!), reason: k);
    }
  });
}
