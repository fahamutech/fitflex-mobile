import 'package:flutter/foundation.dart';

/// Build-time switch for shop orders collected at a gym
/// (fitflex-functions docs/gym-parcels.md): the gym's Parcels page, and only
/// the gyms that hold parcels at checkout. Off by default:
/// `--dart-define=GYM_PARCELS=true` turns it on. The server has its own switch
/// of the same name, and this one can never override it. A buyer's code and
/// "the gym confirms" on a seller's order show whenever the server sends them.
const bool kGymParcels = bool.fromEnvironment('GYM_PARCELS');

bool? _debugOverride;

/// Whether this build has the gym's Parcels page.
bool get gymParcelsEnabled => _debugOverride ?? kGymParcels;

/// Lets widget tests render both sides of the flag. Pass null to go back to
/// the build-time value.
@visibleForTesting
set debugGymParcelsOverride(bool? value) => _debugOverride = value;
