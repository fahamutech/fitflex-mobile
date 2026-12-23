import 'package:flutter/material.dart';

import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/rewards.dart';
import 'reward_widgets.dart';

/// Short words for a situation code; a code this build does not know gets the
/// neutral "being reviewed" wording, never the raw code.
String rewardSituationTitle(BuildContext context, RewardSituation s) =>
    context.tr(switch (s.code) {
      RewardSituation.closed => 'pcm.mb.closed.title',
      RewardSituation.suspended => 'pcm.mb.held.title',
      RewardSituation.terminated => 'pcm.mb.ended.title',
      _ => 'pcm.mb.review.title',
    });

/// M7-5F (D-R127): what has happened to a campaign and what it means for this
/// member, in plain words. It says what the member keeps and where to turn;
/// it never says who decided, why, or anything about the gym's costs.
class RewardSituationCard extends StatelessWidget {
  const RewardSituationCard({
    super.key,
    required this.situation,
    required this.joined,
    this.remaining,
    this.completed = false,
  });

  final RewardSituation situation;

  /// The member has a card in this campaign.
  final bool joined;

  /// Stamps still needed, when the member is still collecting.
  final int? remaining;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final s = situation;
    final theme = Theme.of(context);
    final until = s.earningEndsAt;
    final body = switch (s.code) {
      RewardSituation.closed =>
        joined && until != null
            ? context
                  .tr('pcm.mb.closed.joined')
                  .replaceFirst('{date}', rewardEndDay(context, until))
            : context.tr('pcm.mb.closed.notJoined'),
      RewardSituation.suspended => context.tr('pcm.mb.held.body'),
      RewardSituation.terminated => context.tr('pcm.mb.ended.body'),
      _ => context.tr('pcm.mb.review.body'),
    };
    final left = remaining ?? s.remainingStamps;
    final showLeft =
        joined &&
        !completed &&
        !s.rewardKept &&
        left != null &&
        left > 0 &&
        s.code != RewardSituation.terminated;
    final settled = s.code == RewardSituation.closed;
    return Semantics(
      container: true,
      child: FFCard(
        key: Key('reward-situation-${s.code}'),
        padding: const EdgeInsets.all(FFTokens.spacingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      top: 2,
                      right: FFTokens.spacingSm,
                    ),
                    child: Icon(
                      settled ? Icons.lock_clock_outlined : Icons.info_outline,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      rewardSituationTitle(context, s),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: FFTokens.spacingXs),
            Text(body, style: theme.textTheme.bodyMedium),
            if (showLeft) ...[
              const SizedBox(height: FFTokens.spacingXs),
              Text(
                left == 1
                    ? context.tr('pcm.mb.remaining.one')
                    : context
                          .tr('pcm.mb.remaining')
                          .replaceFirst('{n}', '$left'),
                key: const Key('reward-situation-remaining'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (s.rewardKept) ...[
              const SizedBox(height: FFTokens.spacingSm),
              FFAlert(
                key: const Key('reward-situation-protected'),
                tone: FFAlertTone.success,
                message:
                    '${context.tr('pcm.mb.protected.title')}\n${context.tr('pcm.mb.protected.body')}',
              ),
            ],
            if (joined) ...[
              const SizedBox(height: FFTokens.spacingSm),
              Text(
                context.tr('pcm.mb.terms.original'),
                key: const Key('reward-situation-terms'),
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (joined && !settled) ...[
              const SizedBox(height: FFTokens.spacingSm),
              Text(
                '${context.tr('pcm.mb.help.title')} ${context.tr('pcm.mb.help.body')}',
                key: const Key('reward-situation-help'),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
