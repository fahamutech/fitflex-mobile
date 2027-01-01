import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../api_client.dart';
import 'activity.dart';
import 'health_source.dart';
import 'phone_steps.dart' show PrefsStepStore, StepStore;
import 'step_ledger.dart';

/// Bringing in what the member's watch recorded, through Health Connect.
///
/// Off until the member turns it on, which opens Health Connect's own
/// permission screen. While on, FitFlex reads when the app opens and every
/// few minutes while it's open. There is no background reading: the watch's
/// app keeps the data in Health Connect, so nothing is lost in between.
///
/// What is sent to the server, as `source: device`, `devicePlatform:
/// health_connect`:
/// - each day's steps and distance (`steps:yyyy-mm-dd`). The server keeps one
///   record a day across this and the phone's own counter, the higher count;
/// - each workout with its minutes and, when measured, its distance. A
///   workout's distance is taken out of that day's, so it counts once.
///
/// It starts from the day it's turned on, like phone counting: older days
/// aren't brought in. Turning it off stops reading; what was added stays.
class HealthSync extends ChangeNotifier {
  HealthSync({required this.source, StepStore? store, DateTime Function()? now})
    : store = store ?? PrefsStepStore(),
      _now = now ?? DateTime.now;

  final HealthSource source;
  final StepStore store;
  final DateTime Function() _now;

  static const platform = 'health_connect';
  static const _sinceKey = 'health_connect_since';
  static const _sentKey = 'health_connect_sent_v1';

  /// Days read again on each pass: a watch can hand over its data late.
  static const lookBackDays = 7;

  /// Time between passes while the app is open.
  static const interval = Duration(minutes: 5);

  /// The server takes 62 records at a time.
  static const _batch = 50;

  DateTime? _since;
  DateTime? _lastRead;
  bool _loaded = false;
  bool _refused = false;
  bool _syncing = false;
  HealthStatus _status = HealthStatus.unavailable;

  bool get supported =>
      source.isSupported && _status != HealthStatus.unavailable;
  bool get enabled => _since != null;
  bool get loaded => _loaded;
  bool get needsUpdate => _status == HealthStatus.needsUpdate;

  /// The member said no. Android stops asking after two, so the way in is
  /// then Health Connect's settings.
  bool get refused => _refused;

  /// When Health Connect was last read, this time the app is open.
  DateTime? get lastRead => _lastRead;

  Future<void> load() async {
    if (source.isSupported) {
      _status = await source.status();
      final since = await store.read(_sinceKey);
      if (since != null && since.isNotEmpty) _since = dayFromKey(since);
      // Access withdrawn in Health Connect, or Health Connect removed.
      if (enabled && !await _canRead()) await _turnOff();
    }
    _loaded = true;
    notifyListeners();
  }

  /// Turns it on. Returns whether it's now on.
  Future<bool> enable() async {
    if (!source.isSupported) return false;
    _status = await source.status();
    final ok =
        _status == HealthStatus.available &&
        (await source.hasAccess() || await source.requestAccess());
    _refused = !ok && _status == HealthStatus.available;
    if (ok && _since == null) {
      _since = _dayOf(_now());
      await store.write(_sinceKey, dayKey(_since!));
    }
    notifyListeners();
    return ok;
  }

  Future<void> disable() async {
    await _turnOff();
    notifyListeners();
  }

  /// On sign-out: stop, and forget what was sent, so the next person to sign
  /// in on this phone doesn't inherit it.
  Future<void> forget() async {
    await _turnOff();
    await store.write(_sentKey, '{}');
    notifyListeners();
  }

  Future<void> openSettings() => source.openSettings();

  Future<bool> _canRead() async =>
      _status == HealthStatus.available && await source.hasAccess();

  Future<void> _turnOff() async {
    _since = null;
    _lastRead = null;
    _refused = false;
    await store.write(_sinceKey, '');
  }

  /// Reads Health Connect and sends what's new. Returns true when the server
  /// got something, so the caller can refresh activity. Passes closer than
  /// [interval] are skipped unless [force]d.
  Future<bool> sync(ApiClient api, {bool force = false}) async {
    final now = _now();
    final since = _since;
    if (since == null || _syncing) return false;
    if (!force && _lastRead != null && now.difference(_lastRead!) < interval) {
      return false;
    }
    _syncing = true;
    try {
      if (!await _canRead()) {
        await _turnOff();
        notifyListeners();
        return false;
      }
      final oldest = DateTime(now.year, now.month, now.day - lookBackDays + 1);
      final from = since.isAfter(oldest) ? since : oldest;
      final days = await source.days(from);
      final workouts = await source.workouts(from);
      // Couldn't be read: leave everything for the next pass. Sending days
      // without their workouts would count distance twice.
      if (days == null || workouts == null || _since == null) return false;
      _lastRead = now;
      notifyListeners();

      final sent = await _sent();
      final records = healthRecords(
        days: days,
        workouts: workouts,
        sent: sent.keys.toSet(),
      );
      final news = [
        for (final r in records)
          if (sent[r['externalId']]?.$2 != jsonEncode(r)) r,
      ];
      var changed = false;
      for (var i = 0; i < news.length; i += _batch) {
        final batch = news.sublist(i, math.min(i + _batch, news.length));
        await api.syncDeviceActivities(batch);
        changed = true;
        for (final r in batch) {
          sent[r['externalId'] as String] = (dayKey(now), jsonEncode(r));
        }
        await _saveSent(sent, now);
      }
      return changed;
    } catch (e) {
      // Offline or signed out: the next pass sends it.
      debugPrint('[HealthSync] upload failed: $e');
      return false;
    } finally {
      _syncing = false;
    }
  }

