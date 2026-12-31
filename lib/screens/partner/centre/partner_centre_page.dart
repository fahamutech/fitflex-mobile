// Partner "Plans & billing" centre (partner monetisation P6), the mobile side of the partner
// portal's centre: the same sections, rules and wording.
// - The server decides who sees what: the billing-account owner sees money and actions; staff
//   see only what the plan includes (overview + plan).
// - TEST data only: nothing charges anyone and no invoice is fiscal. A mobile-money prompt is
//   offered only when the server says it is available.
// - An unknown payment outcome is never shown as failed, and the partner is never nudged to pay
//   again while a payment is unresolved.
import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../shared/api_client.dart';
import '../../../shared/components/components.dart';
import 'centre_billing.dart';
import 'centre_common.dart';
import 'centre_help.dart';
import 'partner_centre_repository.dart';

class PartnerCentrePage extends StatefulWidget {
  const PartnerCentrePage({super.key, this.repository, this.initialTab});

  /// Tests pass a fake; otherwise one over the signed-in ApiClient.
  final PartnerCentreRepository? repository;

  /// overview | plan | addons | billing | usage | help
  final String? initialTab;

  @override
  State<PartnerCentrePage> createState() => _PartnerCentrePageState();
}

class _PartnerCentrePageState extends State<PartnerCentrePage> {
  PartnerCentreRepository? _repo;
  Future<Map<String, dynamic>>? _overview;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repo ??=
        widget.repository ?? PartnerCentreRepository(AppScope.of(context).api);
    _overview ??= _repo!.overview();
  }

  Future<void> _reload() async {
    final f = _repo!.overview();
    setState(() => _overview = f);
    await f.catchError((_) => <String, dynamic>{});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(pcc(context, 'title'))),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _overview,
        builder: (context, snap) {
          final e = snap.error;
          if (e is ApiException && e.status == 404) {
            return FFEmptyState(
              key: const Key('pcc-off'),
              icon: Icons.credit_card_off_outlined,
              title: pcc(context, 'off.title'),
              body: pcc(context, 'off.body'),
            );
          }
          if (e != null) {
            return FFErrorState(
              message: pcc(context, 'err.load'),
              onRetry: _reload,
              retryLabel: pcc(context, 'retry'),
            );
          }
          if (!snap.hasData) return const FFSkeletonList();
          return _Centre(
            key: const Key('pcc-centre'),
            repo: _repo!,
            overview: snap.data!,
            initialTab: widget.initialTab,
            onChanged: _reload,
          );
        },
      ),
    );
  }
}

class _Centre extends StatelessWidget {
  const _Centre({
    super.key,
    required this.repo,
    required this.overview,
    required this.onChanged,
    this.initialTab,
  });
  final PartnerCentreRepository repo;
  final Map<String, dynamic> overview;
  final Future<void> Function() onChanged;
  final String? initialTab;

  @override
  Widget build(BuildContext context) {
    final owner = asMap(overview['viewer'])['role'] == 'billing_owner';
    final sections = asMap(overview['sections']);
    final tabs = <(String, Widget)>[
      (
        'overview',
        _OverviewTab(overview: overview, owner: owner, onRefresh: onChanged),
      ),
      (
        'plan',
        PlanTab(
          repo: repo,
          overview: overview,
          owner: owner,
          onChanged: onChanged,
        ),
      ),
      if (owner)
        (
          'addons',
          AddOnsTab(
            repo: repo,
            ordering: sections['addOnOrdering'] == true,
            // P7.0 closure §3 (OD-1): server-decided usage-only ordering and its gym scope.
            usageOrdering: sections['usagePackOrdering'] == true,
            usageScope: asMap(asMap(overview['viewer'])['usageScope']),
          ),
        ),
      if (owner && sections['billing'] == true)
        (
          'billing',
          BillingTab(
            repo: repo,
            providerCheckout: sections['providerCheckout'] == true,
            onChanged: onChanged,
          ),
        ),
      if (owner && sections['usage'] == true) ('usage', UsageTab(repo: repo)),
      if (owner) ('help', HelpTab(repo: repo)),
    ];
    final start = tabs.indexWhere((t) => t.$1 == initialTab);
    return DefaultTabController(
      length: tabs.length,
      initialIndex: start < 0 ? 0 : start,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: FFAlert(
              key: const Key('pcc-test-banner'),
              tone: FFAlertTone.warning,
              message: pcc(context, 'testBanner'),
            ),
          ),
          Semantics(
            label: pcc(context, 'tabs'),
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                for (final t in tabs)
                  Tab(
                    key: Key('pcc-tab-${t.$1}'),
                    text: pcc(context, 'tab.${t.$1}'),
                  ),
              ],
            ),
          ),
          Expanded(child: TabBarView(children: [for (final t in tabs) t.$2])),
        ],
      ),
    );
  }
}

