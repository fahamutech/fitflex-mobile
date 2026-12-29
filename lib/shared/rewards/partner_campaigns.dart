import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../api_client.dart';
import '../formatters.dart';
import '../i18n.dart';
import 'rewards.dart';

/// FitFlex Rewards M7-5: partner campaign management in the app
/// (docs/design/rewards-m7-5-mobile-campaigns.md). The same M7-1 API the
/// portal uses. The server decides who may do what (the settings answer
/// carries the caller's capabilities), which audiences a gym may use, every
/// limit and all validation; nothing here adds a business rule.
///
/// Privacy: the partner's own cost estimate is shown to the gym's owner and
/// managers only. An unsaved draft may be kept on this device for recovery
/// after an interruption; it holds campaign wording and figures only, never a
/// credential or member data, and is removed once the server has it.

/// The staff permission that allows managing campaigns (server:
/// STAFF_SCOPE_MANAGE). `loyalty_redeem` alone does not (D-R119).
const kLoyaltyManageScope = 'loyalty_manage';

/// Owner, or staff with [kLoyaltyManageScope]. The server checks again.
bool canManageCampaigns(Map<String, dynamic>? user) {
  final type = user?['userType']?.toString();
  if (type == 'gym_operator') return true;
  if (type != 'gym_staff') return false;
  final acl = (user?['aclPermissions'] as List?) ?? const [];
  return acl.map((e) => '$e').contains(kLoyaltyManageScope);
}

/// The creation wizard (M7-5B) is in the app.
const kCampaignWizardInApp = true;

typedef Json = Map<String, dynamic>;

Json jmap(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Json> jlist(Object? v) => [
  for (final e in (v as List? ?? const []))
    if (e is Map) Map<String, dynamic>.from(e),
];
List<String> jstrings(Object? v) => [
  for (final e in (v as List? ?? const [])) '$e',
];
int jint(Object? v, [int fallback = 0]) => v is num ? v.toInt() : fallback;
DateTime? jdate(Object? v) =>
    v == null ? null : DateTime.tryParse('$v')?.toUtc();

/// The text of a bilingual field in [language], falling back to the other.
String biText(Object? bi, String language) {
  final m = jmap(bi);
  final own = '${m[language] ?? ''}'.trim();
  if (own.isNotEmpty) return own;
  return '${m[language == 'sw' ? 'en' : 'sw'] ?? ''}'.trim();
}

/// What the caller may do, from the settings answer (`you.capabilities`).
class CampaignCaps {
  CampaignCaps(Json settings)
    : _caps = jstrings(jmap(settings['you'])['capabilities']).toSet(),
      role = '${jmap(settings['you'])['role'] ?? ''}';
  final Set<String> _caps;
  final String role;
  bool can(String capability) => _caps.contains(capability);
  bool get isOwner => can('campaign.submit');
}

// ── EAT dates (the server keeps campaign days in Tanzania time) ─────────────

const _eat = Duration(hours: 3);

/// `YYYY-MM-DD` of [utc] in Tanzania.
String eatDay(DateTime utc) =>
    utc.toUtc().add(_eat).toIso8601String().substring(0, 10);

/// The server keeps `endsAt` as the instant the campaign ends (00:00 EAT
/// after the last day); the last day to collect stamps is the day before.
String lastDayOf(DateTime endsAt) =>
    eatDay(endsAt.toUtc().subtract(const Duration(milliseconds: 1)));

/// "12 Jan 2027" in [language] for a `YYYY-MM-DD` day or an instant.
String campaignDay(Object? v, String language) {
  if (v == null) return '';
  final s = '$v';
  final d = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)
      ? DateTime.parse('${s}T09:00:00Z')
      : jdate(s);
  return d == null ? '' : rewardDate(d, language);
}

/// "12 Jan 2027, 14:05" (24-hour, EAT) for an instant.
String campaignStamp(Object? v, String language) {
  final d = jdate(v);
  return d == null ? '' : rewardStamp(d, language);
}

/// "TSh 1,250,000": the app's own money format.
String formatTzs(num n) => formatCurrency(n.round());

// ── The form (M7-5B) ─────────────────────────────────────────────────────────

