import '../api_client.dart';
import '../api_error_message.dart';
import '../events/event_time.dart' show eventClock, eventTime;
import '../formatters.dart';
import '../i18n.dart';

// FitFlex Rewards, as the member API answers it (fitflex-functions
// docs/loyalty-m3-enrolment-stamps.md §3 and loyalty-m5-member-support.md).
// Unknown codes fall back to a neutral state; server text is never shown.

/// A partner's text in both languages. A Swahili line that is missing or
/// still a translation placeholder reads in English.
class RewardText {
  const RewardText(this.en, this.sw);

  factory RewardText.from(Object? json) {
    if (json is! Map) return const RewardText('', '');
    String clean(Object? v) {
      final s = v?.toString().trim() ?? '';
      return s.startsWith('[SW') ? '' : s;
    }

    return RewardText(clean(json['en']), clean(json['sw']));
  }

  final String en;
  final String sw;

  String of(String language) => language == 'sw' && sw.isNotEmpty ? sw : en;
  bool get isEmpty => en.isEmpty && sw.isEmpty;
}

DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse('$v');
int _int(Object? v) => v is num ? v.toInt() : 0;

const _eatMinutes = 180;

/// [utc] as a date in East Africa Time, whatever the phone's zone.
String rewardDate(DateTime utc, String language) =>
    formatDate(eventClock(utc, _eatMinutes), locale: language);

/// A time of day in East Africa Time, e.g. "10:30" or "saa 4:30 asubuhi".
String rewardTime(DateTime utc, String language) =>
    eventTime(utc, _eatMinutes, '', locale: language);

/// D-R70: a transactional Rewards timestamp, 24-hour East Africa Time in
/// both languages, e.g. "22 Dec 2026, 00:28 EAT" / "22 Des 2026, 00:28 EAT".
String rewardStamp(DateTime utc, String language) =>
    '${rewardDate(utc, language)}, ${rewardClock(utc)}';

/// D-R70: a 24-hour East Africa Time clock, e.g. "00:28 EAT".
String rewardClock(DateTime utc) {
  final e = utc.toUtc().add(const Duration(minutes: _eatMinutes));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(e.hour)}:${two(e.minute)} EAT';
}

/// The last full day of a period whose end is the midnight after it.
String rewardLastDay(DateTime end, String language) =>
    rewardDate(end.subtract(const Duration(milliseconds: 1)), language);

/// The terms a member joins under.
class RewardTerms {
  RewardTerms.fromJson(Map<String, dynamic> j)
    : id = '${j['id']}',
      name = RewardText.from(j['name']),
      description = RewardText.from(j['description']),
      rewardName = RewardText.from(j['rewardName']),
      rewardDescription = RewardText.from(j['rewardDescription']),
      rewardImageUrl = j['rewardImageUrl']?.toString(),
      terms = RewardText.from(j['terms']),
      stampsRequired = _int(j['stampsRequired']),
      rewardValidityDays = _int(j['rewardValidityDays']),
      maxStampsPerDay = _int(j['maxStampsPerDay']),
      eligibleCategories = [
        for (final c in (j['eligibleCategories'] as List?) ?? const []) '$c',
      ],
      passVisitsRequired = j['passVisitsRequired'] is num
          ? (j['passVisitsRequired'] as num).toInt()
          : 1,
      passWindowDays = j['passWindowDays'] is num
          ? (j['passWindowDays'] as num).toInt()
          : 30,
      welcomeCredits = _int(j['welcomeCredits']);

  final String id;
  final RewardText name;
  final RewardText description;
  final RewardText rewardName;
  final RewardText rewardDescription;
  final String? rewardImageUrl;
  final RewardText terms;
  final int stampsRequired;
  final int rewardValidityDays;
  final int maxStampsPerDay;
  final List<String> eligibleCategories;

  /// M5B: FitFlex Pass visits needed at this gym, within this many days.
  final int passVisitsRequired;
  final int passWindowDays;

  /// M5B: earlier visits credited when joining (0 = none).
  final int welcomeCredits;

