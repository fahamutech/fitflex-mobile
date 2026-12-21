import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/redemption.dart';
import '../../../shared/rewards/rewards.dart';
import 'reward_widgets.dart';

/// M6C.1: one issued reward: what it is, where and until when it can be
/// used, its state, its redemption history (original and corrected), its
/// terms, and the button that makes a code: shown only when the server says
/// the reward can be redeemed now.
/// The D-R62 reasons in member words; never the staff note.
const rewardUnavailableReasons = [
  'out_of_stock',
  'item_damaged',
  'service_unavailable',
  'staff_unavailable',
  'other',
];

class MemberRewardItemPage extends StatefulWidget {
  const MemberRewardItemPage({super.key, required this.rewardId, this.now});

  final String rewardId;

  /// Injectable clock for tests.
  final DateTime? now;

  @override
  State<MemberRewardItemPage> createState() => _MemberRewardItemPageState();
}

class _MemberRewardItemPageState extends State<MemberRewardItemPage> {
  MemberReward? _reward;
  RewardText _terms = const RewardText('', '');
  Object? _error;
  bool _loading = true;
  bool _started = false;
  bool _reporting = false;
  String? _reportMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    final api = AppScope.of(context).api;
    if (!_loading) setState(() => _loading = true);
    try {
      final out = await api.memberReward(widget.rewardId);
      final r = MemberReward.fromJson(out['reward']);
      // The campaign's terms, if the member can still see the campaign.
      var terms = const RewardText('', '');
      if (r != null && r.campaignId.isNotEmpty) {
        try {
          final c = await api.rewardCampaign(r.campaignId);
          terms = RewardText.from(
            ((c['campaign'] as Map?)?['terms'] as Map?)?['terms'],
          );
        } catch (_) {
          // Terms are a convenience here; the reward stands without them.
        }
      }
      if (!mounted) return;
      setState(() {
        _reward = r;
        _terms = terms;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  /// D-R67/D-R68: the member says the reward is still not available.
  Future<void> _reportStillUnavailable() async {
    if (_reporting) return;
    setState(() {
      _reporting = true;
      _reportMessage = null;
    });
    final api = AppScope.of(context).api;
    String key;
    try {
      final out = await api.reportRewardStillUnavailable(widget.rewardId);
      key = out['alreadyReported'] == true
          ? 'rewards.unav.report.already'
          : 'rewards.unav.report.sent';
    } catch (_) {
      key = 'rewards.unav.report.failed';
    }
    if (!mounted) return;
    setState(() {
      _reporting = false;
      _reportMessage = key;
    });
    await _load();
  }

  Future<void> _showCode() async {
    await context.push(AppRoutes.memberRewardCode(widget.rewardId));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('rewards.item.title'))),
    body: RewardsPageBody(
      loading: _loading,
      error: _error,
      hasContent: _reward != null,
      onRefresh: _load,
      children: _content,
    ),
  );

  List<Widget> _content(BuildContext context) {
    final r = _reward!;
    final now = widget.now ?? DateTime.now();
    final s = r.state(now);
    final lang = FFLocaleScope.of(context).locale.languageCode;
    final theme = Theme.of(context);
    final description = r.rewardDescription.of(lang);
    final terms = _terms.of(lang);
    return [
      FFCard(
        key: const Key('reward-item-card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RewardPicture(url: r.rewardImageUrl, size: 64),
                const SizedBox(width: FFTokens.spacingMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.rewardName.of(lang),
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(r.gymName, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: FFTokens.spacingXs),
                      FFBadge(
                        key: Key('reward-item-state-${s.name}'),
                        label: context.tr('rewards.item.state.${s.name}'),
                        tone: rewardItemTone(s),
                        wrap: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: FFTokens.spacingSm),
            Text(
              context.tr('rewards.item.note.${s.name}'),
              key: const Key('reward-item-note'),
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
      if (r.fulfilmentNotice != null) ...[
        const SizedBox(height: FFTokens.spacingSm),
        _unavailableNotice(context, r, r.fulfilmentNotice!, lang),
      ] else if (r.canReportUnavailable) ...[
        const SizedBox(height: FFTokens.spacingSm),
        _reportButton(context, r),
      ],
      if (description.isNotEmpty) ...[
        const SizedBox(height: FFTokens.spacingSm),
        Text(description, style: theme.textTheme.bodyMedium),
      ],
      const SizedBox(height: FFTokens.spacingSm),
      FFCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (r.issuedAt != null)
              RewardFact(
                label: context.tr('rewards.item.earned'),
                value: rewardDate(r.issuedAt!, lang),
              ),
            if (r.expiresAt != null)
              RewardFact(
                label: context.tr('rewards.item.validUntil'),
                value: rewardStamp(r.expiresAt!, lang),
                valueKey: const Key('reward-item-expiry'),
              ),
            // D-R67: say why it moved and keep the original date visible.
            if (r.originalExpiresAt != null &&
                r.expiresAt != null &&
                r.expiresAt!.isAfter(r.originalExpiresAt!))
              Text(
                context
                    .tr('rewards.unav.extended')
                    .replaceFirst(
                      '{date}',
                      rewardStamp(r.originalExpiresAt!, lang),
                    ),
                key: const Key('reward-item-extended'),
                style: theme.textTheme.bodySmall,
              ),
            if (r.expiryProtected)
              Text(
                context.tr('rewards.item.expiryProtected'),
                style: theme.textTheme.bodySmall,
              ),
            RewardFact(label: context.tr('rewards.item.gym'), value: r.gymName),
            RewardFact(
              label: context.tr('rewards.item.availability'),
              value: context.tr('rewards.item.availability.${s.name}'),
            ),
          ],
        ),
      ),
      // M6C.1: no redeem control unless the server says the reward can be
      // used now. An ended Pass or membership does not hide it (D-R46).
      if (r.canRedeem &&
          (s == RewardItemState.ready ||
              s == RewardItemState.nearExpiry ||
              s == RewardItemState.restored)) ...[
        const SizedBox(height: FFTokens.spacingMd),
        FFButton(
          key: const Key('reward-item-show'),
          label: context.tr('rewards.item.show'),
          fullWidth: true,
          onPressed: _showCode,
        ),
        const SizedBox(height: FFTokens.spacingXs),
        Text(
          context.tr('rewards.item.showHint'),
          style: theme.textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
      if (r.history.isNotEmpty) ...[
        FFSectionTitle(context.tr('rewards.item.history')),
        for (final h in r.history.reversed)
          RewardHistoryLine(
            key: Key('reward-history-${h.reference}'),
            entry: h,
            onReport: h.corrected
                ? null
                : () => context.push(
                    AppRoutes.memberRewardProblem(r.id, h.reference),
                  ),
          ),
      ],
      // D-R68: incidents stay in the reward's history after the notice ends.
      if (r.fulfilmentHistory.isNotEmpty) ...[
        FFSectionTitle(context.tr('rewards.unav.history')),
        for (final x in r.fulfilmentHistory)
          ListTile(
            key: Key('reward-unav-${x.at?.millisecondsSinceEpoch}'),
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              x.resolved
                  ? Icons.check_circle_outline
                  : Icons.inventory_2_outlined,
              semanticLabel: context.tr(
                x.resolved ? 'rewards.unav.resolved' : 'rewards.unav.open',
              ),
            ),
            title: Text(context.tr('rewards.unav.reason.${x.reason}')),
            subtitle: Text(
              [
                if (x.at != null) rewardStamp(x.at!, lang),
                if (x.gymName.isNotEmpty) x.gymName,
                context.tr(
                  x.resolved
                      ? 'rewards.unav.resolution.${x.resolution ?? 'admin_resolved'}'
                      : 'rewards.unav.open',
                ),
              ].join(' · '),
            ),
          ),
      ],
      if (terms.isNotEmpty) ...[
        const SizedBox(height: FFTokens.spacingSm),
        FFCard(
          padding: const EdgeInsets.symmetric(horizontal: FFTokens.spacingMd),
          child: ExpansionTile(
            key: const Key('reward-item-terms'),
            shape: const Border(),
            collapsedShape: const Border(),
            tilePadding: EdgeInsets.zero,
            expandedAlignment: Alignment.centerLeft,
            childrenPadding: const EdgeInsets.only(bottom: FFTokens.spacingMd),
            title: Text(context.tr('rewards.terms')),
            children: [Text(terms, style: theme.textTheme.bodyMedium)],
          ),
        ),
      ],
      const SizedBox(height: FFTokens.spacingMd),
      FFActionTile(
        key: const Key('reward-item-cases'),
        icon: Icons.support_agent_outlined,
        title: context.tr('rewards.cases.title'),
        subtitle: context.tr('rewards.item.support'),
        onTap: () => context.push(AppRoutes.memberRewardCases),
      ),
    ];
  }

  Widget _unavailableNotice(
    BuildContext context,
    MemberReward r,
    RewardFulfilmentNotice n,
    String lang,
  ) {
    final theme = Theme.of(context);
    final when = n.at == null ? '' : rewardStamp(n.at!, lang);
    final until = n.protectedUntil ?? r.expiresAt;
    return Semantics(
      container: true,
      liveRegion: true,
      child: FFCard(
        key: const Key('reward-unav-notice'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FFAlert(
              tone: FFAlertTone.warning,
              message: context
                  .tr('rewards.unav.title')
                  .replaceFirst(
                    '{gym}',
                    n.gymName.isEmpty ? r.gymName : n.gymName,
                  )
                  .replaceFirst('{when}', when),
            ),
            const SizedBox(height: FFTokens.spacingSm),
            Text(
              context.tr('rewards.unav.reason.${n.reason}'),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: FFTokens.spacingXs),
            Text(
              context.tr('rewards.unav.safe'),
              style: theme.textTheme.bodyMedium,
            ),
            if (until != null) ...[
              const SizedBox(height: FFTokens.spacingXs),
              Text(
                context
                    .tr(
                      n.underReview
                          ? 'rewards.unav.review'
                          : 'rewards.unav.until',
                    )
                    .replaceFirst('{date}', rewardStamp(until, lang)),
                key: const Key('reward-unav-until'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: FFTokens.spacingXs),
            Text(
              context.tr('rewards.unav.guidance'),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: FFTokens.spacingSm),
            _reportButton(context, r, reported: n.memberReportedAt),
          ],
        ),
      ),
    );
  }

  Widget _reportButton(
    BuildContext context,
    MemberReward r, {
    DateTime? reported,
  }) {
    final lang = FFLocaleScope.of(context).locale.languageCode;
    final msg = _reportMessage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (reported != null)
          Text(
            context
                .tr('rewards.unav.report.done')
                .replaceFirst('{when}', rewardStamp(reported, lang)),
            key: const Key('reward-unav-reported'),
            style: Theme.of(context).textTheme.bodySmall,
          )
        else if (r.canReportUnavailable)
          FFButton(
            key: const Key('reward-unav-report'),
            label: context.tr('rewards.unav.report'),
            variant: FFButtonVariant.secondary,
            fullWidth: true,
            loading: _reporting,
            onPressed: _reporting ? null : _reportStillUnavailable,
          ),
        if (msg != null) ...[
          const SizedBox(height: FFTokens.spacingXs),
          Semantics(
            liveRegion: true,
            child: Text(
              context.tr(msg),
              key: const Key('reward-unav-report-message'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ],
    );
  }
}
