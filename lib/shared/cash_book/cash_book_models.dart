import 'dart:math';

/// The server's lists and limits (fitflex-functions
/// src/shared/gym-cash-book.mjs).
const cashInCategories = [
  'pass',
  'drinks',
  'products',
  'studio_rent',
  'parking',
  'other',
];
const cashOutCategories = [
  'electricity',
  'water',
  'rent',
  'salaries',
  'cleaning',
  'maintenance',
  'equipment',
  'internet',
  'security',
  'tax_licences',
  'marketing',
  'other',
];
const cashMethods = ['cash', 'mobile_money', 'bank', 'other'];
const cashMaxAmountTzs = 1000000000;

/// How long a pass that is on no list may run.
const cashMaxDuration = {'days': 730, 'weeks': 104, 'months': 24};
const cashMaxNote = 200;

Map<String, dynamic> _map(Object? v) =>
    v is Map ? v.cast<String, dynamic>() : const {};
List<Map<String, dynamic>> _maps(Object? v) =>
    v is List ? [for (final e in v.whereType<Map>()) e.cast()] : const [];
int _int(Object? v) => v is num ? v.toInt() : 0;

/// A YYYY-MM-DD calendar day, kept as it is in every time zone.
DateTime cashDay(String day) =>
    DateTime.tryParse(day.length >= 10 ? day.substring(0, 10) : day) ??
    DateTime(2000);
