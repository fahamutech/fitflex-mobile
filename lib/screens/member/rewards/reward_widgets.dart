import 'package:flutter/material.dart';

import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/redemption.dart';
import '../../../shared/rewards/rewards.dart';
import 'reward_situation.dart';
import '../../../shared/rewards/rewards_flag.dart';
import '../../../shared/tone_theme.dart';

String _lang(BuildContext context) =>
    FFLocaleScope.of(context).locale.languageCode;

/// `key.one` for 1, `key.many` with {n} otherwise.
String rewardCount(BuildContext context, String key, int n) =>
    context.tr(n == 1 ? '$key.one' : '$key.many').replaceFirst('{n}', '$n');

String rewardProgressText(BuildContext context, RewardCard c) => context
    .tr('rewards.progress')
    .replaceFirst('{n}', '${c.stamps}')
    .replaceFirst('{total}', '${c.stampsRequired}');

/// Text in the member's language, from a partner's two languages.
String rewardText(BuildContext context, RewardText t) => t.of(_lang(context));

String rewardDay(BuildContext context, DateTime utc) =>
    rewardDate(utc, _lang(context));

String rewardEndDay(BuildContext context, DateTime end) =>
    rewardLastDay(end, _lang(context));

FFBadgeTone rewardStateTone(RewardCardState s) => switch (s) {
  RewardCardState.collecting => FFBadgeTone.brand,
  RewardCardState.completed || RewardCardState.ready => FFBadgeTone.success,
  RewardCardState.membershipExpired ||
  RewardCardState.passEnded ||
  RewardCardState.notCounting ||
  RewardCardState.paused ||
  RewardCardState.underReview => FFBadgeTone.warning,
  _ => FFBadgeTone.gray,
};

/// What the state means for the member, or null when nothing needs saying.
/// A3: an ended FitFlex Pass is worded for the member's situation and never
/// implies a membership counts where only Pass visits do, or that earned
/// rewards are affected.
///
/// D-R131: when the campaign's situation is explained right beside the card
/// ([situationShown]), the card does not repeat it with a second, competing
/// "paused" or "ending" message.
String? rewardStateNote(
  BuildContext context,
  RewardCard c,
  RewardCardState s, {
  bool situationShown = false,
}) {
  final base =
      situationShown &&
          c.situation != null &&
          (s == RewardCardState.paused || s == RewardCardState.closing)
      ? null
      : _stateNote(context, c, s);
  final extra = <String>[
    if (c.membershipNotice == 'pass_ended_reward_kept' &&
        s == RewardCardState.ready)
      context.tr('rewards.note.passEndedRewardKept'),
    if (c.membershipNotice == 'pass_ended_membership_counts' &&
        s == RewardCardState.collecting)
      context.tr('rewards.note.passEndedMembershipCounts'),
    if (c.heldRewards > 0 &&
        (s == RewardCardState.passEnded ||
            c.membershipNotice == 'pass_ended_membership_counts'))
      context.tr('rewards.note.heldRewardsKept'),
  ];
  if (base == null && extra.isEmpty) return null;
  return [?base, ...extra].join(' ');
}

String? _stateNote(BuildContext context, RewardCard c, RewardCardState s) =>
    switch (s) {
      RewardCardState.membershipExpired => context.tr(
        'rewards.note.membershipExpired',
      ),
      RewardCardState.passEnded => context.tr(
        c.membershipNotice == 'pass_ended_pass_only'
            ? 'rewards.note.passEndedPassOnly'
            : 'rewards.note.passEnded',
      ),
      RewardCardState.notCounting => context.tr('rewards.note.notCounting'),
      RewardCardState.paused => context.tr('rewards.note.paused'),
      RewardCardState.closing => context.tr('rewards.note.closing'),
      RewardCardState.completed => context.tr('rewards.note.completed'),
      RewardCardState.ready =>
        c.rewardExpiresAt == null
            ? context.tr(
                loyaltyRedemptionEnabled
                    ? 'rewards.note.readyRedeem'
                    : 'rewards.note.ready',
              )
            : context
                  .tr(
                    loyaltyRedemptionEnabled
                        ? 'rewards.note.readyUntilRedeem'
                        : 'rewards.note.readyUntil',
                  )
                  .replaceFirst(
                    '{date}',
                    rewardDay(context, c.rewardExpiresAt!),
                  ),
      RewardCardState.underReview => context.tr('rewards.note.underReview'),
      RewardCardState.removed => context.tr('rewards.note.removed'),
      _ => null,
    };

