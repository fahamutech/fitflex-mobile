import 'package:flutter/foundation.dart';

/// Build-time switch for FitFlex Rewards (M5,
/// docs/design/rewards-m5-member-experience.md). Off by default:
/// `--dart-define=LOYALTY_REWARDS=true` turns it on. The server has its own
/// flags (`LOYALTY`, `LOYALTY_ENROLMENT`); with them off every route answers
/// 404 `feature_disabled` and Rewards stays hidden. This switch can never
/// override the server.
const bool kLoyaltyRewards = bool.fromEnvironment('LOYALTY_REWARDS');

bool? _debugOverride;

/// Whether Rewards is on in this build.
bool get loyaltyRewardsEnabled => _debugOverride ?? kLoyaltyRewards;

/// Lets widget tests render both sides of the flag. Pass null to go back to
/// the build-time value.
@visibleForTesting
set debugLoyaltyRewardsOverride(bool? value) => _debugOverride = value;
