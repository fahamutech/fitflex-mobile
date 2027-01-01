import '../activity.dart';
import '../activity_provider.dart';
import 'planned_activity_provider.dart';

/// Health Connect as a direct source for the Activity screens. Not built, and
/// not needed for watch data: `HealthSync` reads Health Connect through
/// `HealthConnectSource` and sends it to the server, and the screens read the
/// server (`ApiActivityProvider`), so challenges, goals and trainers see it
/// too.
///
/// If it is ever built: read Steps, Distance, ExerciseSession and active-minute
/// records; map exercise types to [ActivityType] and stamp
/// `source: device`. Daily steps come from Health Connect's aggregate API,
/// which de-duplicates across apps, not from summing sessions.
class HealthConnectProvider extends PlannedActivityProvider {
  const HealthConnectProvider();

  @override
  String get id => 'health_connect';

  @override
  DevicePlatform get platform => DevicePlatform.healthConnect;

  @override
  ActivityProviderKind get kind => ActivityProviderKind.healthConnect;

  @override
  Set<ActivityDataType> get supports => ActivityDataType.values.toSet();
}
