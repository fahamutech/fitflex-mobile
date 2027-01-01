import 'activity.dart';

/// Whether the phone's health store can be read.
enum HealthStatus {
  available,

  /// The store has to be installed or updated first (Android 13 and below).
  needsUpdate,

  /// Not on this phone (Android 8 and below, or a work profile).
  unavailable,
}

/// One local day's totals, as the health store adds them up.
typedef HealthDay = ({DateTime day, int? steps, double? distanceKm});

/// One workout a watch app saved.
typedef HealthWorkout = ({
  String id,
  ActivityType type,
  DateTime start,
  double minutes,
  double? distanceKm,

  /// The package name of the app that saved it.
  String app,
});

/// The phone's health store (Health Connect), where watch apps put steps and
/// workouts. It only reads. A list is null when it couldn't be read (access
/// withdrawn, store busy), which is not the same as empty.
abstract interface class HealthSource {
  bool get isSupported;

  Future<HealthStatus> status();

  /// Whether the member allows at least one kind of reading.
  Future<bool> hasAccess();

  /// Shows the store's permission screen. Returns whether anything is allowed.
  Future<bool> requestAccess();

  /// Opens the store's own settings, or its store page when it's missing.
  Future<void> openSettings();

  /// Each local day from [from] to now.
  Future<List<HealthDay>?> days(DateTime from);

  Future<List<HealthWorkout>?> workouts(DateTime from);
}
