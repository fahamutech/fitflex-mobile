import '../api_client.dart';
import '../i18n.dart';
import 'rewards.dart';

// FitFlex Rewards M6c: an issued reward, its one-time code and the member's
// redemption cases, as the member API answers them (fitflex-functions
// docs/loyalty-m6a-issuance-redemption.md and loyalty-m6b-redemption-cases.md).
// Unknown values fall back to neutral states; server text is never shown
// except FitFlex's own message to the member on a decided case.

DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse('$v');

/// What the member sees on a reward, worked out from the server's answer.
enum RewardItemState {
  /// Issued and usable now.
  ready,

  /// Issued and usable, but its last day is near.
  nearExpiry,

  /// Issued; redemption is switched off or paused for a while. Time does not
  /// run out meanwhile.
  temporarilyUnavailable,

  /// Issued; FitFlex is checking it. It cannot be used until that ends.
  underReview,

  /// Given at the gym (the latest redemption stands).
  redeemed,

  /// Its last day has passed.
  expired,

  /// A redemption was corrected and the reward is usable again.
  restored,

  /// Cancelled by FitFlex (e.g. a card that was found not to qualify).
  cancelled,
}

/// One time the reward was given at the gym.
class RewardRedemptionEntry {
  RewardRedemptionEntry._(Map<String, dynamic> j)
    : reference = j['reference']?.toString() ?? '',
      confirmedAt = _date(j['confirmedAt']),
      status = j['status']?.toString() ?? '',
      correctedAt = _date(j['correctedAt']);

  final String reference;
  final DateTime? confirmedAt;

  /// `effective` (it stands) or `corrected` (FitFlex reversed it).
  final String status;
  final DateTime? correctedAt;

  bool get corrected => status == 'corrected';
}

/// D-R62/D-R68: a time the gym could not hand the reward over. Only the
/// member-safe parts: when, where and the structured reason (never a note).
class RewardFulfilmentIncident {
  RewardFulfilmentIncident._(Map<String, dynamic> j)
    : at = _date(j['at']),
      reason = j['reason']?.toString() ?? 'other',
      gymName = (j['gym'] as Map?)?['name']?.toString() ?? '',
      resolved = j['resolved'] == true,
      resolution = j['resolution']?.toString();

  final DateTime? at;
  final String reason;
  final String gymName;
  final bool resolved;

  /// redeemed | admin_resolved | admin_dismissed.
  final String? resolution;
}

/// The prominent notice the member sees for 24 hours after an incident.
class RewardFulfilmentNotice {
  RewardFulfilmentNotice._(Map<String, dynamic> j)
    : at = _date(j['at']),
      reason = j['reason']?.toString() ?? 'other',
      gymName = (j['gym'] as Map?)?['name']?.toString() ?? '',
      protectedUntil = _date(j['protectedUntil']),
      underReview = j['underReview'] == true,
      memberReportedAt = _date(j['memberReportedAt']);

  static RewardFulfilmentNotice? fromJson(Object? json) => json is Map
      ? RewardFulfilmentNotice._(Map<String, dynamic>.from(json))
      : null;

  final DateTime? at;
  final String reason;
  final String gymName;
  final DateTime? protectedUntil;

  /// FitFlex is reviewing it (the automatic extensions are used up).
  final bool underReview;
  final DateTime? memberReportedAt;
}

