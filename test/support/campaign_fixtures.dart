// Synthetic partner-campaign answers in the shape of the M7-1 API.
const cGym = 'gym_a';
const cBase = '/owner/loyalty/gyms/gym_a';

const cOwner = {
  'id': 'usr_own',
  'userType': 'gym_operator',
  'displayName': 'Demo Owner',
};
const cManager = {
  'id': 'usr_mgr',
  'userType': 'gym_staff',
  'aclPermissions': ['members', 'loyalty_manage'],
};
const cRedeemer = {
  'id': 'usr_stf',
  'userType': 'gym_staff',
  'aclPermissions': ['checkins', 'loyalty_redeem'],
};
const cBothStaff = {
  'id': 'usr_both',
  'userType': 'gym_staff',
  'aclPermissions': ['loyalty_manage', 'loyalty_redeem'],
};
const cPlainStaff = {
  'id': 'usr_plain',
  'userType': 'gym_staff',
  'aclPermissions': ['checkins'],
};

Map<String, dynamic> cBi(String en, String sw) => {'en': en, 'sw': sw};

const _ownerCaps = [
  'campaign.view',
  'campaign.manage',
  'campaign.submit',
  'campaign.withdraw',
  'campaign.discard',
  'campaign.pause',
  'campaign.resume',
  'campaign.cancel',
  'campaign.close_enrolment',
  'campaign.inventory',
  'campaign.handover.return',
  'notice.view',
  'report.view',
  'participants.view',
  'reward.redeem',
];
const _managerCaps = [
  'campaign.view',
  'campaign.manage',
  'campaign.discard',
  'campaign.pause',
  'campaign.resume',
  'campaign.handover',
  'notice.view',
  'report.view',
  'participants.view',
];

Map<String, dynamic> cSettings({
  bool owner = true,
  bool enabled = true,
  List<String> categories = const ['direct', 'platform_pass'],
  bool welcome = true,
  List<String>? caps,
}) => {
  'gymId': cGym,
  'enablement': {
    'enabled': enabled,
    'stampsEnabled': true,
    'allowedCategories': categories,
  },
  'availableCategories': categories,
  'features': {
    'platformMembers': categories.contains('platform_pass'),
    'sponsoredMembers': false,
    'welcomeCredits': welcome,
  },
  'limits': {
    'stampsRequired': [2, 30],
    'rewardValidityDays': [7, 90],
    'estimatedCostTzs': [0, 1000000],
    'inventoryTotal': [1, 5000],
    'maxCampaignDays': 180,
    'nameMax': 60,
    'descriptionMax': 240,
    'termsMax': 600,
  },
  'passDefaults': {'visits': 2, 'windowDays': 30},
  'passWindows': [30, 60, 90],
  'welcomeMax': 5,
  'objectives': [
    'new_customers',
    'retention',
    'attendance',
    'pass_conversion',
    'service_discovery',
    'member_loyalty',
  ],
  'rewardTypes': ['in_kind'],
  'pauseReasonCategories': [
    'reward_unavailable',
    'equipment_failure',
    'staffing_issue',
    'temporary_closure',
    'configuration_issue',
    'suspected_misuse',
    'other',
  ],
  'you': {
    'role': owner ? 'owner' : 'manager',
    'capabilities': caps ?? (owner ? _ownerCaps : _managerCaps),
    'permissions': {'manage': true, 'redeem': owner},
  },
};

Map<String, dynamic> cTerms({
  String id = 'ltm_1',
  int version = 1,
  String status = 'approved',
  int stamps = 5,
  String reward = 'Free smoothie',
  List<String> categories = const ['direct'],
  int cost = 5000,
  String? proposedEndsAt,
  List<Map<String, dynamic>>? requiredChanges,
}) => {
  'id': id,
  'version': version,
  'status': status,
  'name': cBi('Five visits, one smoothie', 'Ziara tano, smoothie moja'),
  'description': cBi('Come in and collect stamps', 'Njoo ukusanye mihuri'),
  'rewardName': cBi(reward, 'Smoothie ya bure'),
  'rewardDescription': cBi(
    'One smoothie at the bar',
    'Smoothie moja kwenye baa',
  ),
  'terms': cBi(
    'One reward per member. No cash value.',
    'Zawadi moja kwa kila mwanachama.',
  ),
  'objective': 'attendance',
  'eligibleCategories': categories,
  'stampsRequired': stamps,
  'rewardValidityDays': 30,
  'welcomeCredits': 0,
  'passVisitsRequired': categories.contains('platform_pass') ? 2 : null,
  'passWindowDays': 30,
  'estimatedCostTzs': cost,
  'proposedEndsAt': proposedEndsAt,
  'submittedAt': '2027-01-05T08:00:00.000Z',
  'decidedAt': status == 'rejected' ? '2027-01-06T08:00:00.000Z' : null,
  'requiredChanges': requiredChanges,
};

