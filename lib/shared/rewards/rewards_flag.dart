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

/// M6c build switch for using rewards in the app (codes, confirmation,
/// problems and appeals; docs/design/rewards-m6c-member-redemption.md). Off
/// by default: `--dart-define=LOYALTY_REDEMPTION=true` turns it on, and only
/// together with [kLoyaltyRewards]. The server keeps its own switches
/// (`LOYALTY_REDEEM`, `LOYALTY_REDEMPTION_CORRECTIONS`); this one can never
/// override them.
const bool kLoyaltyRedemption = bool.fromEnvironment('LOYALTY_REDEMPTION');

bool? _redemptionOverride;

/// Whether the M6c screens are on in this build.
bool get loyaltyRedemptionEnabled =>
    loyaltyRewardsEnabled && (_redemptionOverride ?? kLoyaltyRedemption);

/// Lets widget tests render both sides of the flag. Pass null to go back to
/// the build-time value.
@visibleForTesting
set debugLoyaltyRedemptionOverride(bool? value) => _redemptionOverride = value;

/// M6d build switch for giving rewards at the gym (partner app: scan, confirm,
/// history, correction requests and cases;
/// docs/design/rewards-m6d-partner-redemption.md). Off by default:
/// `--dart-define=LOYALTY_PARTNER_REDEMPTION=true` turns it on, and only
/// together with [kLoyaltyRewards]. Independent of the member switch
/// ([kLoyaltyRedemption]). The server keeps its own switches and its own
/// permission checks; this one can never override them.
const bool kLoyaltyPartnerRedemption = bool.fromEnvironment(
  'LOYALTY_PARTNER_REDEMPTION',
);

bool? _partnerOverride;

/// Whether the M6d partner screens are on in this build.
bool get loyaltyPartnerRedemptionEnabled =>
    loyaltyRewardsEnabled && (_partnerOverride ?? kLoyaltyPartnerRedemption);

/// Lets widget tests render both sides of the flag. Pass null to go back to
/// the build-time value.
@visibleForTesting
set debugLoyaltyPartnerRedemptionOverride(bool? value) =>
    _partnerOverride = value;

/// M7-5 build switch for partner campaign management in the app (dashboard,
/// builder, handover, operations, staff permissions and notices;
/// docs/design/rewards-m7-5-mobile-campaigns.md). Off by default:
/// `--dart-define=LOYALTY_PARTNER_CAMPAIGNS=true` turns it on, and only
/// together with [kLoyaltyRewards]. Independent of redemption
/// ([kLoyaltyPartnerRedemption]). The server keeps its own switches
/// (`LOYALTY`, `LOYALTY_CAMPAIGNS`) and its own permission checks; this one
/// can never override them.
const bool kLoyaltyPartnerCampaigns = bool.fromEnvironment(
  'LOYALTY_PARTNER_CAMPAIGNS',
);

bool? _campaignsOverride;

/// Whether the M7-5 partner campaign screens are on in this build.
bool get loyaltyPartnerCampaignsEnabled =>
    loyaltyRewardsEnabled && (_campaignsOverride ?? kLoyaltyPartnerCampaigns);

/// Lets widget tests render both sides of the flag. Pass null to go back to
/// the build-time value.
@visibleForTesting
set debugLoyaltyPartnerCampaignsOverride(bool? value) =>
    _campaignsOverride = value;