/// An issued reward (`GET /me/loyalty/rewards`).
class MemberReward {
  MemberReward._(Map<String, dynamic> j)
    : id = '${j['id']}',
      campaignId = j['campaignId']?.toString() ?? '',
      gymId = (j['gym'] as Map?)?['id']?.toString(),
      gymName = (j['gym'] as Map?)?['name']?.toString() ?? '',
      rewardName = RewardText.from(j['rewardName']),
      rewardDescription = RewardText.from(j['rewardDescription']),
      rewardImageUrl = j['rewardImageUrl']?.toString(),
      status = j['status']?.toString() ?? '',
      serverState = j['state']?.toString() ?? '',
      issuedAt = _date(j['issuedAt']),
      expiresAt = _date(j['expiresAt']),
      expiryProtected = j['expiryProtected'] == true,
      redeemedAt = _date(j['redeemedAt']),
      reference = j['reference']?.toString(),
      history = [
        for (final h in (j['history'] as List?) ?? const [])
          if (h is Map) RewardRedemptionEntry._(Map<String, dynamic>.from(h)),
      ],
      fulfilmentNotice = RewardFulfilmentNotice.fromJson(j['fulfilmentIssue']),
      fulfilmentHistory = [
        for (final x in (j['fulfilmentHistory'] as List?) ?? const [])
          if (x is Map)
            RewardFulfilmentIncident._(Map<String, dynamic>.from(x)),
      ],
      originalExpiresAt = _date(
        (j['expiryAdjustment'] as Map?)?['originalExpiresAt'],
      ),
      canReportUnavailable = j['canReportUnavailable'] == true,
      canRedeem = (j['redemption'] as Map?)?['available'] == true,
      unavailableReason = (j['redemption'] as Map?)?['unavailableReason']
          ?.toString();

  static MemberReward? fromJson(Object? json) {
    if (json is! Map || json['id'] == null) return null;
    return MemberReward._(Map<String, dynamic>.from(json));
  }

  static List<MemberReward> listFrom(Object? json) => [
    for (final r in (json is List ? json : const [])) ?MemberReward.fromJson(r),
  ];

  final String id;
  final String campaignId;
  final String? gymId;
  final String gymName;
  final RewardText rewardName;
  final RewardText rewardDescription;
  final String? rewardImageUrl;

  /// The stored status: issued | redeemed | expired | voided.
  final String status;

  /// The server's view now: issued | being_checked | paused | expired | ….
  final String serverState;
  final DateTime? issuedAt;
  final DateTime? expiresAt;

  /// The last day was moved because redemption was unavailable for a while.
  final bool expiryProtected;
  final DateTime? redeemedAt;

  /// The reference of the redemption that stands, if any.
  final String? reference;

  /// Every redemption, oldest first, including corrected ones.
  final List<RewardRedemptionEntry> history;

  /// D-R62: shown for 24 hours after the gym could not hand it over.
  final RewardFulfilmentNotice? fulfilmentNotice;

  /// D-R68: every time the gym could not hand it over, newest first.
  final List<RewardFulfilmentIncident> fulfilmentHistory;

  /// D-R67: set when the expiry was moved later because of an incident.
  final DateTime? originalExpiresAt;

  /// The latest incident is still open: the member can tell FitFlex.
  final bool canReportUnavailable;

  /// The server says a code can be made now. Nothing else shows the button.
  final bool canRedeem;

  /// redemption_temporarily_unavailable | redemption_paused | reward_held.
  final String? unavailableReason;

  bool get wasCorrected => history.any((h) => h.corrected);

  /// The redemption that stands, newest first.
  RewardRedemptionEntry? get effective =>
      history.where((h) => !h.corrected).lastOrNull;

  RewardItemState state(DateTime now) {
    if (status == 'voided') return RewardItemState.cancelled;
    if (status == 'redeemed') return RewardItemState.redeemed;
    if (status == 'expired' || serverState == 'expired') {
      return RewardItemState.expired;
    }
    if (serverState == 'being_checked' || unavailableReason == 'reward_held') {
      return RewardItemState.underReview;
    }
    if (serverState == 'paused' || (status == 'issued' && !canRedeem)) {
      return RewardItemState.temporarilyUnavailable;
    }
    final at = expiresAt;
    if (at != null &&
        at.isAfter(now) &&
        at.difference(now) <= rewardExpiringSoon) {
      return RewardItemState.nearExpiry;
    }
    return wasCorrected ? RewardItemState.restored : RewardItemState.ready;
  }
}

/// A one-time reward code: held in memory only, never stored or logged.
class RewardCredential {
  RewardCredential._({
    required this.token,
    required this.code,
    required this.expiresAt,
    required this.issuedAt,
  });

