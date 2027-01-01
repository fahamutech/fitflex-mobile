import 'package:flutter/foundation.dart';

/// Build-time switch for sending a recorded run to the member's own Strava
/// (fitflex-functions docs/strava-send.md).
/// Off by default: `--dart-define=STRAVA_SEND=true` turns it on. The server
/// has its own switch of the same name; with it off nothing shows here
/// either.
const bool kStravaSend = bool.fromEnvironment('STRAVA_SEND');

bool? _debugOverride;

bool get stravaSendOn => _debugOverride ?? kStravaSend;

/// Lets widget tests render both sides of the switch. Null goes back to the
/// build-time value.
@visibleForTesting
set debugStravaSendOverride(bool? value) => _debugOverride = value;
