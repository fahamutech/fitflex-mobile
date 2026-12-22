import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/rewards.dart';
import '../../../shared/rewards/rewards_flag.dart';
import '../member_shell.dart';
import 'reward_widgets.dart';

/// Home: the member's nearest card, only while they have one in progress,
/// completed or ready. [cards] is empty with Rewards off.
class HomeRewardsCard extends StatelessWidget {
  const HomeRewardsCard({
    super.key,
    required this.cards,
    this.offers = const [],
  });

  final List<RewardCard> cards;

  /// Campaigns the member can join (asked only when they have no card).
  final List<RewardCampaign> offers;

  @override
  Widget build(BuildContext context) {
    final data = RewardsOverview(cards: cards, campaigns: const []);
    final shown = [...data.ready, ...data.completed, ...data.active];
    final offer = offers.where((c) => c.canJoin).firstOrNull;
    if (shown.isEmpty && offer == null) return const SizedBox.shrink();
    final tt = Theme.of(context).textTheme;
    final Widget row;
    if (shown.isNotEmpty) {
      final c = shown.first;
      final state = data.stateOf(c);
      row = _row(
        context,
        key: const Key('home-rewards-open'),
        picture: RewardPicture(
          url: c.rewardImageUrl,
          gymImage: c.gymImage,
          size: 48,
        ),
        title: rewardText(context, c.rewardName),
        lines: [
          c.gymName,
          state == RewardCardState.collecting
              ? rewardProgressText(context, c)
              : context.tr('rewards.state.${state.name}'),
        ],
        onTap: () => context.push(AppRoutes.memberRewardCard(c.enrolmentId)),
      );
    } else {
      row = _row(
        context,
        key: const Key('home-rewards-offer'),
        picture: RewardPicture(
          url: offer!.terms.rewardImageUrl,
          gymImage: offer.gymImage,
          size: 48,
        ),
        title: rewardText(context, offer.terms.rewardName),
        lines: [
          context.tr('rewards.home.offer').replaceFirst('{gym}', offer.gymName),
        ],
        onTap: () => context.push(AppRoutes.memberRewardCampaign(offer.id)),
      );
    }
    return FFCard(
      key: const Key('home-rewards-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    context.tr('rewards.home.title'),
                    style: tt.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              FFButton(
                key: const Key('home-rewards-see-all'),
                label: context.tr('rewards.home.seeAll'),
                variant: FFButtonVariant.ghost,
                size: FFButtonSize.sm,
                onPressed: () => context.push(AppRoutes.memberRewards),
              ),
            ],
          ),
          row,
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required Key key,
    required Widget picture,
    required String title,
    required List<String> lines,
    required VoidCallback onTap,
  }) {
    final tt = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      child: InkWell(
        key: key,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: FFTokens.spacingXs),
          child: Row(
            children: [
              picture,
              const SizedBox(width: FFTokens.spacingSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: tt.titleSmall),
                    for (final l in lines) Text(l, style: tt.bodySmall),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Activity: from a gym visit to the stamp card at that gym, when there is
/// one. Nothing is fetched: the shell already has the member's cards.
class VisitRewardsLink extends StatelessWidget {
  const VisitRewardsLink({super.key, required this.gymId});

  final String? gymId;

  @override
  Widget build(BuildContext context) {
    final data = context
        .dependOnInheritedWidgetOfExactType<MemberDataScope>()
        ?.notifier;
    if (!loyaltyRewardsEnabled || data == null || gymId == null) {
      return const SizedBox.shrink();
    }
    final mine = data.rewardCards
        .where((c) => c.gymId == gymId && (c.isActive || c.completed))
        .firstOrNull;
    if (mine == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: FFTokens.spacingSm),
      child: FFButton(
        key: Key('visit-rewards-${mine.enrolmentId}'),
        label: context.tr('rewards.activity.link'),
        icon: Icons.card_giftcard,
        variant: FFButtonVariant.ghost,
        size: FFButtonSize.sm,
        maxLines: 2,
        onPressed: () =>
            context.push(AppRoutes.memberRewardCard(mine.enrolmentId)),
      ),
    );
  }
}

/// Gym page: that gym's running campaigns. Nothing at all when Rewards is
/// off, the request fails or the gym has none.
class GymRewardsSection extends StatefulWidget {
  const GymRewardsSection({super.key, required this.gymId});

  final String gymId;

  @override
  State<GymRewardsSection> createState() => _GymRewardsSectionState();
}

class _GymRewardsSectionState extends State<GymRewardsSection> {
  List<RewardCampaign> _campaigns = const [];
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || !loyaltyRewardsEnabled) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    try {
      final out = await AppScope.of(
        context,
      ).api.rewardCampaigns(gymId: widget.gymId);
      if (!mounted) return;
      setState(
        () => _campaigns = [for (final c in out) ?RewardCampaign.fromJson(c)],
      );
    } catch (_) {
      // Rewards is an extra here, never a blocker for the gym page.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_campaigns.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const Key('gym-section-rewards'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FFSectionTitle(context.tr('rewards.section.gym')),
        for (final c in _campaigns)
          RewardCampaignCard(
            key: Key('reward-campaign-${c.id}'),
            campaign: c,
            showGym: false,
            onTap: () async {
              await context.push(AppRoutes.memberRewardCampaign(c.id));
              if (mounted) await _load();
            },
          ),
      ],
    );
  }
}