// ── Overview ──────────────────────────────────────────────────────────────

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({
    required this.overview,
    required this.owner,
    required this.onRefresh,
  });
  final Map<String, dynamic> overview;
  final bool owner;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final plan = asMap(overview['plan']);
    final isDefault = overview['isDefaultPlan'] == true;
    final counts = asMap(overview['entitlementCounts']);
    final sub = overview['subscription'] == null
        ? null
        : asMap(overview['subscription']);
    final money = overview['money'] == null ? null : asMap(overview['money']);
    final under = asMap(money?['underReview']);
    final unknown = (money?['outcomeUnknown'] as num?) ?? 0;
    final unapplied = asMap(money?['paidNotApplied']);
    return CentreList(
      onRefresh: onRefresh,
      children: [
        if (!owner) FFAlert(message: pcc(context, 'ov.staffOnly')),
        if (owner &&
            asMap(overview['viewer'])['billingOwnerNotDesignated'] == true)
          FFAlert(
            key: const Key('pcc-not-designated'),
            message: pcc(context, 'auth.notDesignated'),
          ),
        FFCard(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SmallText(pcc(context, 'ov.plan')),
                const SizedBox(height: 4),
                Text(
                  isDefault ? pcc(context, 'ov.default') : named(context, plan),
                  key: const Key('pcc-plan-name'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (isDefault) ...[
                  const SizedBox(height: 4),
                  SmallText(pcc(context, 'ov.defaultNote')),
                ],
                if (sub != null) ...[
                  const SizedBox(height: 8),
                  SubscriptionLine(sub: sub),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final k in [
                      'included',
                      'limited',
                      'unlimited',
                      'planned',
                    ])
                      if (((counts[k] as num?) ?? 0) > 0)
                        FFBadge(
                          label: pcc(context, 'ov.$k', {'count': counts[k]}),
                          tone: FFBadgeTone.gray,
                        ),
                  ],
                ),
                if (overview['protectedBenefits'] == true) ...[
                  const SizedBox(height: 8),
                  SmallText(pcc(context, 'ov.protected')),
                ],
              ],
            ),
          ),
        ),
        if (sub != null && sub['status'] == 'payment_pending')
          FFAlert(
            key: const Key('pcc-pending'),
            tone: FFAlertTone.info,
            message:
                '${pcc(context, 'ov.pending')}. ${pcc(context, asMap(sub['invoice'])['status'] == 'awaiting_issue' || sub['invoice'] == null ? 'ov.awaitingIssue' : 'ov.issued')}',
          ),
        if (money != null) ...[
          if (unknown > 0)
            FFAlert(
              key: const Key('pcc-unknown'),
              tone: FFAlertTone.warning,
              message: pcc(context, 'ov.unknown', {'count': unknown}),
            ),
          FFMetricCard(
            key: const Key('pcc-payable'),
            label: pcc(context, 'ov.payable'),
            value: tzs(money['payableNowTzs'] as num?),
            sub: [
              pcc(context, 'ov.payableSub', {
                'count': money['openInvoices'] ?? 0,
              }),
              if (((money['overdueInvoices'] as num?) ?? 0) > 0)
                pcc(context, 'ov.overdue', {'count': money['overdueInvoices']}),
              if (money['nextDueAt'] != null)
                pcc(context, 'ov.nextDue', {
                  'date': day(context, money['nextDueAt']),
                }),
            ].join(' · '),
          ),
          if (((under['count'] as num?) ?? 0) > 0)
            FFMetricCard(
              key: const Key('pcc-review'),
              label: pcc(context, 'ov.review'),
              value: tzs(under['tzs'] as num?),
              sub: pcc(context, 'ov.reviewSub', {'count': under['count']}),
            ),
          if (((unapplied['count'] as num?) ?? 0) > 0)
            FFMetricCard(
              label: pcc(context, 'ov.unapplied'),
              value: tzs(unapplied['tzs'] as num?),
              sub: pcc(context, 'ov.unappliedSub'),
            ),
          Column(
            key: const Key('pcc-credit'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FFMetricCard(
                label: pcc(context, 'ov.credit'),
                value: tzs(money['accountCreditTzs'] as num?),
              ),
              // Shown in full: credit is not cash and cannot be withdrawn.
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                child: SmallText(pcc(context, 'ov.creditSub')),
              ),
            ],
          ),
          FFMetricCard(
            label: pcc(context, 'ov.renewal'),
            value: money['nextRenewalAt'] == null
                ? pcc(context, 'ov.noRenewal')
                : day(context, money['nextRenewalAt']),
          ),
        ],
      ],
    );
  }
}

