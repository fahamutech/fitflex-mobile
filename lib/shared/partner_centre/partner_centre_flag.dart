import 'package:flutter/foundation.dart';

/// Build-time switch for the partner "Plans & billing" centre (partner
/// monetisation P6). Off by default: `--dart-define=PARTNER_COMMERCIAL_CENTRE=true`
/// shows the entry on the owner, trainer and vendor homes and adds the route.
/// The server switch PARTNER_COMMERCIAL_CENTRE decides again on every call;
/// this build switch grants nothing. TEST data only: nothing charges anyone.
const bool kPartnerCommercialCentre = bool.fromEnvironment(
  'PARTNER_COMMERCIAL_CENTRE',
);

bool? _debugOverride;

bool get partnerCommercialCentre => _debugOverride ?? kPartnerCommercialCentre;

/// Lets tests render both sides of the flag. Pass null for the build value.
@visibleForTesting
set debugPartnerCommercialCentreOverride(bool? value) => _debugOverride = value;
