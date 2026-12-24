import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../shared/api_client.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/formatters.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/rewards.dart';
import 'reward_situation.dart';
import 'reward_widgets.dart';

/// One stamp card: progress, what its state means, its stamp history, its
/// terms, and leaving.
class MemberRewardCardPage extends StatefulWidget {
  const MemberRewardCardPage({super.key, required this.enrolmentId});

  final String enrolmentId;

  @override
  State<MemberRewardCardPage> createState() => _MemberRewardCardPageState();
}

class _MemberRewardCardPageState extends State<MemberRewardCardPage> {
  RewardCard? _card;
  String? _eligibility;
  List<RewardStamp> _stamps = const [];
  Object? _error;
  bool _loading = true;
  bool _started = false;
  bool _leaving = false;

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
      // Newest first: almost always on the first page.
      RewardCard? card;
      String? cursor;
      for (var i = 0; i < 5 && card == null; i++) {
        final page = await api.rewardCardsPage(cursor: cursor);
        card = RewardCard.listFrom(
          page['cards'],
        ).where((c) => c.enrolmentId == widget.enrolmentId).firstOrNull;
        cursor = page['next']?.toString();
        if (cursor == null) break;
      }
      if (card == null) {
        throw ApiException(404, const {'error': 'card_not_found'});
      }
      final stamps = await api.rewardCardStamps(card.enrolmentId);
      // The server sends what the member can do now with the card itself.
      final eligibility = card.eligibility;
      if (!mounted) return;
      setState(() {
        _card = card;
        _eligibility = eligibility;
        _stamps = [
          for (final s in stamps)
            if (s is Map) RewardStamp.fromJson(Map<String, dynamic>.from(s)),
        ].reversed.toList();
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

  Future<void> _leave() async {
    final card = _card;
    if (card == null || _leaving) return;
    setState(() => _leaving = true);
    try {
      final api = AppScope.of(context).api;
      // Asked for now, so the member confirms what would really happen.
      final preview = await api.rewardWithdrawalPreview(card.campaignId);
      if (!mounted) return;
      final effect = Map<String, dynamic>.from(
        (preview['effect'] as Map?) ?? const {},
      );
      if (effect['allowed'] != true) {
        throw ApiException(409, {'error': effect['code']});
      }
      // Nothing is being sent while the member reads; the dialog is modal.
      setState(() => _leaving = false);
      final ok = await showFFConfirmDialog(
        context,
        title: context.tr('rewards.leave.title'),
        message: [
          context
              .tr('rewards.leave.progress')
              .replaceFirst('{n}', '${effect['stampsKept']}')
              .replaceFirst('{total}', '${effect['stampsRequired']}'),
          if (effect['reservationReleased'] == true)
            context.tr('rewards.leave.place'),
          context.tr('rewards.leave.rejoin'),
          context.tr('rewards.leave.kept'),
        ].join('\n\n'),
        confirmLabel: context.tr('rewards.leave.confirm'),
        cancelLabel: context.tr('rewards.leave.stay'),
        destructive: true,
        confirmKey: const Key('reward-leave-confirm'),
      );
      if (!ok || !mounted) return;
      setState(() => _leaving = true);
      await api.leaveRewardCampaign(
        card.campaignId,
        enrolmentId: '${preview['enrolmentId']}',
      );
      if (!mounted) return;
      FFSnack.success(context, context.tr('rewards.left'));
      await _load();
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.code == 'not_enrolled') {
        // An earlier try got through but its answer was lost: they have left.
        FFSnack.success(context, context.tr('rewards.left'));
      } else {
        FFSnack.error(
          context,
          rewardsErrorMessage(FFLocaleScope.of(context), e),
        );
      }
      if (e is ApiException) await _load();
    } finally {
      if (mounted) setState(() => _leaving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('rewards.card.title'))),
    body: RewardsPageBody(
      loading: _loading,
      error: _error,
      hasContent: _card != null,
      onRefresh: _load,
      children: _content,
    ),
  );

  List<Widget> _content(BuildContext context) {
    final card = _card!;
    final state = card.state(eligibility: _eligibility);
    final theme = Theme.of(context);
    final terms = rewardText(context, card.terms);
    final description = rewardText(context, card.rewardDescription);
    return [
      RewardStampCard(
        card: card,
        state: state,
        situationShown: card.situation != null,
      ),
      if (card.situation != null)
        RewardSituationCard(
          situation: card.situation!,
          joined: true,
          remaining: card.remaining,
          completed: card.completed,
        ),
      if (description.isNotEmpty)
        Text(description, style: theme.textTheme.bodyMedium),
      if (card.joinedAt != null)
        Text(
          context
              .tr('rewards.joinedOn')
              .replaceFirst('{date}', rewardDay(context, card.joinedAt!)),
          style: theme.textTheme.bodySmall,
        ),
      FFSectionTitle(context.tr('rewards.stamps.title')),
      if (_stamps.isEmpty)
        Text(
          context.tr('rewards.stamps.empty'),
          key: const Key('reward-stamps-empty'),
          style: theme.textTheme.bodyMedium,
        ),
      if (_stamps.isNotEmpty)
        FFCard(
          padding: const EdgeInsets.symmetric(horizontal: FFTokens.spacingMd),
          child: Column(children: [for (final s in _stamps) _StampLine(s)]),
        ),
      if (terms.isNotEmpty) ...[
        const SizedBox(height: FFTokens.spacingSm),
        FFCard(
          padding: const EdgeInsets.symmetric(horizontal: FFTokens.spacingMd),
          child: ListTileTheme.merge(
            tileColor: Colors.transparent,
            child: ExpansionTile(
              key: const Key('reward-card-terms'),
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(
                bottom: FFTokens.spacingMd,
              ),
              expandedAlignment: Alignment.centerLeft,
              title: Text(context.tr('rewards.terms')),
              children: [Text(terms, style: theme.textTheme.bodyMedium)],
            ),
          ),
        ),
      ],
      if (card.isActive && !card.completed) ...[
        const SizedBox(height: FFTokens.spacingMd),
        FFButton(
          key: const Key('reward-leave'),
          label: context.tr('rewards.leave'),
          variant: FFButtonVariant.ghost,
          fullWidth: true,
          loading: _leaving,
          onPressed: _leaving ? null : _leave,
        ),
      ],
    ];
  }
}

class _StampLine extends StatelessWidget {
  const _StampLine(this.stamp);

  final RewardStamp stamp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = stamp;
    final why = switch (s.type) {
      'reverse' => context.tr('rewards.stamp.reverse.why'),
      'restore' => context.tr('rewards.stamp.restore.why'),
      _ => null,
    };
    final lang = FFLocaleScope.of(context).locale.languageCode;
    return MergeSemantics(
      child: ListTile(
        key: Key('reward-stamp-${s.type}'),
        contentPadding: EdgeInsets.zero,
        tileColor: Colors.transparent,
        leading: Icon(switch (s.type) {
          'earn' => Icons.check_circle_outline,
          'reverse' => Icons.remove_circle_outline,
          'restore' => Icons.restart_alt,
          _ => Icons.edit_outlined,
        }, color: theme.colorScheme.onSurfaceVariant),
        title: Text(context.tr(s.titleKey)),
        subtitle: Text(
          [
            if (s.businessDate != null)
              context
                  .tr('rewards.stamp.visitOn')
                  .replaceFirst(
                    '{date}',
                    formatDate(s.businessDate, locale: lang),
                  ),
            ?why,
          ].join('\n'),
        ),
      ),
    );
  }
}