/// After a successful check-in: what this visit did for my stamp card. The
/// check-in is already confirmed above it and never depends on this: any
/// failure, or a visit with no card, shows nothing.
class CheckinRewardFeedback extends StatefulWidget {
  const CheckinRewardFeedback({
    super.key,
    required this.checkinId,
    this.repeated = false,
    this.waits = const [
      Duration(milliseconds: 600),
      Duration(seconds: 2),
      Duration(seconds: 4),
      Duration(seconds: 6),
    ],
  });

  final String checkinId;

  /// The visit was already recorded (a second scan today): show the card,
  /// without announcing its stamp again.
  final bool repeated;

  /// How long to wait before each question; the server stamps the visit just
  /// after it confirms the check-in.
  final List<Duration> waits;

  @override
  State<CheckinRewardFeedback> createState() => _CheckinRewardFeedbackState();
}

class _CheckinRewardFeedbackState extends State<CheckinRewardFeedback> {
  RewardVisit? _visit;
  RewardCard? _card;
  RewardInvitation? _invitation;
  Timer? _timer;
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    if (loyaltyRewardsEnabled) _next();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _next() {
    if (_asked >= widget.waits.length) return;
    _timer = Timer(widget.waits[_asked++], _ask);
  }

  Future<void> _ask() async {
    if (!mounted) return;
    try {
      final out = await AppScope.of(context).api.rewardVisit(widget.checkinId);
      if (!mounted) return;
      final visit = RewardVisit.fromJson(
        Map<String, dynamic>.from(out['visit'] as Map),
      );
      setState(() {
        _visit = visit;
        _card = RewardCard.fromJson(out['card']);
        _invitation = widget.repeated
            ? null
            : RewardInvitation.from(out['invitation']);
      });
      if (visit.status == 'pending') _next();
    } catch (e) {
      // Off on the server: stop. Anything else may pass: ask again quietly.
      if (mounted && !isRewardsUnavailable(e)) _next();
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = _card;
    final status = _visit?.status;
    if (status == 'pending' || status == 'under_review') {
      return Padding(
        padding: const EdgeInsets.only(top: FFTokens.spacingMd),
        child: Semantics(
          liveRegion: true,
          child: FFAlert(
            key: const Key('checkin-reward-pending'),
            message: context.tr('rewards.checkin.pending'),
          ),
        ),
      );
    }
    final invite = _invitation;
    if (status == 'not_counted' && invite != null) {
      return Padding(
        padding: const EdgeInsets.only(top: FFTokens.spacingMd),
        child: Semantics(
          liveRegion: true,
          container: true,
          child: FFCard(
            key: const Key('checkin-reward-invitation'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.tr('rewards.invite.title'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: FFTokens.spacingXs),
                Text(
                  context
                      .tr('rewards.invite.body')
                      .replaceFirst('{gym}', invite.gymName)
                      .replaceFirst(
                        '{reward}',
                        rewardText(context, invite.rewardName),
                      ),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: FFTokens.spacingSm),
                FFButton(
                  key: const Key('checkin-reward-invitation-open'),
                  label: context.tr('rewards.invite.action'),
                  onPressed: () => context.push(
                    AppRoutes.memberRewardCampaign(invite.campaignId),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (status != 'stamped' || card == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: FFTokens.spacingMd),
      child: Semantics(
        liveRegion: true,
        container: true,
        child: Column(
          key: const Key('checkin-reward-earned'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FFSectionTitle(
              context.tr(
                widget.repeated
                    ? 'rewards.card.title'
                    : card.completed
                    ? 'rewards.checkin.completed'
                    : 'rewards.checkin.earned',
              ),
            ),
            RewardStampCard(
              card: card,
              state: card.state(),
              onTap: () =>
                  context.push(AppRoutes.memberRewardCard(card.enrolmentId)),
            ),
          ],
        ),
      ),
    );
  }
}
