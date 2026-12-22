import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../api_client.dart';
import '../events/event_ticket.dart';
import '../i18n.dart';
import 'rewards.dart';

/// FitFlex Rewards M6d: giving rewards at the gym (partner side).
/// docs/design/rewards-m6d-partner-redemption.md.

/// The staff permission that allows redeeming at a gym (server:
/// STAFF_SCOPE_REDEEM). `loyalty_manage` alone does not.
const kLoyaltyRedeemScope = 'loyalty_redeem';

/// Whether this signed-in person may see the partner Rewards entries (M6D.1).
/// Owners always; staff only with [kLoyaltyRedeemScope]. The server checks
/// every request again, per gym.
bool canRedeemRewards(Map<String, dynamic>? user) {
  final type = user?['userType']?.toString();
  if (type == 'gym_operator') return true;
  if (type != 'gym_staff') return false;
  final acl = (user?['aclPermissions'] as List?) ?? const [];
  return acl.map((e) => '$e').contains(kLoyaltyRedeemScope);
}

/// What a scanned QR is, decided on the device before anything is sent
/// (D-R65). Only [reward] is ever sent to the server.
enum PartnerScanKind { reward, membership, eventTicket, other }

/// Reward tokens start `ffr1.` (M6a). Membership (check-in) QRs are
/// `<userId>.<bucket>.<signature>`; event tickets start `FFEV1:`. Anything
/// else (a gym entrance QR, a web link) is not ours.
PartnerScanKind classifyScan(String raw) {
  final v = raw.trim();
  if (v.startsWith('ffr1.')) return PartnerScanKind.reward;
  if (isEventTicketPayload(v)) return PartnerScanKind.eventTicket;
  if (RegExp(r'^[A-Za-z0-9_-]+\.\d+\.[A-Za-z0-9_-]+$').hasMatch(v)) {
    return PartnerScanKind.membership;
  }
  return PartnerScanKind.other;
}

/// A fresh idempotency key for one validation's confirm (M6D.4).
String newRedeemKey([Random? random]) {
  final r = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => r.nextInt(256));
  return 'prd_${bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';
}