  bool get gymMembersOnly =>
      eligibleCategories.length == 1 && eligibleCategories.first == 'direct';
  bool get passVisitors => eligibleCategories.contains('platform_pass');
  bool get gymMembers => eligibleCategories.contains('direct');
}

/// The consent wording in `rewards.privacy.body`. Change both together, with
/// the server's LOYALTY_CONSENT_VERSION.
const rewardsConsentVersion = 'loyalty-consent-draft-1';

/// A running campaign and whether I may join it.
/// M7-5F (D-R109, D-R127): what has happened to a campaign, as the server
/// states it for a member. Codes are the server's; the app only chooses words.
/// Never carries who decided, why, internal notes or the partner's costs.
class RewardSituation {
  RewardSituation._(Map<String, dynamic> j)
    : code = '${j['code']}',
      since = _date(j['since']),
      earningEndsAt = _date(j['earningEndsAt']),
      remainingStamps = j['remainingStamps'] is num
          ? (j['remainingStamps'] as num).toInt()
          : null,
      rewardKept = j['rewardKept'] == true;

  static RewardSituation? from(Object? json) =>
      json is Map && json['code'] != null
      ? RewardSituation._(Map<String, dynamic>.from(json))
      : null;

  static const closed = 'enrolment_closed';
  static const suspended = 'emergency_suspension';
  static const underReview = 'termination_under_review';
  static const terminated = 'terminated';

  final String code;
  final DateTime? since;

  /// The last moment a visit can still earn a stamp, when there is one.
  final DateTime? earningEndsAt;
  final int? remainingStamps;

  /// A reward already earned stays the member's.
  final bool rewardKept;
}

class RewardCampaign {
  RewardCampaign._(Map<String, dynamic> j, this.terms)
    : id = '${j['id']}',
      gymId = '${j['gymId']}',
      gymName = j['gymName']?.toString() ?? '',
      gymImage = j['gymImage']?.toString(),
      endsAt = _date(j['endsAt']),
      consentVersion = j['consentVersion']?.toString() ?? '',
      status = j['status']?.toString() ?? '',
      enrolmentClosed = j['enrolmentClosed'] == true,
      situation = RewardSituation.from(j['situation']),
      eligibility = j['eligibility']?.toString() ?? '';

  static RewardCampaign? fromJson(Object? json) {
    if (json is! Map || json['id'] == null || json['terms'] is! Map) {
      return null;
    }
    return RewardCampaign._(
      Map<String, dynamic>.from(json),
      RewardTerms.fromJson(Map<String, dynamic>.from(json['terms'] as Map)),
    );
  }

  final String id;
  final String gymId;
  final String gymName;

  /// The gym's public photo, when the server sends one.
  final String? gymImage;
  final DateTime? endsAt;
  final String consentVersion;
  final String status;

  /// M7-5F: nobody new can join; people already in carry on.
  final bool enrolmentClosed;
  final RewardSituation? situation;

  /// The server's answer: `eligible`, `already_enrolled`, `campaign_full`, …
  final String eligibility;
  final RewardTerms terms;

  /// The server asks for consent wording this version of the app does not
  /// have: the member must never accept something they were not shown.
  bool get needsNewerApp => consentVersion != rewardsConsentVersion;

  bool get canJoin => eligibility == 'eligible' && !needsNewerApp;
}

/// What the app knows how to say about [eligibility]; anything else is
/// "not available right now".
String rewardEligibilityKey(String eligibility) =>
    const {
      'eligible',
      'already_enrolled',
      'already_rewarded',
      'campaign_full',
      'campaign_paused',
      'campaign_expired',
      'membership_required',
      'membership_expired',
      'category_excluded',
      'visits_required',
    }.contains(eligibility)
    ? 'rewards.eligibility.$eligibility'
    : 'rewards.eligibility.unavailable';

/// Where a stamp card stands, worked out from the enrolment, the campaign
/// and the reward. A completed card is not an issued reward.
enum RewardCardState {
  collecting,
  membershipExpired,

  /// O-1: the member's FitFlex Pass has ended and nothing active counts here.
  /// Stamps are kept; new visits need an active Pass or membership.
  passEnded,
  notCounting,
  paused,
  closing,
  completed,
  ready,
  underReview,
  redeemed,
  rewardExpired,
  rewardCancelled,
  campaignEnded,
  campaignCancelled,
  left,
  removed,
}

