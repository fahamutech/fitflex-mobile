// An owner whose claim is approved adds photos and prices before FitFlex starts
// the gym's set-up. What was not saved is said, never passed off as saved.

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fitflexmobile/screens/owner/owner_shell.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/api_error_message.dart';
import 'package:fitflexmobile/shared/i18n.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a full save and an older server say the gym is updated', () {
    expect(gymSavedMessageKey({'id': 'g1'}), 'owner.gymUpdated');
    expect(gymSavedMessageKey({'notSaved': <String>[]}), 'owner.gymUpdated');
  });

  test('a name or place FitFlex keeps is named, in both languages', () {
    final key = gymSavedMessageKey({
      'notSaved': ['name'],
    });
    for (final (lang, words) in [('en', 'name and place'), ('sw', 'Jina')]) {
      final text = (FFLocale()..set(Locale(lang))).t(key);
      expect(text, contains(words));
      expect(text, isNot(contains('[SW')));
    }
  });

  test('a gym that is not confirmed yet has its own sentence', () {
    for (final (lang, words) in [
      ('en', 'has not finished confirming'),
      ('sw', 'bado haijamaliza kuthibitisha'),
    ]) {
      final text = apiErrorMessage(
        FFLocale()..set(Locale(lang)),
        ApiException(409, {'error': 'gym_not_active_yet'}),
      );
      expect(text, contains(words));
    }
  });
}