class SubscriptionLine extends StatelessWidget {
  const SubscriptionLine({super.key, required this.sub});
  final Map<String, dynamic> sub;

  @override
  Widget build(BuildContext context) {
    final status = '${sub['status']}';
    final parts = <String>[
      if (sub['currentPeriodStart'] != null && sub['currentPeriodEnd'] != null)
        pcc(context, 'sub.period', {
          'start': day(context, sub['currentPeriodStart']),
          'end': day(context, sub['currentPeriodEnd']),
        }),
      if (sub['trialEndsAt'] != null && status == 'trialing')
        pcc(context, 'sub.trialEnds', {
          'date': day(context, sub['trialEndsAt']),
        }),
      if (sub['graceEndsAt'] != null && status == 'grace')
        pcc(context, 'sub.graceEnds', {
          'date': day(context, sub['graceEndsAt']),
        }),
      if (sub['cancelAtPeriodEnd'] == true)
        pcc(context, 'sub.cancelBooked', {
          'date': day(context, sub['currentPeriodEnd']),
        }),
      if (sub['scheduledPlan'] != null)
        pcc(context, 'sub.changeBooked', {
          'plan': named(context, asMap(sub['scheduledPlan'])),
          'date': day(context, sub['currentPeriodEnd']),
        }),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FFBadge(
          label: pccHas(context, 'sub.status.$status')
              ? pcc(context, 'sub.status.$status')
              : status,
          tone: status == 'active' || status == 'trialing'
              ? FFBadgeTone.success
              : status == 'past_due' || status == 'grace'
              ? FFBadgeTone.warning
              : FFBadgeTone.gray,
        ),
        for (final p in parts)
          Padding(padding: const EdgeInsets.only(top: 4), child: SmallText(p)),
      ],
    );
  }
}

// ── Plan ──────────────────────────────────────────────────────────────────

class PlanTab extends StatelessWidget {
  const PlanTab({
    super.key,
    required this.repo,
    required this.overview,
    required this.owner,
    required this.onChanged,
  });
  final PartnerCentreRepository repo;
  final Map<String, dynamic> overview;
  final bool owner;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final sections = asMap(overview['sections']);
    final sub = overview['subscription'] == null
        ? null
        : asMap(overview['subscription']);
    return CentreList(
      children: [
        CentreLoad(
          load: repo.entitlements,
          builder: (context, d, _) =>
              _Entitlements(features: asList(d['features'])),
        ),
        if (!owner) FFAlert(message: pcc(context, 'cat.staffNote')),
        if (owner && sub != null)
          _SubscriptionActions(repo: repo, sub: sub, onChanged: onChanged),
        if (owner && sections['plans'] == true)
          CentreLoad(
            load: repo.plans,
            builder: (context, d, _) => _Catalogue(
              repo: repo,
              catalogue: d,
              selfService: sections['subscriptionActions'] == true,
              billedElsewhere:
                  asMap(overview['viewer'])['gymBilledToAnotherOwner'] == true,
              notDesignated:
                  asMap(overview['viewer'])['billingOwnerNotDesignated'] ==
                  true,
              onChanged: onChanged,
            ),
          ),
      ],
    );
  }
}

class _Entitlements extends StatelessWidget {
  const _Entitlements({required this.features});
  final List<Map<String, dynamic>> features;

  String _status(BuildContext context, Map<String, dynamic> f) {
    final s = '${f['status']}';
    if (s == 'limited') {
      return pcc(context, 'ent.status.limited', {'value': f['value']});
    }
    return pcc(context, 'ent.status.$s');
  }

