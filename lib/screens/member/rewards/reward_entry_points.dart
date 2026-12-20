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
import 'reward_widgets.dart';

/// Home: the member's nearest card, only while they have one in progress,
/// completed or ready. [cards] is empty with Rewards off.
class HomeRewardsCard extends StatelessWidget {
  const HomeRewardsCard({super.key, required this.cards});

  final List<RewardCard> cards;

  @override
  Widget build(BuildContext context) {
    final data = RewardsOverview(cards: cards, campaigns: const []);
    final shown = [...data.ready, ...data.completed, ...data.active];
    if (shown.isEmpty) return const SizedBox.shrink();
    final c = shown.first;
    final state = data.stateOf(c);
    final tt = Theme.of(context).textTheme;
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
          Semantics(
            button: true,
            child: InkWell(
              key: const Key('home-rewards-open'),
              onTap: () =>
                  context.push(AppRoutes.memberRewardCard(c.enrolmentId)),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: FFTokens.spacingXs,
                ),
                child: Row(
                  children: [
                    RewardPicture(url: c.rewardImageUrl, size: 48),
                    const SizedBox(width: FFTokens.spacingSm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rewardText(context, c.rewardName),
                            style: tt.titleSmall,
                          ),
                          Text(c.gymName, style: tt.bodySmall),
                          Text(
                            state == RewardCardState.collecting
                                ? rewardProgressText(context, c)
                                : context.tr('rewards.state.${state.name}'),
                            style: tt.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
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