/// The reward's picture, or a gift icon.
/// The reward's picture; else the gym's public photo; else a gift icon.
class RewardPicture extends StatelessWidget {
  const RewardPicture({
    super.key,
    required this.url,
    this.gymImage,
    this.size = 56,
  });

  final String? url;
  final String? gymImage;
  final double size;

  String? get _src => (url?.isNotEmpty ?? false)
      ? url
      : (gymImage?.isNotEmpty ?? false)
      ? gymImage
      : null;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final icon = ColoredBox(
      key: const Key('reward-picture-gift'),
      color: cs.surfaceContainerHighest,
      child: Center(
        child: Icon(Icons.card_giftcard, color: cs.primary, size: size * 0.45),
      ),
    );
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(FFTokens.radiusLg),
        child: SizedBox.square(
          dimension: size,
          child: _src == null
              ? icon
              : FFRemoteImage(
                  src: _src!,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  fallback: icon,
                ),
        ),
      ),
    );
  }
}

/// Stamps as circles: a tick for each one collected, the number for each one
/// still to come, so progress never depends on colour. Long cards (more than
/// [maxCircles]) show a bar instead. Decorative: the text beside it says the
/// same thing to screen readers.
class RewardStampRow extends StatelessWidget {
  const RewardStampRow({
    super.key,
    required this.collected,
    required this.required,
  });

  static const maxCircles = 12;
  static const _size = 36.0;

  final int collected;
  final int required;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tones = FFToneTheme.of(context);
    final filled = collected.clamp(0, required);
    if (required > maxCircles) {
      return ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(FFTokens.radiusFull),
          child: LinearProgressIndicator(
            key: const Key('reward-stamp-bar'),
            value: required == 0 ? 0 : filled / required,
            minHeight: 12,
            backgroundColor: cs.surfaceContainerHighest,
          ),
        ),
      );
    }
    return ExcludeSemantics(
      child: Wrap(
        spacing: FFTokens.spacingSm,
        runSpacing: FFTokens.spacingSm,
        children: [
          for (var i = 1; i <= required; i++)
            Container(
              key: Key(i <= filled ? 'stamp-filled-$i' : 'stamp-open-$i'),
              width: _size,
              height: _size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i <= filled ? cs.primary : cs.surfaceContainerHighest,
                border: Border.all(
                  color: i <= filled ? cs.primary : tones.neutral.dot,
                ),
              ),
              child: i <= filled
                  ? Icon(Icons.check, size: 20, color: cs.onPrimary)
                  : Text(
                      '$i',
                      textScaler: TextScaler.noScaling,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}

/// A digital stamp card. [onTap] opens it; the full page passes none.
class RewardStampCard extends StatelessWidget {
  const RewardStampCard({
    super.key,
    required this.card,
    required this.state,
    this.onTap,
    this.situationShown = false,
  });

  /// D-R131: a [RewardSituationCard] follows this card on the same screen.
  final bool situationShown;
  final RewardCard card;
  final RewardCardState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall;
    final note = rewardStateNote(
      context,
      card,
      state,
      situationShown: situationShown,
    );
    final counting =
        state == RewardCardState.collecting ||
        state == RewardCardState.membershipExpired ||
        state == RewardCardState.passEnded ||
        state == RewardCardState.notCounting ||
        state == RewardCardState.paused;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RewardPicture(url: card.rewardImageUrl, gymImage: card.gymImage),
            const SizedBox(width: FFTokens.spacingSm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(card.gymName, style: theme.textTheme.labelMedium),
                  const SizedBox(height: FFTokens.spacing2xs),
                  Text(
                    rewardText(context, card.rewardName),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: FFTokens.spacingXs),
                  FFBadge(
                    label: context.tr('rewards.state.${state.name}'),
                    tone: rewardStateTone(state),
                    dot: true,
                    wrap: true,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: FFTokens.spacingMd),
        Text(
          rewardProgressText(context, card),
          key: const Key('reward-progress'),
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: FFTokens.spacingSm),
        RewardStampRow(collected: card.stamps, required: card.stampsRequired),
        if (counting && card.remaining > 0) ...[
          const SizedBox(height: FFTokens.spacingSm),
          Text(
            rewardCount(context, 'rewards.remaining', card.remaining),
            style: theme.textTheme.bodyMedium,
          ),
        ],
        const SizedBox(height: FFTokens.spacingXs),
        Text(
          card.lastVisitAt == null
              ? context.tr('rewards.noVisits')
              : context
                    .tr('rewards.lastVisit')
                    .replaceFirst(
                      '{date}',
                      rewardDay(context, card.lastVisitAt!),
                    ),
          style: muted,
        ),
        if (counting && card.campaignEndsAt != null)
          Text(
            context
                .tr('rewards.endsOn')
                .replaceFirst(
                  '{date}',
                  rewardEndDay(context, card.campaignEndsAt!),
                ),
            style: muted,
          ),
        if (note != null) ...[
          const SizedBox(height: FFTokens.spacingSm),
          FFAlert(
            message: note,
            tone: switch (rewardStateTone(state)) {
              FFBadgeTone.success => FFAlertTone.success,
              FFBadgeTone.warning => FFAlertTone.warning,
              _ => FFAlertTone.info,
            },
          ),
        ],
        // M7-5F: in a list, a campaign's situation is named; the card page
        // explains it in full.
        if (onTap != null && card.situation != null) ...[
          const SizedBox(height: FFTokens.spacingSm),
          FFBadge(
            key: Key('reward-situation-badge-${card.situation!.code}'),
            label: rewardSituationTitle(context, card.situation!),
            tone: FFBadgeTone.warning,
            wrap: true,
          ),
        ],
      ],
    );
    return FFCard(
      padding: EdgeInsets.zero,
      child: onTap == null
          ? Padding(
              padding: const EdgeInsets.all(FFTokens.spacingMd),
              child: body,
            )
          : Semantics(
              button: true,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.all(FFTokens.spacingMd),
                  child: body,
                ),
              ),
            ),
    );
  }
}