class RewardCard {
  RewardCard._(Map<String, dynamic> j)
    : enrolmentId = '${j['enrolmentId']}',
      campaignId = '${j['campaignId']}',
      gymId = j['gymId']?.toString(),
      gymName = j['gymName']?.toString() ?? '',
      gymImage = j['gymImage']?.toString(),
      eligibility = j['eligibility']?.toString(),
      membershipNotice = j['membershipNotice']?.toString(),
      heldRewards = _int(j['heldRewards']),
      name = RewardText.from(j['name']),
      rewardName = RewardText.from(j['rewardName']),
      rewardDescription = RewardText.from(j['rewardDescription']),
      rewardImageUrl = j['rewardImageUrl']?.toString(),
      terms = RewardText.from(j['terms']),
      campaignStatus = j['campaignStatus']?.toString() ?? '',
      campaignEndsAt = _date(j['campaignEndsAt']),
      status = j['status']?.toString() ?? '',
      joinedAt = _date(j['joinedAt']),
      endedAt = _date(j['endedAt']),
      stamps = _int(j['stamps']),
      stampsRequired = _int(j['stampsRequired']),
      remaining = _int(j['remaining']),
      completed = j['completed'] == true,
      lastVisitAt = _date(j['lastQualifyingVisitAt']),
      rewardStatus = (j['reward'] as Map?)?['status']?.toString(),
      rewardIssuedAt = _date((j['reward'] as Map?)?['issuedAt']),
      rewardExpiresAt = _date((j['reward'] as Map?)?['expiresAt']),
      situation = RewardSituation.from(j['situation']);

  static RewardCard? fromJson(Object? json) {
    if (json is! Map || json['enrolmentId'] == null) return null;
    return RewardCard._(Map<String, dynamic>.from(json));
  }

  static List<RewardCard> listFrom(Object? json) => [
    for (final c in (json is List ? json : const [])) ?RewardCard.fromJson(c),
  ];

  final String enrolmentId;
  final String campaignId;
  final String? gymId;
  final String gymName;
  final String? gymImage;

  /// For a card in progress: what the member could do now (e.g.
  /// `membership_expired`), as the server judged it.
  final String? eligibility;

  /// O-1/A3: the server's ended-Pass situation, information only:
  /// `pass_ended_pass_only` (only Pass visits count), `pass_ended` (a Pass or a
  /// membership here counts; neither is active), `pass_ended_membership_counts`
  /// (the membership here keeps counting), `pass_ended_reward_kept` (a
  /// completed card's issued reward stays valid).
  final String? membershipNotice;

  /// A3: issued, unexpired rewards the member holds at this gym (sent with a notice).
  final int heldRewards;
  final RewardText name;
  final RewardText rewardName;
  final RewardText rewardDescription;
  final String? rewardImageUrl;
  final RewardText terms;
  final String campaignStatus;
  final DateTime? campaignEndsAt;
  final String status;
  final DateTime? joinedAt;
  final DateTime? endedAt;
  final int stamps;
  final int stampsRequired;
  final int remaining;

  /// The target was reached; the reward itself may not exist yet.
  final bool completed;
  final DateTime? lastVisitAt;
  final String? rewardStatus;
  final DateTime? rewardIssuedAt;
  final DateTime? rewardExpiresAt;

  /// M7-5F: the campaign's situation for this card, when it has one.
  final RewardSituation? situation;

  bool get isActive => status == 'active';

