import 'package:flutter/foundation.dart';

import 'light_system_flag.dart';

bool? _debugOverride;

/// Whether the Activity tab shows "Today" and "Progress" as one section,
/// called Progress (owner 2026-12-31). It comes with Godliving's look
/// ([kLightSystemUi]); without it the two sections stay as they were.
bool get activityProgressMerged => _debugOverride ?? kLightSystemUi;

/// Lets widget tests render both sides. Pass null to go back to the
/// build-time value.
@visibleForTesting
set debugActivityProgressMergedOverride(bool? value) => _debugOverride = value;