DateTime? _date(Object? v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toUtc();

/// A checked reward, waiting for the staff member's decision (M6D.3). Only
/// what the server sends: no phone, email, price, memberships or visits.
class PartnerValidation {
  PartnerValidation._(Map<String, dynamic> j, DateTime receivedAt)
    : id = '${j['id']}',
      rewardId = (j['reward'] as Map?)?['id']?.toString() ?? '',
      rewardName = RewardText.from((j['reward'] as Map?)?['name']),
      rewardDescription = RewardText.from(
        (j['reward'] as Map?)?['description'],
      ),
      imageUrl = (j['reward'] as Map?)?['imageUrl']?.toString(),
      validUntil = _date((j['reward'] as Map?)?['validUntil']),
      issuingGym = (j['reward'] as Map?)?['issuingGym']?.toString() ?? '',
      conditions = RewardText.from((j['reward'] as Map?)?['conditions']),
      campaignName = RewardText.from((j['reward'] as Map?)?['campaignName']),
      memberName = (j['member'] as Map?)?['displayName']?.toString() ?? '',
      // The device clock may be wrong: count down from when the answer
      // arrived, for the time the server allows.
      endsAt = _endsAt(j, receivedAt);

  static DateTime _endsAt(Map<String, dynamic> j, DateTime receivedAt) {
    final ttl = j['ttlSeconds'];
    if (ttl is num) return receivedAt.add(Duration(seconds: ttl.toInt()));
    return receivedAt.add(const Duration(seconds: 120));
  }

  static PartnerValidation? fromJson(Object? json, DateTime receivedAt) {
    final v = json is Map ? json['validation'] : null;
    if (v is! Map || v['id'] == null) return null;
    return PartnerValidation._(Map<String, dynamic>.from(v), receivedAt);
  }

  final String id;
  final String rewardId;
  final RewardText rewardName;
  final RewardText rewardDescription;
  final String? imageUrl;
  final DateTime? validUntil;
  final String issuingGym;
  final RewardText conditions;
  final RewardText campaignName;

  /// First name and last initial, as the server sends it.
  final String memberName;
  final DateTime endsAt;

  Duration left(DateTime now) {
    final d = endsAt.difference(now);
    return d.isNegative ? Duration.zero : d;
  }

  bool expired(DateTime now) => !now.isBefore(endsAt);

  @override
  String toString() => 'PartnerValidation($id)';
}

/// A reward given at this gym (history row and confirm answer).
class PartnerRedemption {
  PartnerRedemption._(Map<String, dynamic> j)
    : reference = j['reference']?.toString() ?? '',
      confirmedAt = _date(j['confirmedAt']),
      status = j['status']?.toString() ?? 'effective',
      correctedAt = _date(j['correctedAt']),
      rewardName = RewardText.from(
        j['rewardName'] ?? (j['reward'] as Map?)?['name'],
      ),
      memberName =
          (j['member'] is Map
                  ? (j['member'] as Map)['displayName']
                  : j['member'])
              ?.toString() ??
          '',
      confirmedBy =
          (j['confirmedBy'] is Map
                  ? (j['confirmedBy'] as Map)['displayName']
                  : j['confirmedBy'])
              ?.toString(),
      correctionWindowEndsAt = _date(j['correctionWindowEndsAt']);

  static PartnerRedemption? fromJson(Object? json) {
    if (json is! Map || json['reference'] == null) return null;
    return PartnerRedemption._(Map<String, dynamic>.from(json));
  }

  static List<PartnerRedemption> listFrom(Object? json) => [
    for (final r in (json is List ? json : const []))
      ?PartnerRedemption.fromJson(r),
  ];

  final String reference;
  final DateTime? confirmedAt;

  /// effective | corrected.
  final String status;
  final DateTime? correctedAt;
  final RewardText rewardName;
  final String memberName;
  final String? confirmedBy;
  final DateTime? correctionWindowEndsAt;

  bool get corrected => status == 'corrected';

  /// Whether this gym can still ask FitFlex to correct it (M6b window).
  bool canAskCorrection(DateTime now) =>
      !corrected &&
      correctionWindowEndsAt != null &&
      now.isBefore(correctionWindowEndsAt!);
}

/// Reasons staff can give when the reward is not physically available
/// (D-R62); the server's FULFILMENT_REASONS.
const partnerUnavailableReasons = [
  'out_of_stock',
  'item_damaged',
  'service_unavailable',
  'staff_unavailable',
  'other',
];

/// Reasons for a partner correction request (M6b).
const partnerCorrectionReasons = [
  'confirmed_by_mistake',
  'wrong_member',
  'reward_not_handed_over',
  'duplicate_confirmation',
  'technical_problem',
  'other',
];

/// Server answers that end a flow with their own message (prewards.error.*).
const _ownErrors = {
  'not_a_reward_code',
  'invalid_code',
  'code_expired',
  'code_locked',
  'already_redeemed',
  'reward_held',
  'redemption_paused',
  'reward_expired',
  'rate_limited',
  'not_allowed',
  'validation_expired',
  'validation_ended',
  'validation_not_found',
};

/// The message key for a refused or failed partner request. Codes are never
/// shown to staff.
String partnerErrorKey(Object error) {
  if (error is! ApiException) return 'prewards.error.offline';
  if (error.status == 401) return 'prewards.error.session';
  final code = error.code ?? '';
  if (code == 'reward_not_available' || code == 'redemption_unavailable') {
    return 'prewards.error.redemption_paused';
  }
  if (_ownErrors.contains(code)) return 'prewards.error.$code';
  if (code == 'feature_disabled' ||
      code == 'redemption_not_configured' ||
      error.status == 503 ||
      error.status == 404 && code.isEmpty) {
    return 'prewards.error.unavailable';
  }
  if (error.status == 403) return 'prewards.error.not_allowed';
  if (error.status >= 500) return 'prewards.error.interrupted';
  return 'prewards.error.generic';
}

/// True when a confirm got no usable answer, so it may or may not have
/// happened: the screen shows "pending" and retries with the same key.
bool confirmOutcomeUnknown(Object error) =>
    error is! ApiException || error.status >= 500 || error.status == 408;

/// The message for [error] in the current language.
String partnerErrorMessage(FFLocale locale, Object error) =>
    locale.t(partnerErrorKey(error));

// ── D-R73 / D-R74: surviving a reload or the app being closed ───────────────

/// The one thing kept on the device about a confirmation whose answer never
/// came: enough to ask the server what happened (D-R75), with the original
/// key. Bound to the account and the gym it was made for, for ten minutes.
/// Never the QR, the 6-digit code, the member, the reward, a credential or a
/// token. Kept in shared_preferences, where the app keeps its session (no
/// secure-storage package is in the app; nothing here is a secret).
class PartnerPendingConfirm {
  const PartnerPendingConfirm({
    required this.userId,
    required this.gymId,
    required this.validationId,
    required this.idempotencyKey,
    required this.at,
  });

  final String userId;
  final String gymId;
  final String validationId;
  final String idempotencyKey;
  final DateTime at;

  static final _id = RegExp(r'^[\w.:-]{1,100}$');

  static PartnerPendingConfirm? tryParse(Object? json) {
    if (json is! Map || json.length != 6 || json['v'] != 1) return null;
    final at = json['at'];
    final parts = [
      json['userId'],
      json['gymId'],
      json['validationId'],
      json['idempotencyKey'],
    ];
    if (at is! int || parts.any((p) => p is! String || !_id.hasMatch(p))) {
      return null;
    }
    return PartnerPendingConfirm(
      userId: parts[0] as String,
      gymId: parts[1] as String,
      validationId: parts[2] as String,
      idempotencyKey: parts[3] as String,
      at: DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
    );
  }

  Map<String, Object> toJson() => {
    'v': 1,
    'userId': userId,
    'gymId': gymId,
    'validationId': validationId,
    'idempotencyKey': idempotencyKey,
    'at': at.millisecondsSinceEpoch,
  };
}

/// Device storage for [PartnerPendingConfirm] (one record per device).
class PartnerPendingStore {
  PartnerPendingStore._();

  static const prefsKey = 'ff.rewards.pendingConfirm.v1';
  static const ttl = Duration(minutes: 10);

  /// This account's unanswered confirmation at this gym. Malformed, expired
  /// or future-dated records are removed; another account's is never
  /// returned (it stays for its owner until it expires or they sign out).
  static Future<PartnerPendingConfirm?> read(
    String? userId,
    String gymId, {
    DateTime? now,
  }) async {
    if (userId == null || userId.isEmpty) return null;
    final p = await _load(now ?? DateTime.now());
    return p != null && p.userId == userId && p.gymId == gymId ? p : null;
  }

  /// Whether this account has one at another gym (to say so, not to offer it).
  static Future<bool> elsewhere(
    String? userId,
    String gymId, {
    DateTime? now,
  }) async {
    if (userId == null || userId.isEmpty) return false;
    final p = await _load(now ?? DateTime.now());
    return p != null && p.userId == userId && p.gymId != gymId;
  }

  static Future<PartnerPendingConfirm?> _load(DateTime now) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null) return null;
      Object? json;
      try {
        json = jsonDecode(raw);
      } catch (_) {
        json = null;
      }
      final p = PartnerPendingConfirm.tryParse(json);
      final age = now.toUtc().difference(p?.at ?? now.toUtc());
      if (p == null || age >= ttl || age < const Duration(minutes: -1)) {
        await prefs.remove(prefsKey);
        return null;
      }
      return p;
    } catch (_) {
      return null; // storage unavailable: no recovery, never a crash
    }
  }

  static Future<void> write(PartnerPendingConfirm p) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, jsonEncode(p.toJson()));
    } catch (_) {
      // Storage unavailable: the in-memory pending screen still works.
    }
  }

  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(prefsKey);
    } catch (_) {
      // Nothing kept.
    }
  }
}

