import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../activity.dart';
import '../health_connect_flag.dart';
import '../health_source.dart';
import '../step_ledger.dart' show dayFromKey, dayKey;

/// Health Connect through `HealthConnectBridge.kt`. Android only, and only in
/// builds with HEALTH_CONNECT on.
class HealthConnectSource implements HealthSource {
  const HealthConnectSource();

  static const channel = MethodChannel('fitflex/health_connect');

  @override
  bool get isSupported =>
      healthConnectOn &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  Future<T?> _call<T>(String method, [Map<String, Object?>? args]) async {
    if (!isSupported) return null;
    try {
      return await channel.invokeMethod<T>(method, args);
    } on PlatformException catch (e) {
      debugPrint('[HealthConnect] $method failed: $e');
    } on MissingPluginException {
      debugPrint('[HealthConnect] not in this build');
    }
    return null;
  }

  @override
  Future<HealthStatus> status() async =>
      switch (await _call<String>('status')) {
        'available' => HealthStatus.available,
        'needs_update' => HealthStatus.needsUpdate,
        _ => HealthStatus.unavailable,
      };

  @override
  Future<bool> hasAccess() async => await _call<bool>('hasAccess') ?? false;

  @override
  Future<bool> requestAccess() async =>
      await _call<bool>('requestAccess') ?? false;

  @override
  Future<void> openSettings() => _call<bool>('openSettings');

  @override
  Future<List<HealthDay>?> days(DateTime from) async {
    final rows = await _call<List<Object?>>('days', {'from': dayKey(from)});
    return rows
        ?.whereType<Map>()
        .map<HealthDay>(
          (r) => (
            day: dayFromKey(r['day'] as String),
            steps: (r['steps'] as num?)?.toInt(),
            distanceKm: (r['distanceKm'] as num?)?.toDouble(),
          ),
        )
        .toList();
  }

  @override
  Future<List<HealthWorkout>?> workouts(DateTime from) async {
    final rows = await _call<List<Object?>>('workouts', {'from': dayKey(from)});
    return rows
        ?.whereType<Map>()
        .map<HealthWorkout>(
          (r) => (
            id: r['id'] as String,
            type: ActivityType.fromWire(r['type'] as String?),
            start: DateTime.fromMillisecondsSinceEpoch(r['start'] as int),
            minutes: (r['minutes'] as num).toDouble(),
            distanceKm: (r['distanceKm'] as num?)?.toDouble(),
            app: r['app'] as String? ?? '',
          ),
        )
        .toList();
  }
}
