Map<String, dynamic> _map(Object? v) =>
    v is Map ? v.cast<String, dynamic>() : const {};
int _int(Object? v) => v is num ? v.toInt() : 0;

/// What FitFlex owes a gym for one week of its own plans sold in the app
/// (fitflex-functions docs/gym-plan-statements.md). Every amount is the
/// server's.
class PlanStatement {
  const PlanStatement({
    required this.id,
    required this.from,
    required this.to,
    required this.saleCount,
    required this.soldTzs,
    required this.refundedTzs,
    required this.commissionTzs,
    required this.netTzs,
    required this.status,
    required this.onHold,
    required this.paidAt,
    required this.paymentReference,
    required this.paidToProvider,
    required this.paidToLast4,
  });

  factory PlanStatement.fromJson(Map<String, dynamic> j) {
    final to = _map(j['paidTo']);
    return PlanStatement(
      id: '${j['id']}',
      from: '${j['periodStartDate']}',
      to: '${j['periodEndDate']}',
      saleCount: _int(j['saleCount']),
      soldTzs: _int(j['soldTzs']),
      refundedTzs: _int(j['refundedTzs']),
      commissionTzs: _int(j['commissionTzs']),
      netTzs: _int(j['finalNetTzs']),
      status: '${j['status']}',
      onHold: j['onHold'] == true,
      paidAt: DateTime.tryParse('${j['paidAt'] ?? ''}'),
      paymentReference: j['paymentReference'] as String?,
      paidToProvider: to['provider'] as String?,
      paidToLast4: to['accountLast4'] as String?,
    );
  }

  final String id;

  /// Monday and Sunday of the week, "2027-01-11".
  final String from;
  final String to;

  /// Sales that appear for the first time.
  final int saleCount;
  final int soldTzs;
  final int refundedTzs;
  final int commissionTzs;
  final int netTzs;

  /// submitted | approved | payable | paid.
  final String status;
  final bool onHold;
  final DateTime? paidAt;
  final String? paymentReference;
  final String? paidToProvider;
  final String? paidToLast4;

  bool get isPaid => status == 'paid';
}

/// A gym's statements, and whether its payout account is ready.
class PlanStatements {
  const PlanStatements({
    required this.gymName,
    required this.statements,
    required this.blockedBy,
  });

  factory PlanStatements.fromJson(Map<String, dynamic> j) {
    final rows = j['statements'];
    return PlanStatements(
      gymName: '${_map(j['gym'])['name'] ?? ''}',
      statements: [
        if (rows is List)
          for (final s in rows.whereType<Map>())
            PlanStatement.fromJson(s.cast()),
      ],
      blockedBy: j['payoutReady'] == false
          ? '${j['payoutBlockedBy'] ?? 'other'}'
          : null,
    );
  }

  final String gymName;

  /// Newest week first.
  final List<PlanStatement> statements;

  /// Why the gym can't be paid yet; null when it can.
  final String? blockedBy;
}

/// One sale on a statement. A refund has a negative [payoutTzs].
class PlanStatementLine {
  const PlanStatementLine({
    required this.id,
    required this.kind,
    required this.part,
    required this.parts,
    required this.soldOn,
    required this.planKind,
    required this.planName,
    required this.forTrainer,
    required this.buyer,
    required this.soldTzs,
    required this.refundedTzs,
    required this.commissionPct,
    required this.commissionTzs,
    required this.payoutTzs,
  });

  factory PlanStatementLine.fromJson(Map<String, dynamic> j) {
    final plan = _map(j['plan']);
    return PlanStatementLine(
      id: '${j['id']}',
      kind: '${j['kind']}',
      part: _int(j['part']),
      parts: _int(j['parts']),
      soldOn: '${j['soldOn']}',
      planKind: '${plan['kind'] ?? 'other'}',
      planName: plan['name'] as String?,
      forTrainer: plan['forTrainer'] == true,
      buyer: j['buyer'] as String?,
      soldTzs: _int(j['soldTzs']),
      refundedTzs: _int(j['refundedTzs']),
      commissionPct: (j['commissionPct'] as num?) ?? 0,
      commissionTzs: _int(j['commissionTzs']),
      payoutTzs: _int(j['payoutTzs']),
    );
  }

  final String id;

  /// sale | part | refund | cancelled | correction.
  final String kind;

  /// The month a long pass has reached, of [parts].
  final int part;
  final int parts;
  final String soldOn;
  final String planKind;
  final String? planName;
  final bool forTrainer;
  final String? buyer;
  final int soldTzs;
  final int refundedTzs;
  final num commissionPct;
  final int commissionTzs;
  final int payoutTzs;

  /// A sale, or the next month of one; the others change an earlier line.
  bool get isSale => kind == 'sale' || kind == 'part';
}

class PlanStatementDetail {
  const PlanStatementDetail({required this.statement, required this.lines});

  factory PlanStatementDetail.fromJson(Map<String, dynamic> j) {
    final rows = j['lines'];
    return PlanStatementDetail(
      statement: PlanStatement.fromJson(_map(j['statement'])),
      lines: [
        if (rows is List)
          for (final l in rows.whereType<Map>())
            PlanStatementLine.fromJson(l.cast()),
      ],
    );
  }

  final PlanStatement statement;
  final List<PlanStatementLine> lines;
}