const kCampaignTemplates = <String, Json>{
  'welcome_back': {
    'objective': 'retention',
    'stampsRequired': 4,
    'rewardValidityDays': 30,
    'audience': 'direct',
    'days': 60,
  },
  'consistent_member': {
    'objective': 'member_loyalty',
    'stampsRequired': 12,
    'rewardValidityDays': 30,
    'audience': 'direct',
    'days': 90,
  },
  'discover_classes': {
    'objective': 'service_discovery',
    'stampsRequired': 6,
    'rewardValidityDays': 30,
    'audience': 'both',
    'days': 60,
  },
  'regular_visitors': {
    'objective': 'attendance',
    'stampsRequired': 10,
    'rewardValidityDays': 30,
    'audience': 'both',
    'days': 90,
  },
};

const kCampaignBiFields = [
  'name',
  'description',
  'rewardName',
  'rewardDescription',
  'terms',
];

/// What the wizard holds. Numbers stay text while typed, so a half-typed value
/// is never silently coerced. Plain JSON, so it can be kept for recovery.
class CampaignForm {
  CampaignForm(this.v);
  final Json v;

  factory CampaignForm.blank(Json? settings, {DateTime? today}) {
    final start = (today ?? DateTime.now()).toUtc().add(
      const Duration(days: 7),
    );
    final pass = jmap(settings?['passDefaults']);
    return CampaignForm({
      for (final f in kCampaignBiFields) f: {'en': '', 'sw': ''},
      'objective': '',
      'audience': 'direct',
      'passVisitsRequired': '${jint(pass['visits'], 1)}',
      'passWindowDays': '${jint(pass['windowDays'], 30)}',
      'welcomeCredits': '0',
      'stampsRequired': '10',
      'rewardValidityDays': '30',
      'inventoryTotal': '50',
      'estimatedCostTzs': '',
      'startsAt': eatDay(start),
      'endsAt': eatDay(start.add(const Duration(days: 89))),
    });
  }

  factory CampaignForm.from(Json campaign, Json terms) {
    final cats = jstrings(terms['eligibleCategories']);
    final d = cats.contains('direct');
    final p = cats.contains('platform_pass');
    final end = jdate(terms['proposedEndsAt'] ?? campaign['endsAt']);
    final start = jdate(campaign['startsAt']);
    return CampaignForm({
      for (final f in kCampaignBiFields)
        f: {
          'en': '${jmap(terms[f])['en'] ?? ''}',
          'sw': '${jmap(terms[f])['sw'] ?? ''}',
        },
      'objective': '${terms['objective'] ?? ''}',
      'audience': d && p ? 'both' : (p ? 'platform_pass' : 'direct'),
      'passVisitsRequired': '${jint(terms['passVisitsRequired'], 1)}',
      'passWindowDays': '${jint(terms['passWindowDays'], 30)}',
      'welcomeCredits': '${jint(terms['welcomeCredits'])}',
      'stampsRequired': '${jint(terms['stampsRequired'])}',
      'rewardValidityDays': '${jint(terms['rewardValidityDays'])}',
      'inventoryTotal': '${jint(campaign['inventoryTotal'])}',
      'estimatedCostTzs': terms['estimatedCostTzs'] == null
          ? ''
          : '${jint(terms['estimatedCostTzs'])}',
      'startsAt': start == null ? '' : eatDay(start),
      'endsAt': end == null ? '' : lastDayOf(end),
    });
  }

  factory CampaignForm.decode(String raw) =>
      CampaignForm(Map<String, dynamic>.from(jsonDecode(raw) as Map));
  String encode() => jsonEncode(v);
  CampaignForm copy() => CampaignForm.decode(encode());
  bool same(CampaignForm other) => encode() == other.encode();

  String text(String field) => '${v[field] ?? ''}';
  void set(String field, String value) => v[field] = value;
  String bi(String field, String language) =>
      '${jmap(v[field])[language] ?? ''}';
  void setBi(String field, String language, String value) =>
      v[field] = {...jmap(v[field]), language: value};
  List<String> get categories => switch (text('audience')) {
    'both' => const ['direct', 'platform_pass'],
    'platform_pass' => const ['platform_pass'],
    _ => const ['direct'],
  };
  bool get missingSwahili => kCampaignBiFields.any(
    (f) => bi(f, 'en').trim().isNotEmpty && bi(f, 'sw').trim().isEmpty,
  );