  /// What the server already has: record id → (day sent, the record). Only
  /// changes are sent, so a workout the member deletes in FitFlex isn't put
  /// back by the next pass.
  Future<Map<String, (String, String)>> _sent() async {
    try {
      final raw = jsonDecode(await store.read(_sentKey) ?? '{}') as Map;
      return {
        for (final e in raw.entries)
          e.key as String: (
            (e.value as List)[0] as String,
            (e.value as List)[1] as String,
          ),
      };
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveSent(Map<String, (String, String)> sent, DateTime now) {
    final oldest = dayKey(DateTime(now.year, now.month, now.day - 30));
    sent.removeWhere((_, v) => v.$1.compareTo(oldest) < 0);
    return store.write(
      _sentKey,
      jsonEncode({
        for (final e in sent.entries) e.key: [e.value.$1, e.value.$2],
      }),
    );
  }
}

DateTime _dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

double _km(double v) => (v * 100).round() / 100;

/// What Health Connect holds, as records for `POST /me/device-activities`.
/// Values are as read; anything the server would refuse is left out.
/// [sent] are the ids it already has.
List<Map<String, dynamic>> healthRecords({
  required List<HealthDay> days,
  required List<HealthWorkout> workouts,
  Set<String> sent = const {},
}) {
  final kept = withoutCopies([
    for (final w in workouts)
      if (w.minutes >= 1 && w.minutes <= 24 * 60 && w.id.isNotEmpty) w,
  ], sent: sent);
  bool plausible(double? km) => km != null && km > 0 && km <= 500;
  return [
    for (final d in days)
      if ((d.steps ?? 0) > 0)
        {
          'devicePlatform': HealthSync.platform,
          'externalId': 'steps:${dayKey(d.day)}',
          'type': ActivityType.walking.wire,
          'startedAt': d.day.toUtc().toIso8601String(),
          'steps': math.min(d.steps!, maxDailySteps),
          if (plausible(d.distanceKm))
            'distanceKm': _km(
              math.max(
                0,
                d.distanceKm! -
                    kept
                        .where((w) => _dayOf(w.start) == d.day)
                        .where((w) => plausible(w.distanceKm))
                        .fold(0.0, (sum, w) => sum + w.distanceKm!),
              ),
            ),
        },
    for (final w in kept)
      {
        'devicePlatform': HealthSync.platform,
        'externalId': w.id,
        'type': w.type.wire,
        'startedAt': w.start.toUtc().toIso8601String(),
        'durationMinutes': w.minutes.round(),
        if (plausible(w.distanceKm)) 'distanceKm': _km(w.distanceKm!),
        'deviceName': ?healthAppName(w.app),
      },
  ];
}

/// The same workout often arrives twice: from the watch's app, and from an
/// app it shares with (Strava, say). Two workouts from different apps that
/// overlap for more than half of the shorter one are the same; the one the
/// server already has stays, otherwise the longer.
List<HealthWorkout> withoutCopies(
  List<HealthWorkout> workouts, {
  Set<String> sent = const {},
}) {
  final order = [...workouts]
    ..sort((a, b) {
      final known =
          (sent.contains(b.id) ? 1 : 0) - (sent.contains(a.id) ? 1 : 0);
      if (known != 0) return known;
      final longer = b.minutes.compareTo(a.minutes);
      return longer != 0 ? longer : a.id.compareTo(b.id);
    });
  double end(HealthWorkout w) =>
      w.start.millisecondsSinceEpoch / 60000 + w.minutes;
  double overlap(HealthWorkout a, HealthWorkout b) =>
      math.min(end(a), end(b)) -
      math.max(
        a.start.millisecondsSinceEpoch / 60000,
        b.start.millisecondsSinceEpoch / 60000,
      );
  final kept = <HealthWorkout>[];
  for (final w in order) {
    final copy = kept.any(
      (k) =>
          k.app != w.app && overlap(k, w) > math.min(k.minutes, w.minutes) / 2,
    );
    if (!copy) kept.add(w);
  }
  return kept..sort((a, b) => a.start.compareTo(b.start));
}

/// The name people know a watch app by; null when FitFlex doesn't know it
/// (the record then says just "Health Connect").
String? healthAppName(String package) => const {
  'com.garmin.android.apps.connectmobile': 'Garmin',
  'com.sec.android.app.shealth': 'Samsung Health',
  'com.fitbit.FitbitMobile': 'Fitbit',
  'com.huami.watch.hmwatchmanager': 'Amazfit',
  'com.xiaomi.wearable': 'Mi Fitness',
  'com.mi.health': 'Mi Fitness',
  'com.strava': 'Strava',
}[package];
