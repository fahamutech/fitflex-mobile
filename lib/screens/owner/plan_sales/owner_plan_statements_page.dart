import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/api_error_message.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/ff_datetime.dart';
import '../../../shared/formatters.dart';
import '../../../shared/i18n.dart';
import '../../../shared/plan_sales/plan_statement_models.dart';
import '../owner_statement_page.dart' show signedCurrency;
import 'plan_sales_widgets.dart';

/// What FitFlex owes the gym for its own plans sold in the app, week by week
/// (fitflex-functions docs/gym-plan-statements.md). Shown only; owners only;
/// the server checks.
class OwnerPlanStatementsPage extends StatelessWidget {
  const OwnerPlanStatementsPage({super.key, required this.gymId});

  final String gymId;

  @override
  Widget build(BuildContext context) => _Loaded<PlanStatements>(
    load: (context) => AppScope.of(context).api.ownerPlanStatements(gymId),
    title: (context, got) => context.tr('planPay.title'),
    subtitle: (got) => got.gymName,
    content: (context, got) => [
      if (got.blockedBy case final why?) ...[
        FFAlert(
          key: const Key('plan-pay-blocked'),
          message: context.tr(_blockedKey(why)),
          tone: FFAlertTone.warning,
        ),
        const SizedBox(height: FFTokens.spacingSm),
      ],
      if (got.statements.isEmpty)
        FFEmptyState(
          icon: Icons.receipt_long_outlined,
          title: context.tr('planPay.none'),
          body: context.tr('planPay.noneSub'),
        )
      else
        for (final s in got.statements)
          Padding(
            padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
            child: _StatementCard(
              statement: s,
              onTap: () =>
                  context.push(AppRoutes.ownerPlanStatementFor(gymId, s.id)),
            ),
          ),
    ],
  );
}

/// One week's statement: what is paid, how it was reached, and each sale.
class OwnerPlanStatementPage extends StatelessWidget {
  const OwnerPlanStatementPage({
    super.key,
    required this.gymId,
    required this.statementId,
  });

  final String gymId;
  final String statementId;

  @override
  Widget build(BuildContext context) => _Loaded<PlanStatementDetail>(
    load: (context) =>
        AppScope.of(context).api.ownerPlanStatement(gymId, statementId),
    title: (context, got) => got == null
        ? context.tr('planPay.title')
        : planWeek(got.statement.from, got.statement.to),
    content: (context, got) {
      final s = got.statement;
      return [
        Wrap(spacing: FFTokens.spacingXs, children: _badges(context, s)),
        const SizedBox(height: FFTokens.spacingXs),
        PlanTotals(
          label: context.tr(s.isPaid ? 'planPay.youGot' : 'planPay.youGet'),
          amountKey: const Key('plan-pay-net'),
          amountTzs: s.netTzs,
          soldTzs: s.soldTzs,
          refundedTzs: s.refundedTzs,
          commissionTzs: s.commissionTzs,
        ),
        if (s.onHold) ...[
          FFAlert(
            message: context.tr('planPay.onHoldHint'),
            tone: FFAlertTone.warning,
          ),
          const SizedBox(height: FFTokens.spacingSm),
        ],
        if (s.isPaid) _Paid(statement: s),
        FFSectionTitle(context.tr('planPay.sales')),
        FFCard(
          child: Column(
            children: [
              for (final (i, l) in got.lines.indexed) ...[
                if (i > 0) const Divider(),
                _LineRow(key: Key('plan-pay-line-${l.id}'), line: l),
              ],
            ],
          ),
        ),
      ];
    },
  );
}

/// Loads once, and again when pulled down or asked to; an error keeps what is
/// already on the page.
class _Loaded<T extends Object> extends StatefulWidget {
  const _Loaded({
    required this.load,
    required this.title,
    required this.content,
    this.subtitle,
  });

  final Future<T> Function(BuildContext context) load;
  final String Function(BuildContext context, T? got) title;
  final String Function(T got)? subtitle;
  final List<Widget> Function(BuildContext context, T got) content;

  @override
  State<_Loaded<T>> createState() => _LoadedState<T>();
}

class _LoadedState<T extends Object> extends State<_Loaded<T>> {
  T? _got;
  String? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    final locale = FFLocaleScope.of(context);
    setState(() => _error = null);
    try {
      final got = await widget.load(context);
      if (mounted) setState(() => _got = got);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(locale, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final got = _got;
    final subtitle = got == null ? null : widget.subtitle?.call(got);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title(context, got)),
            if (subtitle != null && subtitle.isNotEmpty)
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
      body: got == null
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
                children: [
                  if (_error case final error?) ...[
                    FFAlert(message: error, tone: FFAlertTone.error),
                    const SizedBox(height: FFTokens.spacingSm),
                  ],
                  ...widget.content(context, got),
                ],
              ),
            ),
    );
  }
}