Map<String, dynamic> cInventory({
  int total = 50,
  int committed = 10,
  int redeemed = 2,
}) => {
  'total': total,
  'committed': committed,
  'available': total - committed,
  'reservedProgressing': committed - redeemed - 1 < 0
      ? 0
      : committed - redeemed - 1,
  'issuedOutstanding': committed > redeemed ? 1 : 0,
  'underReview': 0,
  'redeemed': redeemed,
  'released': 0,
  'expired': 0,
  'voided': 0,
};

Map<String, dynamic> cCampaign({
  String id = 'lcp_1',
  String status = 'active',
  String? displayStatus,
  int version = 4,
  Map<String, dynamic>? current,
  Map<String, dynamic>? open,
  bool noCurrent = false,
  int total = 50,
  int committed = 10,
  Map<String, dynamic> extra = const {},
  List<Map<String, dynamic>>? versions,
}) => {
  'id': id,
  'gymId': cGym,
  'status': status,
  'displayStatus': displayStatus ?? status,
  'version': version,
  'startsAt': '2027-01-09T21:00:00.000Z',
  'endsAt': '2027-04-09T21:00:00.000Z',
  'inventoryTotal': total,
  'committedCount': committed,
  'inventory': noCurrent
      ? null
      : cInventory(total: total, committed: committed),
  'enrolmentClosed': false,
  'terminated': false,
  'currentTerms': noCurrent ? null : (current ?? cTerms()),
  'openTerms': open,
  'termsVersions':
      versions ?? [?(noCurrent ? null : (current ?? cTerms())), ?open],
  ...extra,
};

Map<String, dynamic> cRow({
  String id = 'lcp_1',
  String status = 'active',
  String? displayStatus,
  String name = 'Five visits, one smoothie',
  int total = 50,
  int committed = 10,
  int members = 9,
  List<String> attention = const [],
  String? warning,
}) => {
  'inventoryWarning': warning,
  'id': id,
  'status': status,
  'displayStatus': displayStatus ?? status,
  'name': cBi(name, '$name (SW)'),
  'rewardName': cBi('Free smoothie', 'Smoothie ya bure'),
  'startsAt': '2027-01-09T21:00:00.000Z',
  'endsAt': '2027-04-09T21:00:00.000Z',
  'activeMembers': members,
  'inventory': {'total': total, 'committed': committed},
  'attention': attention,
};

Map<String, dynamic> cOverview(
  List<Map<String, dynamic>> rows, {
  int attention = 0,
}) => {
  'overview': {
    'totals': {
      'live': rows.where((r) => r['status'] == 'active').length,
      'needsAttention': attention,
      'activeMembers': rows.fold<int>(
        0,
        (a, r) => a + (r['activeMembers'] as int),
      ),
      'available': rows.fold<int>(
        0,
        (a, r) =>
            a +
            ((r['inventory'] as Map)['total'] as int) -
            ((r['inventory'] as Map)['committed'] as int),
      ),
    },
    'campaigns': rows,
  },
};

Map<String, dynamic> cNotice(
  String id,
  String kind, {
  bool read = false,
  bool resolved = false,
  bool ack = false,
  bool action = false,
  String? by,
}) => {
  'id': id,
  'kind': kind,
  'campaignId': 'lcp_1',
  'read': read,
  'resolved': resolved,
  'acknowledgeable': ack,
  'actionRequired': action,
  'createdAt': '2027-01-15T07:05:00.000Z',
  'by': by == null ? null : {'name': by},
};

Map<String, dynamic> cNotices(List<Map<String, dynamic>> items) => {
  'notices': {
    'unread': items.where((n) => n['read'] != true).length,
    'openActions': items
        .where((n) => n['actionRequired'] == true && n['resolved'] != true)
        .length,
    'items': items,
  },
};

Map<String, dynamic> cHandover({
  Map<String, dynamic>? current,
  List<Map<String, dynamic>> history = const [],
}) => {
  'handover': {'current': current, 'history': history},
};
