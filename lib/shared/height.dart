// A member's height. It is always kept and sent in centimetres
// (`memberProfile.heightCm`); feet and inches are only another way to type
// and read it, so nothing on the server changes.
import 'package:shared_preferences/shared_preferences.dart';

enum HeightUnit { cm, ftIn }

const _cmPerInch = 2.54;

/// The heights the form takes. Wide enough for any member, and narrow enough
/// to catch a height typed in the wrong unit (1.8, 5.11 or 511 as "cm").
const minHeightCm = 60;
const maxHeightCm = 250;

bool isPossibleHeightCm(num cm) => cm >= minHeightCm && cm <= maxHeightCm;

/// Feet and inches as whole centimetres. An inch is longer than a centimetre,
/// so [feetInchesFromCm] always gives the same feet and inches back.
int cmFromFeetInches(int feet, int inches) =>
    ((feet * 12 + inches) * _cmPerInch).round();

/// To the nearest inch: 180 is (5, 11), 182.9 is (6, 0).
(int feet, int inches) feetInchesFromCm(num cm) {
  final total = (cm / _cmPerInch).round();
  return (total ~/ 12, total % 12);
}

/// `5'11"`
String formatFeetInches(num cm) {
  final (feet, inches) = feetInchesFromCm(cm);
  return '$feet\'$inches"';
}

/// "180 cm", "172.5 cm". No ".0".
String formatCmNumber(num cm) =>
    cm == cm.roundToDouble() ? cm.round().toString() : cm.toString();

/// The unit this device last used, so the member sees their own unit when
/// they come back to change their height.
class HeightUnitPreference {
  static const prefsKey = 'heightUnit';

  static Future<HeightUnit> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(prefsKey) == HeightUnit.ftIn.name
          ? HeightUnit.ftIn
          : HeightUnit.cm;
    } catch (_) {
      return HeightUnit.cm;
    }
  }

  static Future<void> save(HeightUnit unit) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, unit.name);
    } catch (_) {
      // Not saved; the choice still applies on this screen.
    }
  }
}