  @override
  Widget build(BuildContext context) => FFCard(
    key: const Key('pcc-entitlements'),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            pcc(context, 'ent.title'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          SmallText(pcc(context, 'ent.note')),
          if (features.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SmallText(pcc(context, 'none')),
            ),
          for (final f in features)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(named(context, f)),
                        if (f['origin'] != null && f['origin'] != 'none')
                          SmallText(pcc(context, 'ent.origin.${f['origin']}')),
                        if (f['protected'] == true && f['endsAt'] != null)
                          SmallText(
                            pcc(context, 'ent.protectedUntil', {
                              'date': day(context, f['endsAt']),
                            }),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FFBadge(
                    label: _status(context, f),
                    tone: switch ('${f['status']}') {
                      'included' || 'unlimited' => FFBadgeTone.success,
                      'limited' => FFBadgeTone.info,
                      'planned' => FFBadgeTone.gray,
                      _ => FFBadgeTone.defaultTone,
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _Catalogue extends StatefulWidget {
  const _Catalogue({
    required this.repo,
    required this.catalogue,
    required this.selfService,
    this.billedElsewhere = false,
    this.notDesignated = false,
    required this.onChanged,
  });
  final PartnerCentreRepository repo;
  final Map<String, dynamic> catalogue;
  final bool selfService;

  /// The gym is billed to another owner: plans are chosen on that owner's account.
  final bool billedElsewhere;

  /// P6.1 §3: FitFlex has not yet recorded who pays for this gym.
  final bool notDesignated;
  final Future<void> Function() onChanged;

  @override
  State<_Catalogue> createState() => _CatalogueState();
}

class _CatalogueState extends State<_Catalogue> {
  String _period = 'monthly';

  @override
  Widget build(BuildContext context) {
    final plans = asList(widget.catalogue['plans']);
    final periods = <String>{
      for (final p in plans)
        for (final pr in asList(p['prices'])) '${pr['billingPeriod']}',
    }.toList();
    if (periods.isNotEmpty && !periods.contains(_period)) {
      _period = periods.first;
    }
    return Column(
      key: const Key('pcc-catalogue'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FFSectionTitle(pcc(context, 'cat.title')),
        SmallText(pcc(context, 'cat.rules')),
        if (!widget.selfService) ...[
          const SizedBox(height: 8),
          FFAlert(
            message: pcc(
              context,
              widget.billedElsewhere
                  ? 'cat.billedElsewhere'
                  : widget.notDesignated
                  ? 'cat.notDesignated'
                  : 'cat.selfServiceOff',
            ),
          ),
        ],
        if (periods.length > 1) ...[
          const SizedBox(height: 8),
          FFSegmented(
            value: _period,
            options: [for (final p in periods) (p, pcc(context, 'period.$p'))],
            onChanged: (v) => setState(() => _period = v),
          ),
        ],
        for (final p in plans)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _PlanCard(
              plan: p,
              period: _period,
              selfService: widget.selfService,
              onChoose: (action) => _choose(p, action),
            ),
          ),
      ],
    );
  }

  Future<void> _choose(Map<String, dynamic> plan, String action) async {
    final body = <String, dynamic>{
      'action': action == 'schedule_downgrade'
          ? 'schedule_change'
          : action == 'cancel_to_default'
          ? 'cancel'
          : action,
      if (action != 'cancel_to_default') 'planVersionId': plan['versionId'],
      if (action == 'subscribe' || action == 'schedule_downgrade')
        'billingPeriod': _period,
    };
    final done = await showConfirmSheet(context, repo: widget.repo, body: body);
    if (done == true) await widget.onChanged();
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.period,
    required this.selfService,
    required this.onChoose,
  });
  final Map<String, dynamic> plan;
  final String period;
  final bool selfService;
  final void Function(String action) onChoose;

  @override
  Widget build(BuildContext context) {
    final price = asList(
      plan['prices'],
    ).where((p) => p['billingPeriod'] == period).firstOrNull;
    final action = '${plan['action']}';
    final reason = plan['reason'];
    final key = '${plan['key']}';
    return FFCard(
      key: Key('pcc-planCard-$key'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    named(context, plan),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (plan['current'] == true)
                  FFBadge(
                    label: pcc(context, 'cat.current'),
                    tone: FFBadgeTone.brand,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (price != null) ...[
              Text(
                pcc(context, 'cat.perPeriod', {
                  'price': tzs(price['priceTzs'] as num?),
                  'period': pcc(context, 'period.$period'),
                }),
              ),
              if (((price['taxTzs'] as num?) ?? 0) > 0)
                SmallText(
                  pcc(context, 'cat.withTax', {
                    'tax': tzs(price['taxTzs'] as num?),
                    'total': tzs(price['totalTzs'] as num?),
                  }),
                ),
            ] else if (plan['isDefault'] != true)
              SmallText(pcc(context, 'cat.notPriced')),
            if (((plan['trialDays'] as num?) ?? 0) > 0)
              SmallText(pcc(context, 'cat.trial', {'days': plan['trialDays']})),
            if (reason != null)
              SmallText(
                pcc(
                  context,
                  'cat.${reason == 'not_priced'
                      ? 'notPriced'
                      : reason == 'not_offered'
                      ? 'notOffered'
                      : 'requestPending'}',
                ),
              ),
            if (selfService && action != 'current' && action != 'none') ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FFButton(
                    key: Key('pcc-choose-$key'),
                    label: pcc(context, 'cat.action.$action'),
                    size: FFButtonSize.sm,
                    onPressed: action == 'subscribe' && price == null
                        ? null
                        : () => onChoose(action),
                  ),
                  if (action == 'subscribe' &&
                      ((plan['trialDays'] as num?) ?? 0) > 0)
                    FFButton(
                      key: Key('pcc-trial-$key'),
                      label: pcc(context, 'cat.action.trial'),
                      size: FFButtonSize.sm,
                      variant: FFButtonVariant.secondary,
                      onPressed: () => onChoose('trial'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SubscriptionActions extends StatelessWidget {
  const _SubscriptionActions({
    required this.repo,
    required this.sub,
    required this.onChanged,
  });
  final PartnerCentreRepository repo;
  final Map<String, dynamic> sub;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final status = '${sub['status']}';
    final draftInvoice =
        sub['invoice'] == null ||
        asMap(sub['invoice'])['status'] == 'awaiting_issue';
    final actions = <String>[
      if (status == 'payment_pending' && draftInvoice) 'withdraw',
      if (const {'active', 'trialing', 'past_due', 'grace'}.contains(status) &&
          sub['cancelAtPeriodEnd'] != true)
        'cancel',
      if (sub['cancelAtPeriodEnd'] == true) 'resume',
      if (sub['scheduledPlan'] != null) 'clear_scheduled_change',
    ];
    return FFCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              named(context, asMap(sub['plan'])),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            SubscriptionLine(sub: sub),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in actions)
                    FFButton(
                      key: Key(
                        'pcc-act-${a == 'clear_scheduled_change' ? 'clear' : a}',
                      ),
                      label: pcc(
                        context,
                        'act.${a == 'clear_scheduled_change' ? 'clear' : a}',
                      ),
                      size: FFButtonSize.sm,
                      variant: a == 'cancel'
                          ? FFButtonVariant.destructive
                          : FFButtonVariant.secondary,
                      onPressed: () async {
                        final done = await showConfirmSheet(
                          context,
                          repo: repo,
                          body: {'action': a},
                        );
                        if (done == true) await onChanged();
                      },
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shows what an action would do (the preview writes nothing), then sends it on confirm.
Future<bool?> showConfirmSheet(
  BuildContext context, {
  required PartnerCentreRepository repo,
  required Map<String, dynamic> body,
}) => showFFSheet<bool>(
  context,
  title: pcc(context, 'pv.title'),
  child: _ConfirmBody(repo: repo, body: body),
);

class _ConfirmBody extends StatefulWidget {
  const _ConfirmBody({required this.repo, required this.body});
  final PartnerCentreRepository repo;
  final Map<String, dynamic> body;

  @override
  State<_ConfirmBody> createState() => _ConfirmBodyState();
}

class _ConfirmBodyState extends State<_ConfirmBody> {
  late final Future<Map<String, dynamic>> _preview = widget.repo.preview(
    widget.body,
  );
  final _reason = TextEditingController();
  bool _busy = false;
  String? _error;

  String get _action => '${widget.body['action']}';

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_action == 'cancel' && _reason.text.trim().length < 5) {
      setState(() => _error = pcc(context, 'err.reason_required'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final b = Map<String, dynamic>.from(widget.body)..remove('action');
      if (_action == 'cancel') b['reason'] = _reason.text.trim();
      await widget.repo.act(_action, b);
      if (!mounted) return;
      FFSnack.success(context, pcc(context, 'done.$_action'));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = refusal(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _preview,
    builder: (context, snap) {
      if (snap.hasError) {
        return FFAlert(
          tone: FFAlertTone.error,
          message: refusal(context, snap.error!),
        );
      }
      if (!snap.hasData) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: FFSpinner()),
        );
      }
      final p = snap.data!;
      final allowed = p['allowed'] != false && p['effective'] != 'not_possible';
      return Column(
        key: const Key('pcc-preview'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...previewLines(context, p),
          if (_action == 'cancel') ...[
            const SizedBox(height: 8),
            FFTextField(
              key: const Key('pcc-reason'),
              controller: _reason,
              label: pcc(context, 'pv.reason'),
              hint: pcc(context, 'pv.reasonHint'),
              maxLines: 3,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            FFAlert(tone: FFAlertTone.error, message: _error!),
          ],
          const SizedBox(height: 12),
          FFButton(
            key: const Key('pcc-confirm-send'),
            label: pcc(context, 'confirm'),
            loading: _busy,
            fullWidth: true,
            onPressed: allowed && !_busy ? _send : null,
          ),
        ],
      );
    },
  );
}

List<Widget> previewLines(BuildContext context, Map<String, dynamic> p) {
  final out = <Widget>[];
  Widget line(String text, {Key? key}) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(text, key: key),
  );
  final target = asMap(p['target']);
  final current = asMap(p['current']);
  if (target.isNotEmpty) {
    out.add(
      line(
        '${pcc(context, 'pv.from')}: ${named(context, asMap(current['plan']))}',
      ),
    );
    out.add(
      line(
        '${pcc(context, 'pv.to')}: ${named(context, asMap(target['plan']))}',
      ),
    );
  }
  final eff = p['effective'];
  if (eff != null) {
    out.add(
      line(
        pcc(context, 'pv.effective.$eff', {
          'date': day(context, p['effectiveAt']),
        }),
        key: const Key('pcc-pv-effective'),
      ),
    );
  }
  final pricing = p['pricing'] == null ? null : asMap(p['pricing']);
  if (pricing != null && pricing['estimatedPayableTzs'] != null) {
    out.add(
      line(
        '${pcc(context, 'pv.estimate')}: ${tzs(pricing['estimatedPayableTzs'] as num?)}',
        key: const Key('pcc-pv-estimate'),
      ),
    );
    out.add(SmallText(pcc(context, 'pv.estimateNote')));
  }
  final trial = p['trial'] == null ? null : asMap(p['trial']);
  if (trial != null) {
    out.add(
      line(
        trial['used'] == true
            ? pcc(context, 'pv.trialUsed')
            : pcc(context, 'pv.trial', {
                'days': trial['days'],
                'date': day(context, trial['endsAt']),
              }),
      ),
    );
  }
  final changes = asList(p['changes']);
  if (changes.isNotEmpty) {
    out.add(
      Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 4),
        child: Text(
          pcc(context, 'pv.changes'),
          style: Theme.of(context).textTheme.titleSmall,
        ),
      ),
    );
    for (final c in changes) {
      out.add(
        SmallText(
          '${named(context, c)}: ${c['before'] ?? '-'} → ${c['unlimited'] == true ? pcc(context, 'ent.status.unlimited') : (c['after'] ?? '-')}'
          '${c['keptBy'] != null ? ' (${pcc(context, 'pv.kept', {'origin': pcc(context, 'ent.origin.${c['keptBy']}')})})' : ''}',
        ),
      );
    }
  } else if (target.isNotEmpty) {
    out.add(SmallText(pcc(context, 'pv.noChanges')));
  }
  final overlap = asList(p['addOnOverlap']);
  if (overlap.isNotEmpty) {
    out.add(
      SmallText(
        pcc(context, 'pv.overlap', {
          'date': day(context, overlap.first['keptUntil']),
        }),
      ),
    );
  }
  if (p['action'] == 'cancel') out.add(SmallText(pcc(context, 'pv.cancel')));
  if (p['action'] == 'withdraw') out.add(line(pcc(context, 'pv.withdraw')));
  if (p['reviewNeeded'] == true) {
    out.add(SmallText(pcc(context, 'pv.reviewNeeded')));
  }
  if (p['reason'] == 'account_setup_needed') {
    out.add(
      FFAlert(
        key: const Key('pcc-pv-setup'),
        message: pcc(context, 'pv.accountSetup'),
      ),
    );
  }
  return out;
}