/// D-R75 answer to "what happened?" (read-only on the server).
enum PartnerConfirmOutcome {
  confirmed,
  processing,
  notRecorded,
  validationExpired,
  refused,
}

class PartnerConfirmStatus {
  const PartnerConfirmStatus(this.outcome, {this.reason, this.redemption});
  final PartnerConfirmOutcome outcome;
  final String? reason;
  final Map<String, dynamic>? redemption;

  static PartnerConfirmStatus? fromJson(Object? json) {
    if (json is! Map) return null;
    final o = switch (json['outcome']) {
      'confirmed' => PartnerConfirmOutcome.confirmed,
      'processing' => PartnerConfirmOutcome.processing,
      'not_recorded' => PartnerConfirmOutcome.notRecorded,
      'validation_expired' => PartnerConfirmOutcome.validationExpired,
      'refused' => PartnerConfirmOutcome.refused,
      _ => null,
    };
    if (o == null) return null;
    final r = json['redemption'];
    if (o == PartnerConfirmOutcome.confirmed &&
        (r is! Map || r['reference'] == null)) {
      return null;
    }
    return PartnerConfirmStatus(
      o,
      reason: json['reason']?.toString(),
      redemption: r is Map ? Map<String, dynamic>.from(r) : null,
    );
  }
}

/// Refusals a status enquiry reports that have their own sentence.
const partnerRefusalReasons = {
  'already_redeemed',
  'code_expired',
  'reward_held',
  'redemption_paused',
  'reward_expired',
  'validation_ended',
};

/// An exact confirmation reference (D-R72), case and spaces forgiven.
String? normaliseRedemptionReference(String raw) {
  final v = raw.replaceAll(RegExp(r'\s+'), '').toUpperCase();
  return RegExp(r'^FFR-[0-9A-HJ-NP-Z]{6}$').hasMatch(v) ? v : null;
}