  /// [eligibility]: the campaign's answer for me now, when known. It is the
  /// only sign that the membership behind this card has run out.
  RewardCardState state({String? eligibility}) {
    eligibility ??= this.eligibility;
    switch (rewardStatus) {
      case 'issued':
        return RewardCardState.ready;
      case 'under_review':
        return RewardCardState.underReview;
      case 'redeemed':
        return RewardCardState.redeemed;
      case 'expired':
        return RewardCardState.rewardExpired;
      case 'voided':
        return RewardCardState.rewardCancelled;
    }
    if (status == 'left') return RewardCardState.left;
    if (status == 'removed') return RewardCardState.removed;
    if (completed) return RewardCardState.completed;
    if (campaignStatus == 'cancelled') return RewardCardState.campaignCancelled;
    if (status == 'ended' || campaignStatus == 'completed') {
      return RewardCardState.campaignEnded;
    }
    if (campaignStatus == 'closing') return RewardCardState.closing;
    if (campaignStatus == 'paused') return RewardCardState.paused;
    final byEligibility = switch (eligibility) {
      'membership_expired' => RewardCardState.membershipExpired,
      // Its last day has passed; the server closes it shortly.
      'campaign_expired' => RewardCardState.closing,
      'campaign_paused' => RewardCardState.paused,
      'programme_unavailable' ||
      'gym_unavailable' ||
      'category_excluded' => RewardCardState.notCounting,
      _ => RewardCardState.collecting,
    };
    return byEligibility == RewardCardState.collecting &&
            (membershipNotice == 'pass_ended' ||
                membershipNotice == 'pass_ended_pass_only')
        ? RewardCardState.passEnded
        : byEligibility;
  }
}

const _inProgress = {
  RewardCardState.collecting,
  RewardCardState.membershipExpired,
  RewardCardState.passEnded,
  RewardCardState.notCounting,
  RewardCardState.paused,
  RewardCardState.closing,
};

/// How long before its last day a reward counts as "expiring soon".
const rewardExpiringSoon = Duration(days: 7);

/// Everything My Rewards shows, from the member's own cards and campaigns.
class RewardsOverview {
  RewardsOverview({required this.cards, required this.campaigns});

  final List<RewardCard> cards;
  final List<RewardCampaign> campaigns;

  String? eligibilityOf(RewardCard c) =>
      c.eligibility ??
      campaigns.where((x) => x.id == c.campaignId).firstOrNull?.eligibility;

  RewardCardState stateOf(RewardCard c) =>
      c.state(eligibility: eligibilityOf(c));

  List<RewardCard> _where(bool Function(RewardCardState s) test) =>
      cards.where((c) => test(stateOf(c))).toList();

  List<RewardCard> get active => _where(_inProgress.contains);
  List<RewardCard> get ready => _where(
    (s) => s == RewardCardState.ready || s == RewardCardState.underReview,
  );
  List<RewardCard> get completed =>
      _where((s) => s == RewardCardState.completed);
  List<RewardCard> get past => cards
      .where(
        (c) =>
            !active.contains(c) && !ready.contains(c) && !completed.contains(c),
      )
      .toList();

  /// Issued and usable; a reward under review is not "ready".
  int get readyCount => _where((s) => s == RewardCardState.ready).length;

  int expiringSoon(DateTime now) =>
      _where((s) => s == RewardCardState.ready).where((c) {
        final at = c.rewardExpiresAt;
        return at != null &&
            at.isAfter(now) &&
            at.difference(now) <= rewardExpiringSoon;
      }).length;

  /// Campaigns I am not already collecting for, the ones I can join first.
  List<RewardCampaign> get discover {
    final mine = {for (final c in active) c.campaignId};
    final open = campaigns.where(
      (c) => c.eligibility != 'already_enrolled' && !mine.contains(c.id),
    );
    return [...open.where((c) => c.canJoin), ...open.where((c) => !c.canJoin)];
  }
}

/// One line of a card's stamp history.
class RewardStamp {
  RewardStamp.fromJson(Map<String, dynamic> j)
    : type = j['type']?.toString() ?? '',
      businessDate = DateTime.tryParse('${j['businessDate']}'),
      recordedAt = _date(j['recordedAt']);

  final String type;

  /// The visit's day at the gym, as the server counted it (EAT).
  final DateTime? businessDate;
  final DateTime? recordedAt;

  String get titleKey =>
      const {'earn', 'reverse', 'restore', 'adjust'}.contains(type)
      ? 'rewards.stamp.$type'
      : 'rewards.stamp.adjust';
}