/// A campaign preview: the gym, the reward, what it takes and whether the
/// member can join.
class RewardCampaignCard extends StatelessWidget {
  const RewardCampaignCard({
    super.key,
    required this.campaign,
    required this.onTap,
    this.showGym = true,
  });

  final RewardCampaign campaign;
  final VoidCallback onTap;
  final bool showGym;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = campaign;
    final description = rewardText(context, c.terms.rewardDescription);
    return FFCard(
      padding: EdgeInsets.zero,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(FFTokens.spacingMd),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RewardPicture(
                  url: c.terms.rewardImageUrl,
                  gymImage: c.gymImage,
                ),
                const SizedBox(width: FFTokens.spacingSm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showGym)
                        Text(c.gymName, style: theme.textTheme.labelMedium),
                      Text(
                        rewardText(context, c.terms.rewardName),
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        rewardText(context, c.terms.name),
                        style: theme.textTheme.bodySmall,
                      ),
                      if (description.isNotEmpty)
                        Text(
                          description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      const SizedBox(height: FFTokens.spacingXs),
                      Text(
                        context
                            .tr('rewards.campaign.visits')
                            .replaceFirst('{n}', '${c.terms.stampsRequired}'),
                        style: theme.textTheme.bodySmall,
                      ),
                      if (c.endsAt != null)
                        Text(
                          context
                              .tr('rewards.endsOn')
                              .replaceFirst(
                                '{date}',
                                rewardEndDay(context, c.endsAt!),
                              ),
                          style: theme.textTheme.bodySmall,
                        ),
                      const SizedBox(height: FFTokens.spacingSm),
                      FFBadge(
                        label: context.tr(rewardEligibilityKey(c.eligibility)),
                        tone: c.canJoin || c.eligibility == 'already_enrolled'
                            ? FFBadgeTone.brand
                            : FFBadgeTone.gray,
                        wrap: true,
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The three ways a Rewards page can fail to show its content: loading, the
/// server having Rewards off, and a request that failed.
class RewardsPageBody extends StatelessWidget {
  const RewardsPageBody({
    super.key,
    required this.loading,
    required this.error,
    required this.hasContent,
    required this.onRefresh,
    required this.children,
  });

  final bool loading;
  final Object? error;

  /// Something was loaded before: it stays on screen if a refresh fails.
  final bool hasContent;
  final Future<void> Function() onRefresh;
  final List<Widget> Function(BuildContext context) children;

  @override
  Widget build(BuildContext context) {
    final List<Widget> content;
    if (hasContent) {
      content = [
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
            child: FFAlert(
              key: const Key('rewards-refresh-failed'),
              tone: FFAlertTone.warning,
              message: rewardsErrorMessage(FFLocaleScope.of(context), error!),
            ),
          ),
        ...children(context),
      ];
    } else if (loading) {
      content = [
        FFSkeletonList(count: 3, semanticLabel: context.tr('common.loading')),
      ];
    } else if (error != null && isRewardsUnavailable(error!)) {
      content = [
        FFEmptyState(
          key: const Key('rewards-unavailable'),
          icon: Icons.card_giftcard,
          title: context.tr('rewards.unavailable.title'),
          body: context.tr('rewards.unavailable.body'),
        ),
      ];
    } else {
      content = [
        FFErrorState(
          key: const Key('rewards-error'),
          message: error == null
              ? null
              : rewardsErrorMessage(FFLocaleScope.of(context), error!),
          onRetry: onRefresh,
        ),
      ];
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(FFTokens.spacingLg),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: content,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── M6c: redemption and cases ───────────────────────────────────────────────

/// A label and its value on one line, readable as one phrase.
class RewardFact extends StatelessWidget {
  const RewardFact({
    super.key,
    required this.label,
    required this.value,
    this.valueKey,
  });

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: FFTokens.spacingXs / 2),
      child: MergeSemantics(
        child: Wrap(
          spacing: FFTokens.spacingXs,
          children: [
            Text('$label:', style: theme.textTheme.bodySmall),
            Text(value, key: valueKey, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

FFBadgeTone rewardItemTone(RewardItemState s) => switch (s) {
  RewardItemState.ready || RewardItemState.restored => FFBadgeTone.success,
  RewardItemState.nearExpiry ||
  RewardItemState.temporarilyUnavailable ||
  RewardItemState.underReview => FFBadgeTone.warning,
  _ => FFBadgeTone.gray,
};

/// One redemption in a reward's history: the original stays listed after a
/// correction, marked as corrected.
class RewardHistoryLine extends StatelessWidget {
  const RewardHistoryLine({super.key, required this.entry, this.onReport});

  final RewardRedemptionEntry entry;
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final lang = FFLocaleScope.of(context).locale.languageCode;
    final theme = Theme.of(context);
    final at = entry.confirmedAt;
    return Padding(
      padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
      child: FFCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    entry.reference,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                FFBadge(
                  label: context.tr(
                    entry.corrected
                        ? 'rewards.history.corrected'
                        : 'rewards.history.stands',
                  ),
                  tone: entry.corrected
                      ? FFBadgeTone.gray
                      : FFBadgeTone.success,
                ),
              ],
            ),
            if (at != null)
              Text(
                context
                    .tr('rewards.history.redeemedOn')
                    .replaceFirst('{when}', rewardStamp(at, lang)),
                style: theme.textTheme.bodySmall,
              ),
            if (entry.corrected && entry.correctedAt != null)
              Text(
                context
                    .tr('rewards.history.correctedOn')
                    .replaceFirst(
                      '{date}',
                      rewardStamp(entry.correctedAt!, lang),
                    ),
                style: theme.textTheme.bodySmall,
              ),
            if (onReport != null)
              Align(
                alignment: Alignment.centerLeft,
                child: FFButton(
                  key: Key('reward-history-report-${entry.reference}'),
                  label: context.tr('rewards.problem.open'),
                  variant: FFButtonVariant.ghost,
                  size: FFButtonSize.sm,
                  onPressed: onReport,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The member's case status as a label key.
String rewardCaseStatusKey(RewardCase c) => switch (c.status) {
  'received' => 'rewards.cases.status.received',
  'in_review' => 'rewards.cases.status.in_review',
  'information_needed' => 'rewards.cases.status.information_needed',
  'resolved' =>
    c.restored
        ? 'rewards.cases.status.restored'
        : 'rewards.cases.status.stands',
  _ => 'rewards.cases.status.in_review',
};

/// What the status means now, in one sentence.
String rewardCaseExplainKey(RewardCase c) => switch (c.status) {
  'received' => 'rewards.cases.explain.received',
  'information_needed' => 'rewards.cases.explain.information_needed',
  'resolved' =>
    c.restored
        ? 'rewards.cases.explain.restored'
        : 'rewards.cases.explain.stands',
  _ => 'rewards.cases.explain.in_review',
};

FFBadgeTone rewardCaseTone(RewardCase c) => switch (c.status) {
  'information_needed' => FFBadgeTone.warning,
  'resolved' => c.restored ? FFBadgeTone.success : FFBadgeTone.gray,
  _ => FFBadgeTone.brand,
};

/// The case number support asks for.
String rewardCaseNumber(String id) => id;

/// One dated line of a case's timeline.
class RewardTimelineLine extends StatelessWidget {
  const RewardTimelineLine({super.key, required this.text, required this.at});
  final String text;
  final DateTime at;

  @override
  Widget build(BuildContext context) {
    final lang = FFLocaleScope.of(context).locale.languageCode;
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.circle, size: 10, color: theme.colorScheme.primary),
            const SizedBox(width: FFTokens.spacingSm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text, style: theme.textTheme.bodyMedium),
                  Text(rewardStamp(at, lang), style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
