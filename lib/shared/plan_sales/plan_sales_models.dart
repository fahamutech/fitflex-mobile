Map<String, dynamic> _map(Object? v) =>
    v is Map ? v.cast<String, dynamic>() : const {};
int _int(Object? v) => v is num ? v.toInt() : 0;

/// One of the gym's own plans, bought in the app. Every amount is the
/// server's: the app works out none of them.
class PlanSale {
  const PlanSale({
    required this.id,
    required this.buyer,
    required this.kind,
    required this.planName,
    required this.forTrainer,
    required this.onDate,
    required this.priceTzs,
    required this.refundedTzs,
    required this.commissionPct,
    required this.commissionTzs,
    required this.gymTzs,
    required this.state,
  });

  factory PlanSale.fromJson(Map<String, dynamic> j) {
    final plan = _map(j['plan']);
    return PlanSale(
      id: '${j['id']}',
      buyer: j['buyer'] as String?,
      kind: '${plan['kind'] ?? 'other'}',
      planName: plan['name'] as String?,
      forTrainer: plan['forTrainer'] == true,
      onDate: '${j['onDate']}',
      priceTzs: _int(j['priceTzs']),
      refundedTzs: _int(j['refundedTzs']),
      commissionPct: (j['commissionPct'] as num?) ?? 0,
      commissionTzs: _int(j['commissionTzs']),
      gymTzs: _int(j['gymTzs']),
      state: '${j['state']}',
    );
  }

  final String id;
  final String? buyer;

  /// daily | weekly | monthly | custom | other.
  final String kind;

  /// The gym's own name for a custom pass.
  final String? planName;
  final bool forTrainer;
  final String onDate;
  final int priceTzs;
  final int refundedTzs;
  final num commissionPct;
  final int commissionTzs;
  final int gymTzs;

  /// waiting | part_refunded | refunded.
  final String state;
}

/// One month of a gym's own plans sold in the app
/// (fitflex-functions docs/gym-plan-sales.md).
class PlanSalesMonth {
  const PlanSalesMonth({
    required this.gymName,
    required this.month,
    required this.today,
    required this.startsOn,
    required this.count,
    required this.soldTzs,
    required this.refundedTzs,
    required this.commissionTzs,
    required this.gymTzs,
    required this.sales,
    required this.moreSales,
  });

  factory PlanSalesMonth.fromJson(Map<String, dynamic> j) {
    final totals = _map(j['totals']);
    final sales = j['sales'];
    return PlanSalesMonth(
      gymName: '${_map(j['gym'])['name'] ?? ''}',
      month: '${j['month']}',
      today: '${j['today']}',
      startsOn: '${j['startsOn']}',
      count: _int(totals['count']),
      soldTzs: _int(totals['soldTzs']),
      refundedTzs: _int(totals['refundedTzs']),
      commissionTzs: _int(totals['commissionTzs']),
      gymTzs: _int(totals['gymTzs']),
      sales: [
        if (sales is List)
          for (final s in sales.whereType<Map>()) PlanSale.fromJson(s.cast()),
      ],
      moreSales: j['moreSales'] == true,
    );
  }

  final String gymName;

  /// "2027-01".
  final String month;
  final String today;

  /// The first day whose sales count.
  final String startsOn;
  final int count;
  final int soldTzs;
  final int refundedTzs;
  final int commissionTzs;
  final int gymTzs;
  final List<PlanSale> sales;
  final bool moreSales;

  bool get isCurrent => today.startsWith(month);
  bool get isFirst => startsOn.startsWith(month);
}
