import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../shared/api_error_message.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/formatters.dart';
import '../../../shared/i18n.dart';
import '../../../shared/plan_sales/plan_sales_models.dart';
import '../cash_book/cash_book_text.dart';
import '../widgets/owner_month_picker.dart';

/// The gym's own plans and passes that were bought in the app, with FitFlex's
/// commission and what is left for the gym (fitflex-functions
/// docs/gym-plan-sales.md). Shown only; owners only; the server checks.
class OwnerPlanSalesPage extends StatefulWidget {
  const OwnerPlanSalesPage({super.key, required this.gymId});

  final String gymId;

  @override
  State<OwnerPlanSalesPage> createState() => _OwnerPlanSalesPageState();
}

class _OwnerPlanSalesPageState extends State<OwnerPlanSalesPage> {
  PlanSalesMonth? _month;
  String? _error;
  bool _loading = false;
  bool _started = false;
  int _asked = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load({String? month}) async {
    final ask = ++_asked;
    setState(() {
      _loading = true;
      _error = null;
    });
    final locale = FFLocaleScope.of(context);
    try {
      final got = await AppScope.of(
        context,
      ).api.ownerPlanSales(widget.gymId, month: month ?? _month?.month);
      if (!mounted || ask != _asked) return;
      setState(() {
        _month = got;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || ask != _asked) return;
      setState(() {
        _error = errorMessage(locale, e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = _month;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('planSales.title')),
            if (m != null && m.gymName.isNotEmpty)
              Text(
                m.gymName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
      body: m == null
          ? Center(
              child: _error == null
                  ? const FFSpinner()
                  : Padding(
                      padding: const EdgeInsets.all(FFTokens.spacingMd),
                      child: FFErrorState(message: _error, onRetry: _load),
                    ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(FFTokens.spacingMd),
                children: _content(context, m),
              ),
            ),
    );
  }

  List<Widget> _content(BuildContext context, PlanSalesMonth m) {
    final small = Theme.of(context).textTheme.bodySmall;
    return [
      OwnerMonthPicker(
        month: m.month,
        hasBefore: !_loading && !m.isFirst && m.startsOn.compareTo(m.month) < 0,
        hasAfter: !_loading && !m.isCurrent,
        onMonth: (month) => _load(month: month),
      ),
      if (_error case final error?) ...[
        FFAlert(message: error, tone: FFAlertTone.error),
        const SizedBox(height: FFTokens.spacingSm),
      ],
      _Totals(month: m),
      if (m.sales.isEmpty)
        FFEmptyState(
          icon: Icons.confirmation_number_outlined,
          title: context.tr('planSales.none'),
          body: context.tr('planSales.noneSub'),
        )
      else ...[
        FFSectionTitle(_fill(context, 'planSales.sold', {'n': m.count})),
        FFCard(
          child: Column(
            children: [
              for (final (i, s) in m.sales.indexed) ...[
                if (i > 0) const Divider(),
                _SaleRow(key: Key('plan-sale-${s.id}'), sale: s),
              ],
            ],
          ),
        ),
        if (m.moreSales) Text(context.tr('planSales.more'), style: small),
      ],
      const SizedBox(height: FFTokens.spacingSm),
      Text(context.tr('planSales.note'), style: small),
      if (m.isFirst) ...[
        const SizedBox(height: FFTokens.spacingXs),
        Text(
          _fill(context, 'planSales.from', {'day': cashDayShort(m.startsOn)}),
          style: small,
        ),
      ],
    ];
  }
}

String _fill(BuildContext context, String key, Map<String, Object> parts) {
  var text = context.tr(key);
  parts.forEach((k, v) => text = text.replaceAll('{$k}', '$v'));
  return text;
}

/// 17 for 17.0, and 12.5 as it is.
String _pct(num v) => v == v.roundToDouble() ? '${v.round()}%' : '$v%';

/// The gym's share in large, then how it was reached.
class _Totals extends StatelessWidget {
  const _Totals({required this.month});

  final PlanSalesMonth month;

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
              Text(context.tr('planSales.yours'), style: text.labelLarge),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatCurrency(month.gymTzs),
                  key: const Key('plan-sales-yours'),
                  style: text.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: FFTokens.spacingXs),
              line('planSales.paid', month.soldTzs),
              if (month.refundedTzs > 0)
                line('planSales.refunds', -month.refundedTzs),
              line('planSales.commission', -month.commissionTzs),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaleRow extends StatelessWidget {
  const _SaleRow({super.key, required this.sale});

  final PlanSale sale;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final plan = cashPassName(context, sale.kind, sale.planName);
    final refund = sale.state == 'refunded' || sale.state == 'part_refunded';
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
                    sale.buyer ?? context.tr('cashBook.member.unknown'),
                    style: text.labelLarge,
                  ),
                ),
                const SizedBox(width: FFTokens.spacingSm),
                Expanded(
                  flex: 2,
                  child: Text(
                    formatCurrency(sale.gymTzs),
                    textAlign: TextAlign.end,
                    style: text.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              [
                sale.forTrainer
                    ? _fill(context, 'planSales.trainer', {'plan': plan})
                    : plan,
                cashDayShort(sale.onDate),
              ].join(' · '),
              style: text.bodySmall,
            ),
            Text(
              _fill(context, 'planSales.split', {
                'price': formatMoney(sale.priceTzs),
                'pct': _pct(sale.commissionPct),
                'commission': formatMoney(sale.commissionTzs),
              }),
              style: text.bodySmall,
            ),
            if (refund)
              Padding(
                padding: const EdgeInsets.only(top: FFTokens.spacingXs),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FFBadge(
                    label: _fill(context, 'planSales.refunded', {
                      'amount': formatCurrency(sale.refundedTzs),
                    }),
                    tone: FFBadgeTone.warning,
                    wrap: true,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