/// What one check-in did for my cards.
class RewardVisit {
  RewardVisit.fromJson(Map<String, dynamic> j)
    : checkinId = '${j['checkinId']}',
      gymName = j['gymName']?.toString() ?? '',
      businessDate = DateTime.tryParse('${j['businessDate']}'),
      status = j['status']?.toString() ?? '',
      reason = j['reason']?.toString(),
      reference = j['reference']?.toString(),
      canReport = j['canReport'] == true,
      reportableFrom = _date(j['reportableFrom']),
      request = j['request'] is Map
          ? RewardRequest.fromJson(
              Map<String, dynamic>.from(j['request'] as Map),
            )
          : null;

  final String checkinId;
  final String gymName;
  final DateTime? businessDate;
  final String status;
  final String? reason;
  final String? reference;
  final bool canReport;

  /// While pending: when it may be reported as missing.
  final DateTime? reportableFrom;

  /// The member's latest request about this visit.
  final RewardRequest? request;

  String get statusKey =>
      const {
        'stamped',
        'reversed',
        'under_review',
        'pending',
        'not_counted',
      }.contains(status)
      ? 'rewards.visit.$status'
      : 'rewards.visit.not_counted';

  /// Why a visit did not count, or null.
  String? get reasonKey {
    if (status == 'reversed') return 'rewards.stamp.reverse.why';
    if (status != 'not_counted') return null;
    return const {
          'day_already_counted',
          'card_complete',
          'not_joined_at_visit',
          'campaign_not_running',
          'programme_not_running',
          'visit_type',
          'visit_not_valid',
        }.contains(reason)
        ? 'rewards.visitReason.$reason'
        : 'rewards.visitReason.other';
  }
}

/// A member's request to check a visit, and its answer.
/// After a visit: a campaign at that gym the member could join now.
class RewardInvitation {
  RewardInvitation.fromJson(Map<String, dynamic> j)
    : campaignId = '${j['campaignId']}',
      gymName = j['gymName']?.toString() ?? '',
      rewardName = RewardText.from(j['rewardName']);

  static RewardInvitation? from(Object? json) =>
      json is Map && json['campaignId'] != null
      ? RewardInvitation.fromJson(Map<String, dynamic>.from(json))
      : null;

  final String campaignId;
  final String gymName;
  final RewardText rewardName;
}

class RewardRequest {
  RewardRequest.fromJson(Map<String, dynamic> j)
    : reference = '${j['reference']}',
      open = j['status'] == 'open',
      outcome = j['outcome']?.toString();

  final String reference;
  final bool open;
  final String? outcome;

  String get messageKey => open
      ? 'rewards.request.open'
      : const {'stamp_added', 'claim_upheld', 'no_stamp'}.contains(outcome)
      ? 'rewards.request.$outcome'
      : 'rewards.request.closed';
}

/// One page of a list, and the cursor for the next (null at the end).
class RewardPage<T> {
  const RewardPage(this.items, this.next);
  final List<T> items;
  final String? next;
}

/// The server has Rewards off (or is too old to have it).
bool isRewardsUnavailable(Object error) =>
    error is ApiException &&
    error.status == 404 &&
    (error.code == 'feature_disabled' || error.code == null);

/// A refused Rewards request in the member's words. Codes are never shown.
String rewardsErrorMessage(FFLocale locale, Object error) {
  if (error is ApiException) {
    if (isRewardsUnavailable(error) || error.status == 503) {
      return locale.t('rewards.unavailable.body');
    }
    final code = error.code ?? '';
    final own = const {
      'terms_changed',
      'card_completed',
      'not_enrolled',
      'campaign_not_found',
      'card_not_found',
      'already_stamped',
      'visit_not_eligible',
      'visit_still_processing',
      'rate_limited',
    };
    if (own.contains(code)) return locale.t('rewards.error.$code');
    const other = {
      'version_conflict',
      'invalid_transition',
      'idempotency_key_reused',
    };
    if (error.status == 409 && !other.contains(code)) {
      return locale.t(rewardEligibilityKey(code));
    }
    if (error.status == 401) return locale.t('error.unauthorized');
    return locale.t('rewards.error.generic');
  }
  return errorMessage(locale, error);
}