/// Why the gym can't be paid yet, in the owner's words.
String _blockedKey(String why) => switch (why) {
  'payout_owner_required' => 'progress.payout.payout_owner_required',
  'not_payout_owner' => 'progress.payout.not_payout_owner',
  'payout_account_not_verified' ||
  'legacy_payout_details_missing' => 'planPay.blocked.account',
  'payout_account_cooling_off' => 'planPay.blocked.wait',
  _ when why.startsWith('kyc_') => 'planPay.blocked.verify',
  _ => 'planPay.blocked.other',
};

List<Widget> _badges(BuildContext context, PlanStatement s) => [
  FFBadge(
    label: context.tr(switch (s.status) {
      'approved' => 'planPay.status.approved',
      'payable' => 'planPay.status.payable',
      'paid' => 'planPay.status.paid',
      _ => 'planPay.status.submitted',
    }),
    tone: switch (s.status) {
      'approved' || 'payable' => FFBadgeTone.brand,
      'paid' => FFBadgeTone.success,
      _ => FFBadgeTone.warning,
    },
  ),
  if (s.onHold)
    FFBadge(label: context.tr('planPay.onHold'), tone: FFBadgeTone.danger),
];

class _StatementCard extends StatelessWidget {
  const _StatementCard({required this.statement, required this.onTap});

  final PlanStatement statement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = statement;
    final text = Theme.of(context).textTheme;
    return FFCard(
      child: InkWell(
        key: Key('plan-pay-${s.id}'),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Text(planWeek(s.from, s.to), style: text.titleSmall),
                ),
                const SizedBox(width: FFTokens.spacingSm),
                Expanded(
                  flex: 2,
                  child: Text(
                    formatCurrency(s.netTzs),
                    textAlign: TextAlign.end,
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
            const SizedBox(height: FFTokens.spacingXs),
            Wrap(
              spacing: FFTokens.spacingXs,
              runSpacing: FFTokens.spacingXs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ..._badges(context, s),
                Text(
                  planText(context, 'planPay.newSales', {'n': s.saleCount}),
                  style: text.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// When it was paid, where to, and the number to look it up by.
class _Paid extends StatelessWidget {
  const _Paid({required this.statement});

  final PlanStatement statement;

  @override
  Widget build(BuildContext context) {
    final s = statement;
    final text = Theme.of(context).textTheme;
    // Shown in East Africa Time, like the weeks.
    final at = s.paidAt?.toUtc().add(const Duration(hours: 3));
    final account = [
      ?s.paidToProvider,
      if (s.paidToLast4 case final last4?) '····$last4',
    ].join(' ');
    Widget line(String key, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: FFTokens.spacingXs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(context.tr(key), style: text.bodyMedium)),
          const SizedBox(width: FFTokens.spacingSm),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: text.labelLarge,
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
      child: FFCard(
        child: Column(
          children: [
            if (at != null)
              line(
                'planPay.paidOn',
                '${at.day} ${shortMonthName(at.month)} ${at.year}',
              ),
            if (account.isNotEmpty) line('planPay.paidTo', account),
            if (s.paymentReference case final ref?)
              line('planPay.reference', ref),
          ],
        ),
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({super.key, required this.line});

  final PlanStatementLine line;

  @override
  Widget build(BuildContext context) {
    final l = line;
    return PlanRow(
      who: l.buyer,
      amount: signedCurrency(l.payoutTzs),
      details: [
        planAndDay(
          context,
          kind: l.planKind,
          name: l.planName,
          forTrainer: l.forTrainer,
          day: l.soldOn,
        ),
        if (l.isSale)
          planText(context, 'planSales.split', {
            'price': formatMoney(l.soldTzs),
            'pct': planPct(l.commissionPct),
            'commission': formatMoney(l.commissionTzs),
          }),
      ],
      badges: [
        if (l.isSale && l.parts > 1)
          FFBadge(
            label: planText(context, 'planPay.month', {
              'n': l.part,
              'of': l.parts,
            }),
            tone: FFBadgeTone.gray,
            wrap: true,
          ),
        if (l.isSale && l.refundedTzs > 0)
          FFBadge(
            label: planText(context, 'planSales.refunded', {
              'amount': formatCurrency(l.refundedTzs),
            }),
            tone: FFBadgeTone.warning,
            wrap: true,
          ),
        if (!l.isSale)
          FFBadge(
            label: context.tr(switch (l.kind) {
              'refund' => 'planPay.line.refund',
              'cancelled' => 'planPay.line.cancelled',
              _ => 'planPay.line.correction',
            }),
            tone: l.payoutTzs < 0 ? FFBadgeTone.warning : FFBadgeTone.gray,
            wrap: true,
          ),
      ],
    );
  }
}
