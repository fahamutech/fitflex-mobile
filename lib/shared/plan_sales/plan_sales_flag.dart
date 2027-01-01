import 'package:flutter/foundation.dart';

/// Build-time switch for the gym owner's page of plans sold in the app
/// (fitflex-functions docs/gym-plan-sales.md).
/// Off by default: `--dart-define=GYM_PLAN_SALES=true` turns it on. The server
/// has its own switch of the same name; with it off the page says it is not
/// available. This switch can never override the server.
const bool kGymPlanSales = bool.fromEnvironment('GYM_PLAN_SALES');

bool? _debugOverride;

/// Whether an owner's Earnings shows the way to the page in this build.
bool get gymPlanSalesEnabled => _debugOverride ?? kGymPlanSales;

/// Lets widget tests render both sides of the flag. Pass null to go back to
/// the build-time value.
@visibleForTesting
set debugGymPlanSalesOverride(bool? value) => _debugOverride = value;
