import 'dart:math';

/// What a partner is told about one mobile-money payment (P6 Instruction 3
/// §4). The same rules as the partner portal: an outcome we do not know is
/// never "failed", and while a payment is unresolved the partner is never
/// nudged to pay again.
enum PartnerPayState {
  initiating,
  waitingAuthorisation,
  pendingConfirmation,
  verificationPending,
  underReview,
  outcomeUnknown,
  failed,
  confirmed,
  partiallySettled,
  paidNotApplied,
  fulfilled,
  reversed,
  credited,
}

extension PartnerPayStateKey on PartnerPayState {
  /// The i18n key stem, e.g. `pcc.pay.outcome_unknown`.
  String get key => switch (this) {
    PartnerPayState.initiating => 'initiating',
    PartnerPayState.waitingAuthorisation => 'waiting_authorisation',
    PartnerPayState.pendingConfirmation => 'pending_confirmation',
    PartnerPayState.verificationPending => 'verification_pending',
    PartnerPayState.underReview => 'under_review',
    PartnerPayState.outcomeUnknown => 'outcome_unknown',
    PartnerPayState.failed => 'failed',
    PartnerPayState.confirmed => 'confirmed',
    PartnerPayState.partiallySettled => 'partially_settled',
    PartnerPayState.paidNotApplied => 'paid_not_applied',
    PartnerPayState.fulfilled => 'fulfilled',
    PartnerPayState.reversed => 'reversed',
    PartnerPayState.credited => 'credited',
  };

  /// States in which the partner must not be nudged to pay again.
  bool get unresolved => const {
    PartnerPayState.initiating,
    PartnerPayState.waitingAuthorisation,
    PartnerPayState.pendingConfirmation,
    PartnerPayState.verificationPending,
    PartnerPayState.underReview,
    PartnerPayState.outcomeUnknown,
  }.contains(this);

  /// Still moving on AzamPay's side, so a bounded status check is useful.
  bool get moving => const {
    PartnerPayState.initiating,
    PartnerPayState.waitingAuthorisation,
    PartnerPayState.pendingConfirmation,
    PartnerPayState.verificationPending,
  }.contains(this);
}

/// Bounded status checks after a prompt: 5, 10, 20, 40 seconds, then stop.
const partnerStatusBackoff = [
  Duration(seconds: 5),
  Duration(seconds: 10),
  Duration(seconds: 20),
  Duration(seconds: 40),
];

/// One payment attempt as `GET /partner/billing/payments` (or
/// `/payment-attempts/:id`) returns it → the state shown to the partner.
PartnerPayState payStateOf(Map<String, dynamic> a, {DateTime? now}) {
  final recon = a['reconciliation'];
  if (recon == 'outcome_unknown') return PartnerPayState.outcomeUnknown;
  if (recon == 'under_review') return PartnerPayState.underReview;
  switch (a['stage']) {
    case 'accepted':
      return PartnerPayState.initiating;
    case 'pending':
      final exp = DateTime.tryParse('${a['expiresAt'] ?? ''}');
      return exp != null && exp.isBefore(now ?? DateTime.now())
          ? PartnerPayState.pendingConfirmation
          : PartnerPayState.waitingAuthorisation;
    case 'success_reported':
      return PartnerPayState.verificationPending;
    case 'verified':
      return PartnerPayState.confirmed;
    case 'fulfilled':
      return PartnerPayState.fulfilled;
    case 'paid_not_applied':
      return PartnerPayState.paidNotApplied;
    case 'failed':
    case 'cancelled':
      return PartnerPayState.failed;
    case 'under_review':
      return PartnerPayState.underReview;
    case 'reversed':
      return PartnerPayState.reversed;
    // An expired prompt with no answer may still have moved money.
    case 'expired':
    default:
      return PartnerPayState.outcomeUnknown;
  }
}

/// A key for one tap on "Send payment prompt"; a retried tap reuses it.
String newPartnerCheckoutKey() {
  final r = Random.secure();
  final hex = List.generate(
    16,
    (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  return 'mc-$hex';
}
