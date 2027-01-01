import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// Where this build gets its updates, set by each release workflow with
/// `--dart-define=APP_UPDATES=`: `testers` (Firebase App Distribution),
/// `play` or `app_store`. Anything else, and always on the web: no check and
/// no notice. See docs/app-update-notice.md.
const String kAppUpdates = String.fromEnvironment('APP_UPDATES');

/// A build newer than the one on this phone.
@immutable
class AppUpdate {
  const AppUpdate({required this.id, this.version, required this.page});

  /// Names this build for "Later": a newer one is offered again at once.
  final String id;

  /// As people see it, e.g. "1.0.5 (281)". Null when the store doesn't say.
  final String? version;

  /// The page this build is downloaded from.
  final Uri page;
}

/// One way of finding out about, and starting, an update.
abstract class AppUpdateSource {
  const AppUpdateSource();

  /// The i18n key that says what happens after "Update now".
  String get hint;

  /// The installed build, named the way [AppUpdate.version] is.
  String nameOf(PackageInfo installed) => installed.version;

  /// The newer build, or null. May throw: no answer means no notice.
  Future<AppUpdate?> newerThan(PackageInfo installed);

  /// Starts the update. False when nothing could be opened.
  Future<bool> start(AppUpdate update) =>
      launchUrl(update.page, mode: LaunchMode.externalApplication);
}

Future<Map<String, dynamic>> _readJson(http.Client client, Uri uri) async {
  final res = await client.get(uri).timeout(const Duration(seconds: 8));
  if (res.statusCode != 200) {
    throw http.ClientException('${res.statusCode}', uri);
  }
  return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
}

/// Android testers. Firebase has no open "newest build" address, so
/// distribute-android.yml writes the number of each build it sends out to
/// `testers.json` on the `app-version` branch.
class TestersUpdateSource extends AppUpdateSource {
  const TestersUpdateSource(this.client);
  final http.Client client;

  static final list = Uri.parse(
    'https://raw.githubusercontent.com/fahamutech/fitflex-mobile/app-version/testers.json',
  );

  /// Only Firebase's own page for this app, whatever the list says.
  static const _releases =
      'https://appdistribution.firebase.google.com/testerapps/'
      '1:318978253903:android:be3d05f90368b60545f63a/releases/';

  @override
  String get hint => 'update.hint.testers';

  @override
  String nameOf(PackageInfo installed) =>
      '${installed.version} (${installed.buildNumber})';

  @override
  Future<AppUpdate?> newerThan(PackageInfo installed) async {
    final newest = await _readJson(client, list);
    final build = newest['build'] as int;
    final version = newest['version'] as String;
    final release = newest['release'] as String;
    if (build <= int.parse(installed.buildNumber) ||
        !RegExp(r'^\d+(\.\d+){1,3}$').hasMatch(version) ||
        !RegExp(r'^[a-z0-9]+$').hasMatch(release)) {
      return null;
    }
    return AppUpdate(
      id: 'testers-$build',
      version: '$version ($build)',
      page: Uri.parse('$_releases$release'),
    );
  }
}

/// Google Play says itself when this person can have a newer build
/// (PlayUpdates.kt), and installs it without leaving the app.
class PlayUpdateSource extends AppUpdateSource {
  const PlayUpdateSource();

  static const _channel = MethodChannel('fitflex/play_updates');

  @override
  String get hint => 'update.hint.play';

  @override
  Future<AppUpdate?> newerThan(PackageInfo installed) async {
    final code = await _channel.invokeMethod<int>('newerBuild');
    if (code == null) return null;
    return AppUpdate(
      id: 'play-$code',
      page: Uri.parse(
        'https://play.google.com/store/apps/details?id=${installed.packageName}',
      ),
    );
  }

  @override
  Future<bool> start(AppUpdate update) async {
    try {
      // True also when the person backs out of Play's screen: their choice.
      if (await _channel.invokeMethod<bool>('start') ?? false) return true;
    } catch (_) {
      // Falls through to the store page.
    }
    return super.start(update);
  }
}

/// The App Store's public lookup. TestFlight tells its own testers about new
/// builds; they see this only when the store is ahead of their build.
class AppStoreUpdateSource extends AppUpdateSource {
  const AppStoreUpdateSource(this.client);
  final http.Client client;

  static const _appId = '6828055385';
  static final lookup = Uri.parse(
    'https://itunes.apple.com/lookup?id=$_appId&country=tz',
  );

  @override
  String get hint => 'update.hint.appStore';

  @override
  Future<AppUpdate?> newerThan(PackageInfo installed) async {
    final results = (await _readJson(client, lookup))['results'] as List;
    if (results.isEmpty) return null; // Not in the store yet.
    final version = (results.first as Map)['version'] as String;
    if (!isNewerVersion(version, installed.version)) return null;
    return AppUpdate(
      id: 'app-store-$version',
      version: version,
      page: Uri.parse('https://apps.apple.com/app/id$_appId'),
    );
  }
}

/// Whether version name [a] comes after [b]: 1.0.10 is after 1.0.9.
bool isNewerVersion(String a, String b) {
  List<int> parts(String v) => v.trim().split('.').map(int.parse).toList();
  final x = parts(a), y = parts(b);
  for (var i = 0; i < x.length || i < y.length; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d > 0;
  }
  return false;
}

/// Decides when to look for a newer build and when to speak of it.
class AppUpdates {
  AppUpdates(this.source, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final AppUpdateSource source;
  final DateTime Function() _now;

  /// Coming back to the app asks again, at most this often.
  static const Duration checkEvery = Duration(hours: 1);

  /// How long a build stays quiet once it has been offered.
  static const Duration quietFor = Duration(hours: 24);

  static const _kOffered = 'ff.update.offered';
  static const _kOfferedAt = 'ff.update.offeredAt';

  static final AppUpdates? _ofBuild = kIsWeb
      ? null
      : switch (kAppUpdates) {
          'testers' => AppUpdates(TestersUpdateSource(http.Client())),
          'play' => AppUpdates(const PlayUpdateSource()),
          'app_store' => AppUpdates(AppStoreUpdateSource(http.Client())),
          _ => null,
        };
  static AppUpdates? _debugOverride;

  /// Null in a build that doesn't look for updates.
  static AppUpdates? get instance => _debugOverride ?? _ofBuild;

  @visibleForTesting
  static set debugOverride(AppUpdates? value) => _debugOverride = value;

  DateTime? _checkedAt;
  AppUpdate? _found;

  /// The build to offer now, or null: up to date, offered within
  /// [quietFor], or no answer (offline included).
  Future<AppUpdate?> due() async {
    final now = _now();
    final last = _checkedAt;
    try {
      if (last == null || now.difference(last).abs() >= checkEvery) {
        _found = await source.newerThan(await PackageInfo.fromPlatform());
        // Only after an answer: offline, the next time asks again.
        _checkedAt = now;
      }
      final found = _found;
      if (found == null) return null;
      final prefs = await SharedPreferences.getInstance();
      final at = prefs.getInt(_kOfferedAt);
      final quiet =
          prefs.getString(_kOffered) == found.id &&
          at != null &&
          now.difference(DateTime.fromMillisecondsSinceEpoch(at)).abs() <
              quietFor;
      return quiet ? null : found;
    } catch (error) {
      debugPrint('Update check unavailable: $error');
      return null;
    }
  }

  /// [update] is on the screen now: quiet about it for [quietFor].
  Future<void> offered(AppUpdate update) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kOffered, update.id);
    await prefs.setInt(_kOfferedAt, _now().millisecondsSinceEpoch);
  }
}