  static RewardCredential? fromJson(Object? json, DateTime receivedAt) {
    final c = json is Map ? json['credential'] : null;
    if (c is! Map) return null;
    final token = c['token']?.toString() ?? '';
    final code = c['code']?.toString() ?? '';
    final ttl = c['ttlSeconds'];
    // The countdown follows the server's lifetime from the moment the answer
    // arrived, so a phone clock that is off does not change it.
    final expires = ttl is num
        ? receivedAt.add(Duration(seconds: ttl.toInt()))
        : _date(c['expiresAt']);
    if (token.isEmpty || code.length != 6 || expires == null) return null;
    return RewardCredential._(
      token: token,
      code: code,
      expiresAt: expires,
      issuedAt: receivedAt,
    );
  }

  final String token;
  final String code;
  final DateTime expiresAt;
  final DateTime issuedAt;

  Duration left(DateTime now) {
    final d = expiresAt.difference(now);
    return d.isNegative ? Duration.zero : d;
  }

  bool expired(DateTime now) => !now.isBefore(expiresAt);

  /// Never print the code or token (logs, crash reports, analytics).
  @override
  String toString() => 'RewardCredential(hidden)';
}

/// Reasons a member can give (server MEMBER_REASONS).
const rewardProblemReasons = [
  'reward_not_received',
  'incorrect_reward',
  'partial_fulfilment',
  'unrecognised_redemption',
  'partner_refusal_after_confirmation',
  'other_fulfilment_problem',
];

/// How long after a redemption a report is a standard one (D-R52).
const rewardDisputeWindow = Duration(days: 30);

class RewardCaseSubmission {
  RewardCaseSubmission._(Map<String, dynamic> j)
    : kind = j['kind']?.toString() ?? '',
      reason = j['reason']?.toString(),
      explanation = j['explanation']?.toString() ?? '',
      at = _date(j['at']),
      loggedBySupport = j['loggedBySupport'] == true;

  /// dispute | information | appeal.
  final String kind;
  final String? reason;
  final String explanation;
  final DateTime? at;
  final bool loggedBySupport;
}

/// One of the member's disputes or appeals.
class RewardCase {
  RewardCase._(Map<String, dynamic> j)
    : id = '${j['id']}',
      reference = j['reference']?.toString() ?? '',
      kind = j['kind']?.toString() ?? 'standard',
      appealOf = j['appealOf']?.toString(),
      status = j['status']?.toString() ?? '',
      outcome = j['outcome']?.toString(),
      openedAt = _date(j['openedAt']),
      decidedAt = _date(j['decidedAt']),
      late = j['late'] == true,
      rewardName = (j['reward'] as Map?)?['name'],
      redeemedAt = _date((j['reward'] as Map?)?['redeemedAt']),
      gymName = (j['gym'] as Map?)?['name']?.toString() ?? '',
      memberName = (j['member'] as Map?)?['displayName']?.toString() ?? '',
      submissions = [
        for (final s in (j['submissions'] as List?) ?? const [])
          if (s is Map) RewardCaseSubmission._(Map<String, dynamic>.from(s)),
      ],
      infoRequestedAt = _date((j['informationRequest'] as Map?)?['at']),
      infoRequested = j['informationRequest'] is Map,
      infoMessage = (j['informationRequest'] as Map?)?['message']?.toString(),
      message = j['message']?.toString(),
      appealAllowed = (j['appeal'] as Map?)?['allowed'] == true,
      appealDeadline = _date((j['appeal'] as Map?)?['deadline']),
      appealReason = (j['appeal'] as Map?)?['reason']?.toString(),
      appealCaseIds = [
        for (final x
            in ((j['appeal'] as Map?)?['appealCaseIds'] as List?) ?? const [])
          '$x',
      ];

  static RewardCase? fromJson(Object? json) {
    if (json is! Map || json['id'] == null) return null;
    return RewardCase._(Map<String, dynamic>.from(json));
  }