String cashDayText(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "2026-12" plus [months].
String cashMonthPlus(String month, int months) {
  final d = cashDay('$month-01');
  return cashDayText(DateTime(d.year, d.month + months)).substring(0, 7);
}

/// One entry per tap on Save, however often it is sent.
String newCashEntryRef([Random? random]) {
  final r = random ?? Random.secure();
  return 'cash_${List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
}

/// A pass the gym sells, from its rate card: a day, week or month plan, or
/// one of its own.
class CashPassOption {
  const CashPassOption({
    required this.kind,
    this.planId,
    this.name,
    this.priceTzs,
    this.people = 1,
  });

  factory CashPassOption.fromJson(Map<String, dynamic> j) => CashPassOption(
    kind: '${j['kind']}',
    planId: j['planId'] as String?,
    name: j['name'] as String?,
    priceTzs: j['priceTzs'] is num ? _int(j['priceTzs']) : null,
    people: max(1, _int(j['people'])),
  );

  /// daily | weekly | monthly | custom | other (on no list).
  final String kind;
  final String? planId;
  final String? name;
  final int? priceTzs;

  /// How many people it covers.
  final int people;

  String get id => planId ?? kind;
}

/// The pass in an entry, as it was on the day it was sold.
class CashSoldPass {
  const CashSoldPass({required this.kind, this.name});

  static CashSoldPass? fromJson(Object? v) {
    final j = _map(v);
    return j['kind'] == null
        ? null
        : CashSoldPass(kind: '${j['kind']}', name: j['name'] as String?);
  }

  final String kind;
  final String? name;
}

/// Who bought the pass in an entry.
class CashSoldTo {
  const CashSoldTo({required this.state, this.name});

  static CashSoldTo? fromJson(Object? v) {
    final j = _map(v);
    return j['state'] == null
        ? null
        : CashSoldTo(state: '${j['state']}', name: j['name'] as String?);
  }

  /// member | invited (has not accepted yet) | lapsed (never accepted)
  final String state;
  final String? name;
}

/// Something the owner wrote down.
class CashEntry {
  const CashEntry({
    required this.id,
    required this.isIn,
    required this.category,
    required this.amountTzs,
    required this.onDate,
    required this.method,
    this.note,
    this.pass,
    this.soldTo,
  });

  factory CashEntry.fromJson(Map<String, dynamic> j) => CashEntry(
    id: '${j['id']}',
    isIn: j['direction'] == 'in',
    category: '${j['category']}',
    amountTzs: _int(j['amountTzs']),
    onDate: '${j['onDate']}',
    method: '${j['method']}',
    note: j['note'] as String?,
    pass: CashSoldPass.fromJson(j['pass']),
    soldTo: CashSoldTo.fromJson(j['member']),
  );

  final String id;
  final bool isIn;
  final String category;
  final int amountTzs;
  final String onDate;
  final String method;
  final String? note;
  final CashSoldPass? pass;
  final CashSoldTo? soldTo;
}

/// One change kept on an entry.
class CashEntryChange {
  const CashEntryChange({
    required this.action,
    required this.at,
    this.by,
    this.beforeTzs,
    this.afterTzs,
  });

  factory CashEntryChange.fromJson(Map<String, dynamic> j) => CashEntryChange(
    action: '${j['action']}',
    at: '${j['at']}',
    by: j['by'] as String?,
    beforeTzs: j['before'] is Map ? _int(_map(j['before'])['amountTzs']) : null,
    afterTzs: j['after'] is Map ? _int(_map(j['after'])['amountTzs']) : null,
  );

  /// added | corrected | removed
  final String action;
  final String at;
  final String? by;
  final int? beforeTzs;
  final int? afterTzs;
}

class CashCategoryTotal {
  const CashCategoryTotal(this.category, this.totalTzs, this.count);

  factory CashCategoryTotal.fromJson(Map<String, dynamic> j) =>
      CashCategoryTotal(
        '${j['category']}',
        _int(j['totalTzs']),
        _int(j['count']),
      );

  final String category;
  final int totalTzs;
  final int count;
}

/// One month of a gym's money.
class CashBookMonth {
  const CashBookMonth({
    required this.gymName,
    required this.month,
    required this.today,
    required this.inTzs,
    required this.fitflexPaidTzs,
    required this.deskTzs,
    required this.deskCount,
    required this.recordedIn,
    required this.outTzs,
    required this.recordedOut,
    required this.leftTzs,
    required this.previousMonth,
    required this.previousOutTzs,
    required this.waitingTzs,
    required this.appSalesCount,
    required this.appSalesTzs,
    required this.missingDays,
    required this.passes,
    required this.entries,
    required this.removed,
    required this.moreEntries,
  });

  factory CashBookMonth.fromJson(Map<String, dynamic> j) {
    final money = _map(j['in']);
    final spent = _map(j['out']);
    final desk = _map(money['desk']);
    final app = _map(j['appSales']);
    final previous = _map(j['previous']);
    List<CashCategoryTotal> totals(Object? v) => [
      for (final t in _maps(v)) CashCategoryTotal.fromJson(t),
    ];
    return CashBookMonth(
      gymName: '${_map(j['gym'])['name'] ?? ''}',
      month: '${j['month']}',
      today: '${j['today']}',
      inTzs: _int(money['totalTzs']),
      fitflexPaidTzs: _int(money['fitflexPaidTzs']),
      deskTzs: _int(desk['totalTzs']),
      deskCount: _int(desk['count']),
      recordedIn: totals(money['recorded']),
      outTzs: _int(spent['totalTzs']),
      recordedOut: totals(spent['recorded']),
      leftTzs: _int(j['leftTzs']),
      previousMonth: '${previous['month'] ?? ''}',
      previousOutTzs: _int(previous['outTzs']),
      waitingTzs: _int(j['waitingTzs']),
      appSalesCount: _int(app['count']),
      appSalesTzs: _int(app['paidByMembersTzs']),
      missingDays: [
        for (final d in j['missingDays'] as List? ?? const []) '$d',
      ],
      passes: [for (final p in _maps(j['passes'])) CashPassOption.fromJson(p)],
      entries: [for (final e in _maps(j['entries'])) CashEntry.fromJson(e)],
      removed: [for (final e in _maps(j['removed'])) CashEntry.fromJson(e)],
      moreEntries: j['moreEntries'] == true,
    );
  }

  final String gymName;

  /// YYYY-MM
  final String month;

  /// The server's calendar day (East Africa Time), YYYY-MM-DD.
  final String today;
  final int inTzs;
  final int fitflexPaidTzs;
  final int deskTzs;
  final int deskCount;
  final List<CashCategoryTotal> recordedIn;
  final int outTzs;
  final List<CashCategoryTotal> recordedOut;
  final int leftTzs;
  final String previousMonth;
  final int previousOutTzs;

  /// FitFlex money not paid to the gym yet. In no total.
  final int waitingTzs;

  /// Plans and passes members bought in the app. In no total.
  final int appSalesCount;
  final int appSalesTzs;
  final List<String> missingDays;
  final List<CashPassOption> passes;
  final List<CashEntry> entries;
  final List<CashEntry> removed;
  final bool moreEntries;

  bool get isCurrent => today.startsWith(month);
}
