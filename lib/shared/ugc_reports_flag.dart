import 'package:flutter/foundation.dart';

/// Build-time switch for the "Report" control on reviews and enquiry
/// conversations (App Store guideline 1.2). Off by default:
/// `--dart-define=UGC_REPORTS=true` turns it on. The backend also needs
/// `UGC_REPORTS_EXTENDED`; with that off it refuses these reports and the
/// person is told the report could not be sent.
const bool kUgcReports = bool.fromEnvironment('UGC_REPORTS');

bool? _debugOverride;

/// Whether the Report control is on in this build.
bool get ugcReportsEnabled => _debugOverride ?? kUgcReports;

/// Lets widget tests render both sides of the flag. Pass null to go back to
/// the build-time value.
@visibleForTesting
set debugUgcReportsOverride(bool? value) => _debugOverride = value;