  static List<RewardCase> listFrom(Object? json) => [
    for (final c in (json is List ? json : const [])) ?RewardCase.fromJson(c),
  ];

  final String id;

  /// The redemption's FFR reference.
  final String reference;

  /// standard | appeal.
  final String kind;
  final String? appealOf;

  /// received | in_review | information_needed | resolved.
  final String status;

  /// reward_restored | redemption_stands (when resolved).
  final String? outcome;
  final DateTime? openedAt;
  final DateTime? decidedAt;

  /// Reported more than 30 days after the redemption.
  final bool late;

  /// The reward's name as the server sent it (text or `{en, sw}`).
  final Object? rewardName;
  final DateTime? redeemedAt;
  final String gymName;

  /// The member as the partner sees them (first name + initial); empty in the
  /// member's own view.
  final String memberName;
  final List<RewardCaseSubmission> submissions;
  final bool infoRequested;
  final DateTime? infoRequestedAt;
  final String? infoMessage;

  /// FitFlex's message to the member on the decision.
  final String? message;
  final bool appealAllowed;
  final DateTime? appealDeadline;

  /// Why no appeal: already_restored | already_appealed |
  /// appeal_window_closed | not_a_party | not_decided.
  final String? appealReason;
  final List<String> appealCaseIds;

  bool get isAppeal => kind == 'appeal';
  bool get resolved => status == 'resolved';
  bool get restored => outcome == 'reward_restored';

  String rewardNameIn(String language) {
    final n = rewardName;
    if (n is Map) return RewardText.from(n).of(language);
    return n?.toString() ?? '';
  }
}

/// One line of a case's timeline, from the dated fields the server returns.
class RewardCaseEvent {
  const RewardCaseEvent(this.kind, this.at);

  /// opened | dispute | information_requested | information | appeal |
  /// decided.
  final String kind;
  final DateTime at;
}

List<RewardCaseEvent> rewardCaseTimeline(RewardCase c) {
  final out = <RewardCaseEvent>[
    if (c.openedAt != null) RewardCaseEvent('opened', c.openedAt!),
    for (final s in c.submissions)
      if (s.at != null && s.kind != 'dispute' && s.kind != 'appeal')
        RewardCaseEvent(s.kind, s.at!),
    if (c.infoRequestedAt != null)
      RewardCaseEvent('information_requested', c.infoRequestedAt!),
    if (c.decidedAt != null) RewardCaseEvent('decided', c.decidedAt!),
  ]..sort((a, b) => a.at.compareTo(b.at));
  return out;
}

/// A refused case request in the member's words. Codes are never shown.
String rewardCaseErrorMessage(FFLocale locale, Object error) {
  if (error is! ApiException) return locale.t('rewards.caseError.offline');
  if (isRewardsUnavailable(error) || error.status == 503) {
    return locale.t('rewards.unavailable.body');
  }
  const own = {
    'duplicate_submission',
    'already_corrected',
    'already_decided',
    'redemption_not_found',
    'case_not_found',
    'information_not_requested',
    'appeal_exists',
    'appeal_window_closed',
    'appeal_not_allowed',
    'case_open',
    'validation_failed',
  };
  final code = error.code ?? '';
  if (own.contains(code)) return locale.t('rewards.caseError.$code');
  if (code == 'rate_limited') return locale.t('rewards.error.rate_limited');
  if (error.status == 401) return locale.t('error.unauthorized');
  return locale.t('rewards.caseError.generic');
}

/// The issued reward behind a stamp card, if any: the card's campaign and the
/// same issue time (a member can earn the same campaign's reward again).
MemberReward? rewardForCard(RewardCard card, List<MemberReward> rewards) {
  final at = card.rewardIssuedAt;
  if (card.rewardStatus == null || at == null) return null;
  return rewards
      .where(
        (r) =>
            r.campaignId == card.campaignId &&
            r.issuedAt != null &&
            r.issuedAt!.isAtSameMomentAs(at),
      )
      .firstOrNull;
}