  /// D-R88: a starter template only pre-fills existing fields; the campaign
  /// still needs validation and FitFlex approval. An audience the gym may not
  /// use falls back to direct members.
  void applyTemplate(String key, Json? settings) {
    final t = kCampaignTemplates[key]!;
    final allowed = jstrings(settings?['availableCategories']);
    final both =
        allowed.contains('direct') && allowed.contains('platform_pass');
    set('objective', '${t['objective']}');
    set('stampsRequired', '${t['stampsRequired']}');
    set('rewardValidityDays', '${t['rewardValidityDays']}');
    set(
      'audience',
      t['audience'] == 'both' && !both ? 'direct' : '${t['audience']}',
    );
    final start = DateTime.tryParse('${text('startsAt')}T00:00:00Z');
    if (start != null) {
      set(
        'endsAt',
        start
            .add(Duration(days: (t['days'] as int) - 1))
            .toIso8601String()
            .substring(0, 10),
      );
    }
  }

  static int? _int(String s) =>
      RegExp(r'^\d+$').hasMatch(s.trim()) ? int.parse(s.trim()) : null;

  /// The API body for create / edit / revise. Fields the gym may not use are
  /// left out (the server would refuse them). A value that is not a whole
  /// number is sent as typed, so the server names the field.
  Json body(Json? settings, {required bool isNew}) {
    Object n(String f, {String empty = ''}) {
      final raw = text(f).trim().isEmpty ? empty : text(f);
      return _int(raw) ?? raw;
    }

    final pass = categories.contains('platform_pass');
    final welcome = jmap(settings?['features'])['welcomeCredits'] == true;
    return {
      for (final f in kCampaignBiFields) f: jmap(v[f]),
      'objective': text('objective').isEmpty ? null : text('objective'),
      'eligibleCategories': categories,
      'stampsRequired': n('stampsRequired'),
      'rewardValidityDays': n('rewardValidityDays'),
      'estimatedCostTzs': n('estimatedCostTzs', empty: '0'),
      if (pass) 'passVisitsRequired': n('passVisitsRequired'),
      if (pass) 'passWindowDays': n('passWindowDays'),
      if (welcome) 'welcomeCredits': n('welcomeCredits', empty: '0'),
      if (isNew) 'startsAt': text('startsAt'),
      if (isNew) 'inventoryTotal': n('inventoryTotal'),
      'endsAt': text('endsAt'),
    };
  }

  /// D-R85: the partner's own planning estimate at [redemptionPercent].
  /// Never a FitFlex charge; the share is not stored.
  ({int max, int expected, int percent})? costPlan(int redemptionPercent) {
    final cost = _int(text('estimatedCostTzs'));
    final stock = _int(text('inventoryTotal'));
    if (cost == null || stock == null || stock <= 0) return null;
    final pct = redemptionPercent.clamp(0, 100);
    final max = cost * stock;
    return (
      max: max,
      expected: ((max * pct / 100) / 100).round() * 100,
      percent: pct,
    );
  }
}

// ── Draft recovery on this device ────────────────────────────────────────────

/// An unsaved draft kept for recovery after the app is closed, loses its
/// connection or is interrupted. Bound to the signed-in account and the gym.
class CampaignDraftStore {
  CampaignDraftStore(this.userId);
  final String userId;
  String _key(String gymId, String? campaignId) =>
      'ff.campaign.unsaved.$userId.$gymId.${campaignId ?? 'new'}';

