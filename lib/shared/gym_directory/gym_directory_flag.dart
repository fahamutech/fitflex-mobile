import 'package:flutter/foundation.dart';

/// Build-time switch for gyms that are listed for information only and are
/// not FitFlex partners (docs/design/listed-gyms.md).
/// Off by default: `--dart-define=GYM_DIRECTORY_MEMBER=true` turns it on. The
/// server has its own switch (`GYM_DIRECTORY_PUBLIC`); with it off the list
/// answers 404 `feature_disabled` and the app shows nothing. This switch can
/// never override the server.
const bool kGymDirectoryMember = bool.fromEnvironment('GYM_DIRECTORY_MEMBER');

bool? _debugOverride;

/// Whether listed gyms are on in this build.
bool get gymDirectoryMemberEnabled => _debugOverride ?? kGymDirectoryMember;

/// Lets widget tests render both sides of the flag. Pass null to go back to
/// the build-time value.
@visibleForTesting
set debugGymDirectoryMemberOverride(bool? value) => _debugOverride = value;
