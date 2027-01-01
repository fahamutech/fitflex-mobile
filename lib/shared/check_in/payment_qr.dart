import 'package:flutter/foundation.dart';

/// Build-time switch for checking in with the payment QR a gym already has
/// (fitflex-functions docs/gym-payment-qr.md).
/// Off by default: `--dart-define=PAYMENT_QR_CHECKIN=true` turns it on. The
/// server has its own switch (`GYM_PAYMENT_QR`); with it off every payment QR
/// is refused. This switch can never override the server.
const bool kPaymentQrCheckin = bool.fromEnvironment('PAYMENT_QR_CHECKIN');

bool? _debugOverride;

/// Whether the scan screen offers "Payment QR" in this build.
bool get paymentQrCheckinEnabled => _debugOverride ?? kPaymentQrCheckin;

/// Lets widget tests render both sides of the flag. Pass null to go back to
/// the build-time value.
@visibleForTesting
set debugPaymentQrCheckinOverride(bool? value) => _debugOverride = value;

/// Whether a scanned text is a payment QR: every one following Tanzania's
/// TANQR standard (EMVCo) opens with "000201". The server reads the rest.
bool isPaymentQrPayload(String text) => text.trimLeft().startsWith('000201');

/// Whether a scanned text is a FitFlex gym QR, printed as the code itself or
/// as the web address that carries it.
bool isFitFlexGymQrPayload(String text) {
  final t = text.trim();
  return t.startsWith('fitflex:gym:') ||
      (Uri.tryParse(t)?.queryParameters['q'] ?? '').startsWith('fitflex:gym:');
}

/// Further than this from the gym's place on the map, the app says so before
/// checking in. Generous on purpose: indoors a phone can be a few hundred
/// metres out, and a gym's pin can be rough.
const double kFarFromGymKm = 1;
