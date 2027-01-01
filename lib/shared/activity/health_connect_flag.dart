import 'package:flutter/foundation.dart';

/// Build-time switch for reading watch data from Health Connect on Android
/// (docs/device-integration.md). Off by default:
/// `--dart-define=HEALTH_CONNECT=true` turns it on.
///
/// The same switch decides what Gradle packages: without it the Android app
/// carries no Health Connect library and no health permission, and nothing
/// about it shows in the app. On iPhone and the web it does nothing.
const bool kHealthConnect = bool.fromEnvironment('HEALTH_CONNECT');

bool? _debugOverride;

bool get healthConnectOn => _debugOverride ?? kHealthConnect;

/// Lets tests render both sides of the switch. Null goes back to the
/// build-time value.
@visibleForTesting
set debugHealthConnectOverride(bool? value) => _debugOverride = value;
