import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/api_error_message.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/formatters.dart';
import '../../../shared/i18n.dart';
import '../../../shared/plan_sales/plan_sales_models.dart';
import '../cash_book/cash_book_text.dart' show cashDayShort;
import '../widgets/owner_month_picker.dart';
import 'plan_sales_widgets.dart';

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
      PlanTotals(
        label: context.tr('planSales.yours'),
        amountKey: const Key('plan-sales-yours'),
        amountTzs: m.gymTzs,
        soldTzs: m.soldTzs,
        refundedTzs: m.refundedTzs,
        commissionTzs: m.commissionTzs,
      ),
      if (m.hasStatements) _StatementsRow(gymId: widget.gymId),
      if (m.sales.isEmpty)
        FFEmptyState(
          icon: Icons.confirmation_number_outlined,
          title: context.tr('planSales.none'),
          body: context.tr('planSales.noneSub'),
        )
      else ...[
        FFSectionTitle(planText(context, 'planSales.sold', {'n': m.count})),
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
      Text(
        context.tr(m.hasStatements ? 'planSales.noteWeekly' : 'planSales.note'),
        style: small,
      ),
      if (m.isFirst) ...[
        const SizedBox(height: FFTokens.spacingXs),
        Text(
          planText(context, 'planSales.from', {
            'day': cashDayShort(m.startsOn),
          }),
          style: small,
        ),
      ],
    ];
  }
}

/// The way to the weekly statements.
class _StatementsRow extends StatelessWidget {
  const _StatementsRow({required this.gymId});

  final String gymId;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
      child: FFCard(
        child: InkWell(
          key: const Key('plan-statements-open'),
          onTap: () => context.push(AppRoutes.ownerPlanStatementsFor(gymId)),
          child: Row(
            children: [
              const Icon(Icons.receipt_long_outlined),
              const SizedBox(width: FFTokens.spacingMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr('planPay.title'), style: text.titleSmall),
                    Text(context.tr('planPay.open'), style: text.bodySmall),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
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
    final refund = sale.state == 'refunded' || sale.state == 'part_refunded';
    final payout = switch (sale.payout) {
      // Nothing was left for the gym and nothing was paid: nothing to say.
      _ when sale.gymTzs == 0 && sale.paidTzs == 0 => null,
      'paid' => ('planPay.sale.paid', FFBadgeTone.success),
      'part_paid' => ('planPay.sale.part', FFBadgeTone.brand),
      'in_statement' => ('planPay.sale.inStatement', FFBadgeTone.brand),
      'waiting' => ('planPay.sale.waiting', FFBadgeTone.gray),
      _ => null,
    };
    return PlanRow(
      who: sale.buyer,
      amount: formatCurrency(sale.gymTzs),
      details: [
        planAndDay(
          context,
          kind: sale.kind,
          name: sale.planName,
          forTrainer: sale.forTrainer,
          day: sale.onDate,
        ),
        planText(context, 'planSales.split', {
          'price': formatMoney(sale.priceTzs),
          'pct': planPct(sale.commissionPct),
          'commission': formatMoney(sale.commissionTzs),
        }),
        if (sale.parts > 1)
          planText(context, 'planPay.sale.months', {'n': sale.parts}),
      ],
      badges: [
        if (refund)
          FFBadge(
            label: planText(context, 'planSales.refunded', {
              'amount': formatCurrency(sale.refundedTzs),
            }),
            tone: FFBadgeTone.warning,
            wrap: true,
          ),
        if (payout case (final key, final tone))
          FFBadge(
            label: planText(context, key, {
              'amount': formatCurrency(sale.paidTzs),
            }),
            tone: tone,
            wrap: true,
          ),
      ],
    );
  }
}
