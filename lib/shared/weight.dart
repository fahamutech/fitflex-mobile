// A member's body weight. It is always kept and sent in kilograms
// (`memberProfile.weightKg`); pounds are only another way to type and read it.
import 'package:shared_preferences/shared_preferences.dart';

enum WeightUnit { kg, lbs }

const _kgPerPound = 0.45359237;

/// The weights the form takes: the range the calorie estimate uses
/// (`runCalories`), so a weight that saves is a weight that counts.
const minWeightKg = 25;
const maxWeightKg = 300;

bool isPossibleWeightKg(num kg) => kg >= minWeightKg && kg <= maxWeightKg;

/// Kilograms to one decimal. That is finer than a pound, so
/// [poundsFromKg] always gives the same whole pounds back.
num kgFromPounds(num pounds) => (pounds * _kgPerPound * 10).round() / 10;

/// To the nearest whole pound.
int poundsFromKg(num kg) => (kg / _kgPerPound).round();

/// "74", "74.5". No ".0".
String formatKgNumber(num kg) =>
    kg == kg.roundToDouble() ? kg.round().toString() : kg.toString();

/// The unit this device last used for body weight.
class WeightUnitPreference {
  static const prefsKey = 'weightUnit';

  static Future<WeightUnit> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(prefsKey) == WeightUnit.lbs.name
          ? WeightUnit.lbs
          : WeightUnit.kg;
    } catch (_) {
      return WeightUnit.kg;
    }
  }

  static Future<void> save(WeightUnit unit) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, unit.name);
    } catch (_) {
      // Not saved; the choice still applies on this screen.
    }
  }
}
