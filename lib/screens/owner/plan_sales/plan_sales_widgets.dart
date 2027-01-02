import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../shared/cash_book/cash_book_models.dart' show cashDay;
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/formatters.dart';
import '../../../shared/i18n.dart';
import '../cash_book/cash_book_text.dart' show cashDayShort, cashPassName;

/// A text with its `{name}` parts filled in.
String planText(
  BuildContext context,
  String key, [
  Map<String, Object> parts = const {},
]) {
  var text = context.tr(key);
  parts.forEach((k, v) => text = text.replaceAll('{$k}', '$v'));
  return text;
}

/// 17 for 17.0, and 12.5 as it is.
String planPct(num v) => v == v.roundToDouble() ? '${v.round()}%' : '$v%';

/// "11 – 17 Jan 2027", and "28 Dec – 3 Jan 2027" across two months.
String planWeek(String from, String to) {
  final (a, b) = (cashDay(from), cashDay(to));
  final first = DateFormat(a.month == b.month ? 'd' : 'd MMM').format(a);
  return '$first – ${DateFormat('d MMM y').format(b)}';
}

/// "Weekly pass · 10 Jan".
String planAndDay(
  BuildContext context, {
  required String kind,
  required String? name,
  required bool forTrainer,
  required String day,
}) {
  final plan = cashPassName(context, kind, name);
  return [
    forTrainer ? planText(context, 'planSales.trainer', {'plan': plan}) : plan,
    cashDayShort(day),
  ].join(' · ');
}

/// The gym's share in large, then how it was reached.
class PlanTotals extends StatelessWidget {
  const PlanTotals({
    super.key,
    required this.label,
    required this.amountKey,
    required this.amountTzs,
    required this.soldTzs,
    required this.refundedTzs,
    required this.commissionTzs,
  });

  final String label;
  final Key amountKey;
  final int amountTzs;
  final int soldTzs;
  final int refundedTzs;
  final int commissionTzs;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme.apply(
      displayColor: FFTokens.onVolt,
      bodyColor: FFTokens.onVolt,
    );
    Widget line(String key, int amount) => Padding(
      padding: const EdgeInsets.only(top: FFTokens.spacingXs),
      child: Row(
        children: [
          Expanded(child: Text(context.tr(key), style: text.bodyMedium)),
          const SizedBox(width: FFTokens.spacingSm),
          Text(
            formatMoney(amount),
            textAlign: TextAlign.end,
            style: text.titleSmall,
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(
        top: FFTokens.spacingXs,
        bottom: FFTokens.spacingSm,
      ),
      child: FFSurface(
        color: FFTokens.volt,
        child: Padding(
          padding: const EdgeInsets.all(FFTokens.spacingMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: text.labelLarge),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatCurrency(amountTzs),
                  key: amountKey,
                  style: text.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: FFTokens.spacingXs),
              line('planSales.paid', soldTzs),
              if (refundedTzs != 0) line('planSales.refunds', -refundedTzs),
              line('planSales.commission', -commissionTzs),
            ],
          ),
        ),
      ),
    );
  }
}

/// Who bought it and the gym's share, small lines under it, then badges.
class PlanRow extends StatelessWidget {
  const PlanRow({
    super.key,
    required this.who,
    required this.amount,
    required this.details,
    this.badges = const [],
  });

  final String? who;
  final String amount;
  final List<String> details;
  final List<Widget> badges;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: FFTokens.spacingXs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    who ?? context.tr('cashBook.member.unknown'),
                    style: text.labelLarge,
                  ),
                ),
                const SizedBox(width: FFTokens.spacingSm),
                Expanded(
                  flex: 2,
                  child: Text(
                    amount,
                    textAlign: TextAlign.end,
                    style: text.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            for (final d in details) Text(d, style: text.bodySmall),
            if (badges.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: FFTokens.spacingXs),
                child: Wrap(
                  spacing: FFTokens.spacingXs,
                  runSpacing: FFTokens.spacingXs,
                  children: badges,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