  Future<({CampaignForm form, int? baseVersion, DateTime savedAt})?> read(
    String gymId,
    String? campaignId,
  ) async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(
        _key(gymId, campaignId),
      );
      if (raw == null) return null;
      final j = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      return (
        form: CampaignForm(jmap(j['form'])),
        baseVersion: j['baseVersion'] is num
            ? (j['baseVersion'] as num).toInt()
            : null,
        savedAt: jdate(j['savedAt']) ?? DateTime.now().toUtc(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> write(
    String gymId,
    String? campaignId,
    CampaignForm form,
    int? baseVersion,
  ) async {
    try {
      await (await SharedPreferences.getInstance()).setString(
        _key(gymId, campaignId),
        jsonEncode({
          'form': form.v,
          'baseVersion': baseVersion,
          'savedAt': DateTime.now().toUtc().toIso8601String(),
        }),
      );
    } catch (_) {
      /* not kept */
    }
  }

  Future<void> clear(String gymId, String? campaignId) async {
    try {
      await (await SharedPreferences.getInstance()).remove(
        _key(gymId, campaignId),
      );
    } catch (_) {
      /* nothing */
    }
  }
}

// ── Where a campaign stands ──────────────────────────────────────────────────

const kCampaignStages = [
  'draft',
  'with_owner',
  'with_fitflex',
  'approved',
  'running',
];
const kCampaignRevisable = ['scheduled', 'active', 'paused'];
const kCampaignEnded = ['completed', 'cancelled'];

String campaignStage(Json c, {required bool handoverReady}) {
  final status = '${c['status']}';
  if ('${c['displayStatus']}' == 'rejected') return 'changes_requested';
  if (status == 'draft') return handoverReady ? 'with_owner' : 'draft';
  if (status == 'pending_approval') return 'with_fitflex';
  if (status == 'scheduled') return 'approved';
  if (status == 'active' || status == 'paused') return 'running';
  return 'ended';
}

// ── One primary status (D-R131) ──────────────────────────────────────────────

/// Where a running or FitFlex-ended campaign stands, most serious first.
const kCampaignPrimaryOrder = [
  'terminated',
  'fitflex_restricted',
  'termination_review',
  'gym_paused',
  'enrolment_closed',
  'active',
];

/// What members can do now. null = does not apply at this stage.
typedef CampaignOperationsNow = ({
  bool? enrolment,
  bool? earning,
  bool? redemption,
});

/// D-R131: the one primary status of a campaign plus everything else that is
/// also in effect. The server's own answer is used when it sends one
/// (`primaryStatus`, `restrictions`, `operations`); otherwise the same
/// precedence is worked out from the fields every server sends. A review by
/// FitFlex (D-R132) is known only from the server.
({
  String? primary,
  List<String> restrictions,
  CampaignOperationsNow operations,
  bool underReview,
})
campaignStanding(Json c) {
  bool? flag(Object? v) => v is bool ? v : null;
  final status = '${c['status']}';
  if (c['restrictions'] is List && c['operations'] is Map) {
    final ops = jmap(c['operations']);
    final known = [
      for (final r in jstrings(c['restrictions']))
        if (kCampaignPrimaryOrder.contains(r)) r,
    ];
    final primary = '${c['primaryStatus']}';
    return (
      primary: kCampaignPrimaryOrder.contains(primary)
          ? primary
          : (known.isEmpty ? null : known.first),
      restrictions: known,
      operations: (
        enrolment: flag(ops['enrolment']),
        earning: flag(ops['earning']),
        redemption: flag(ops['redemption']),
      ),
      underReview: jmap(c['terminationReview'])['underReview'] == true,
    );
  }
  final running = status == 'active' || status == 'paused';
  final terminated = c['terminated'] == true;
  final byGym = '${c['holdBy']}' == 'owner';
  final restrictions = [
    if (terminated) 'terminated',
    if (status == 'paused' && c['holdBy'] != null && !byGym)
      'fitflex_restricted',
    if (status == 'paused' && byGym) 'gym_paused',
    if (c['enrolmentClosed'] == true && running) 'enrolment_closed',
  ];
  final blocked =
      status == 'paused' && '${c['redemptionWhileHeld']}' == 'blocked';
  final CampaignOperationsNow operations = terminated
      ? (
          enrolment: false,
          earning: false,
          redemption: kCampaignEnded.contains(status) ? null : !blocked,
        )
      : running || status == 'closing'
      ? (
          enrolment: status == 'active' && c['enrolmentClosed'] != true,
          earning: status == 'active',
          redemption: !blocked,
        )
      : (enrolment: null, earning: null, redemption: null);
  return (
    primary: restrictions.isNotEmpty
        ? restrictions.first
        : (status == 'active' ? 'active' : null),
    restrictions: restrictions,
    operations: operations,
    underReview: false,
  );
}

/// D-R133: a campaign FitFlex ended belongs with the ended ones, whatever is
/// still being settled for its members.
bool campaignIsOver(Json c) =>
    kCampaignEnded.contains('${c['status']}') || c['terminated'] == true;

/// Rewards a gym still owes its members (reserved, issued or being checked).
int campaignOwed(Json c) {
  if (c['outstandingCommitments'] is num) {
    return jint(c['outstandingCommitments']);
  }
  final inv = jmap(c['inventory']);
  return jint(inv['reservedProgressing']) +
      jint(inv['issuedOutstanding']) +
      jint(inv['underReview']);
}

/// The open draft a gym user may change now (a new campaign's draft, or a
/// revision draft).
Json? editableTerms(Json? c) {
  final open = c?['openTerms'];
  return open is Map && '${open['status']}' == 'draft' ? jmap(open) : null;
}

// ── Errors ───────────────────────────────────────────────────────────────────

const _known = {
  'version_conflict',
  'owner_required',
  'role_not_allowed',
  'active_campaign_exists',
  'validation_failed',
  'validation_blocked',
  'handover_stale',
  'gym_not_enabled',
  'gym_not_eligible',
  'feature_disabled',
  'acl_forbidden',
  'not_your_gym',
  'campaign_not_found',
  'no_draft',
  'enrolment_closed',
  'nothing_pending',
  'revision_open',
  'invalid_transition',
  'no_changes',
  'campaign_ended',
  'preview_stale',
  'confirmation_required',
  'use_close_enrolment',
  'not_an_increase',
  'below_committed',
  'pass_exposure_review_required',
  'admin_hold',
};

/// The message key for a refused or failed campaign request. Codes are never
/// shown to the gym.
String campaignErrorKey(Object error) {
  if (error is! ApiException) return 'pc.e.network';
  final code = error.code ?? '';
  if (_known.contains(code)) return 'pc.e.$code';
  if (error.status == 403) return 'pc.e.acl_forbidden';
  if (error.status == 404 && code.isEmpty) return 'pc.e.feature_disabled';
  return 'pc.e.generic';
}

String campaignErrorMessage(FFLocale locale, Object error) =>
    locale.t(campaignErrorKey(error));

/// True when the campaign area itself is closed to this person or switched
/// off, so the whole screen should say so rather than show a banner.
bool campaignAreaClosed(Object error) =>
    error is ApiException &&
    const {
      'acl_forbidden',
      'feature_disabled',
      'gym_not_enabled',
      'not_your_gym',
    }.contains(error.code ?? '');

/// Field problems from a refused save or a validation: path → message key.
Map<String, String> campaignFieldErrors(Object? fields) {
  const codes = {
    'required',
    'too_long',
    'out_of_range',
    'invalid',
    'not_allowed',
    'not_below_target',
    'before_start',
    'in_past',
    'too_long_campaign',
  };
  return {
    for (final f in jlist(fields))
      '${f['path']}'.split('.').first:
          'pc.fe.${codes.contains('${f['code']}') ? f['code'] : 'other'}',
  };
}

/// Fills `{name}` placeholders in a translated string.
String fill(String template, Map<String, Object?> values) {
  var out = template;
  values.forEach((k, v) => out = out.replaceAll('{$k}', '${v ?? ''}'));
  return out;
}

/// D-R134: the label key for a server field path (for "what still needs
/// fixing" and for changes FitFlex asked for). Every field the server can
/// name has its own label; a field this build does not know gets the general
/// "Campaign details" label, never a raw field name.
String campaignFieldLabelKey(String path) => switch (path.split('.').first) {
  'name' => 'pc.f.name',
  'description' => 'pc.f.description',
  'rewardName' => 'pc.f.rewardName',
  'rewardDescription' => 'pc.f.rewardDescription',
  'rewardType' => 'pc.f.rewardType',
  'terms' => 'pc.f.terms',
  'startsAt' => 'pc.f.startsAt',
  'endsAt' || 'proposedEndsAt' => 'pc.f.endsAt',
  'stampsRequired' => 'pc.f.stamps',
  'rewardValidityDays' => 'pc.f.validity',
  'inventoryTotal' => 'pc.f.inventory',
  'estimatedCostTzs' => 'pc.f.cost',
  'passVisitsRequired' => 'pc.f.passVisits',
  'passWindowDays' => 'pc.f.passWindow',
  'welcomeCredits' => 'pc.f.welcome',
  'eligibleCategories' => 'pc.who.title',
  'objective' => 'pc.start.goal',
  'rewardImageUrl' => 'pc.fl.rewardImageUrl',
  'qualifyingSources' => 'pc.fl.qualifyingSources',
  'visibility' => 'pc.fl.visibility',
  'version' => 'pc.fl.version',
  _ => 'pc.fl.other',
};

/// The wizard step that holds a server field.
String campaignStepOf(String path) => switch (path.split('.').first) {
  'objective' => 'start',
  'name' || 'description' => 'basics',
  'eligibleCategories' ||
  'passVisitsRequired' ||
  'passWindowDays' ||
  'welcomeCredits' => 'who',
  'inventoryTotal' || 'startsAt' || 'endsAt' || 'estimatedCostTzs' => 'dates',
  _ => 'reward',
};

/// D-R129: what FitFlex asked the gym to change on a rejected version.
///
/// The server sends `rejection` on a rejected version (category, the
/// partner-facing explanation, each required change). An older server, or an
/// older record, has only `requiredChanges`: then there is no category and no
/// explanation that may be shown, and the screen says so with a safe
/// sentence. FitFlex's private note is never in the answer this reads.
class CampaignRejection {
  const CampaignRejection({
    required this.category,
    required this.explanation,
    required this.legacy,
    required this.changes,
  });
  final String? category;
  final String? explanation;
  final bool legacy;
  final List<({String? field, String message})> changes;
}

const kCampaignRejectionCategories = {
  'information_unclear',
  'reward_details',
  'eligibility_rules',
  'dates_duration',
  'stock_or_cost',
  'content_or_image',
  'policy_compliance',
  'other',
};

/// Fields the builder can open directly (a required change links to them).
const kCampaignEditableFields = {
  'name',
  'description',
  'rewardName',
  'rewardDescription',
  'terms',
  'eligibleCategories',
  'stampsRequired',
  'rewardValidityDays',
  'estimatedCostTzs',
  'passVisitsRequired',
  'passWindowDays',
  'welcomeCredits',
  'objective',
  'startsAt',
  'endsAt',
  'inventoryTotal',
  'rewardType',
};

List<({String? field, String message})> _rejectionChanges(Object? raw) => [
  for (final r in jlist(raw))
    if ('${r['message'] ?? ''}'.trim().isNotEmpty)
      (
        field: r['field'] is String && '${r['field']}'.isNotEmpty
            ? '${r['field']}'.split('.').first
            : null,
        message: '${r['message']}',
      ),
];

/// Null unless [terms] is a rejected version.
CampaignRejection? campaignRejectionOf(Json? terms) {
  if (terms == null || '${terms['status']}' != 'rejected') return null;
  final sent = terms['rejection'];
  if (sent is Map) {
    final r = jmap(sent);
    final category = '${r['category'] ?? ''}';
    final explanation = '${r['explanation'] ?? ''}'.trim();
    return CampaignRejection(
      category: kCampaignRejectionCategories.contains(category)
          ? category
          : null,
      explanation: explanation.isEmpty ? null : explanation,
      legacy: r['legacy'] == true,
      changes: _rejectionChanges(r['requiredChanges']),
    );
  }
  return CampaignRejection(
    category: null,
    explanation: null,
    legacy: true,
    changes: _rejectionChanges(terms['requiredChanges']),
  );
}

/// The wizard step a required change opens: its field's step, or the first
/// editable step for a change about the whole campaign.
String campaignStepOfChange(String? field) =>
    field == null || field.isEmpty || field == 'campaign'
    ? 'basics'
    : campaignStepOf(field);
