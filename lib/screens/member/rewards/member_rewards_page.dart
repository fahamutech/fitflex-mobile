import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/redemption.dart';
import '../../../shared/rewards/rewards.dart';
import '../../../shared/rewards/rewards_flag.dart';
import 'reward_widgets.dart';

/// My Rewards: what I'm collecting, what is ready, and what I could join.
class MemberRewardsPage extends StatefulWidget {
  const MemberRewardsPage({super.key, this.now, this.historyOnly = false});

  /// Injectable clock for tests.
  final DateTime? now;

  /// The Reward history page: the same cards, past ones only.
  final bool historyOnly;

  @override
  State<MemberRewardsPage> createState() => _MemberRewardsPageState();
}

class _MemberRewardsPageState extends State<MemberRewardsPage> {
  RewardsOverview? _data;

  /// M6c: the member's issued rewards, to open a card's reward itself.
  List<MemberReward> _rewards = const [];
  String? _next;
  bool _more = false;
  Object? _error;
  bool _loading = true;
  bool _started = false;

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
      final (page, campaigns) = await (
        api.rewardCardsPage(),
        widget.historyOnly
            ? Future.value(const <dynamic>[])
            : api.rewardCampaigns(),
      ).wait;
      var rewards = const <MemberReward>[];
      if (loyaltyRedemptionEnabled) {
        try {
          rewards = MemberReward.listFrom(
            (await api.memberRewards())['rewards'],
          );
        } catch (_) {
          // Cards still open on their own page without it.
        }
      }
      if (!mounted) return;
      setState(() {
        _rewards = rewards;
        _data = RewardsOverview(
          cards: RewardCard.listFrom(page['cards']),
          campaigns: [for (final c in campaigns) ?RewardCampaign.fromJson(c)],
        );
        _next = page['next']?.toString();
        _error = null;
        _loading = false;
      });
    } on ParallelWaitError catch (e) {
      final errors = e.errors as (AsyncError?, AsyncError?);
      _failed((errors.$1 ?? errors.$2)!.error);
    } catch (e) {
      _failed(e);
    }
  }

  /// History: the next page of past cards.
  Future<void> _loadMore() async {
    final next = _next;
    final data = _data;
    if (next == null || data == null || _more) return;
    setState(() => _more = true);
    try {
      final page = await AppScope.of(context).api.rewardCardsPage(cursor: next);
      if (!mounted) return;
      setState(() {
        _data = RewardsOverview(
          cards: [...data.cards, ...RewardCard.listFrom(page['cards'])],
          campaigns: data.campaigns,
        );
        _next = page['next']?.toString();
      });
    } catch (e) {
      if (mounted) {
        FFSnack.error(
          context,
          rewardsErrorMessage(FFLocaleScope.of(context), e),
        );
      }
    } finally {
      if (mounted) setState(() => _more = false);
    }
  }

  void _failed(Object e) {
    if (!mounted) return;
    setState(() {
      _error = e;
      _loading = false;
    });
  }

  Future<void> _open(String location) async {
    await context.push(location);
    // Joining, leaving or a processed visit may have changed the cards.
    if (mounted) await _load();
  }

  Widget _card(RewardCard c) => Padding(
    padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
    child: RewardStampCard(
      key: Key('reward-card-${c.enrolmentId}'),
      card: c,
      state: _data!.stateOf(c),
      onTap: () {
        final reward = rewardForCard(c, _rewards);
        _open(
          reward == null
              ? AppRoutes.memberRewardCard(c.enrolmentId)
              : AppRoutes.memberRewardItem(reward.id),
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.tr(widget.historyOnly ? 'rewards.history' : 'rewards.title'),
        ),
      ),
      body: RewardsPageBody(
        loading: _loading,
        error: _error,
        hasContent: data != null,
        onRefresh: _load,
        children: (context) => widget.historyOnly
            ? _history(context, data!)
            : _home(context, data!),
      ),
    );
  }

  List<Widget> _history(BuildContext context, RewardsOverview data) => [
    if (data.past.isEmpty)
      FFEmptyState(
        key: const Key('rewards-history-empty'),
        icon: Icons.history,
        title: context.tr('rewards.history.empty'),
        body: context.tr('rewards.history.emptyBody'),
      ),
    for (final c in data.past) _card(c),
    if (_next != null)
      FFButton(
        key: const Key('rewards-history-more'),
        label: context.tr('rewards.more'),
        variant: FFButtonVariant.secondary,
        loading: _more,
        onPressed: _more ? null : _loadMore,
      ),
  ];

  List<Widget> _home(BuildContext context, RewardsOverview data) {
    final now = widget.now ?? DateTime.now();
    final lines = [
      for (final (key, n) in [
        ('active', data.active.length),
        ('completed', data.completed.length),
        ('ready', data.readyCount),
        ('expiring', data.expiringSoon(now)),
      ])
        if (n > 0) rewardCount(context, 'rewards.summary.$key', n),
    ];
    return [
      if (lines.isNotEmpty)
        FFCard(
          key: const Key('rewards-summary'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final l in lines)
                Text(l, style: Theme.of(context).textTheme.titleSmall),
            ],
          ),
        ),
      if (data.cards.isEmpty && data.discover.isEmpty)
        FFEmptyState(
          key: const Key('rewards-empty'),
          icon: Icons.card_giftcard,
          title: context.tr('rewards.empty.title'),
          body: context.tr('rewards.empty.body'),
        ),
      for (final (key, cards) in [
        ('ready', data.ready),
        ('active', data.active),
        ('completed', data.completed),
      ])
        if (cards.isNotEmpty) ...[
          FFSectionTitle(context.tr('rewards.section.$key')),
          for (final c in cards) _card(c),
        ],
      if (data.discover.isNotEmpty) ...[
        FFSectionTitle(context.tr('rewards.section.discover')),
        for (final c in data.discover)
          RewardCampaignCard(
            key: Key('reward-campaign-${c.id}'),
            campaign: c,
            onTap: () => _open(AppRoutes.memberRewardCampaign(c.id)),
          ),
      ],
      const SizedBox(height: FFTokens.spacingMd),
      FFActionTile(
        key: const Key('rewards-history'),
        icon: Icons.history,
        title: context.tr('rewards.history'),
        subtitle: context.tr('rewards.history.hint'),
        onTap: () => _open(AppRoutes.memberRewardsHistory),
      ),
      if (loyaltyRedemptionEnabled)
        FFActionTile(
          key: const Key('rewards-cases'),
          icon: Icons.support_agent_outlined,
          title: context.tr('rewards.cases.title'),
          subtitle: context.tr('rewards.cases.hint'),
          onTap: () => _open(AppRoutes.memberRewardCases),
        ),
      if (data.cards.isNotEmpty)
        FFActionTile(
          key: const Key('rewards-missing'),
          icon: Icons.fact_check_outlined,
          title: context.tr('rewards.missing'),
          subtitle: context.tr('rewards.missing.hint'),
          onTap: () => _open(AppRoutes.memberRewardVisits),
        ),
      FFActionTile(
        key: const Key('rewards-help'),
        icon: Icons.help_outline,
        title: context.tr('member.help'),
        subtitle: context.tr('rewards.help.hint'),
        // The same support line as the Profile page.
        onTap: () => launchUrl(
          Uri.parse('https://wa.me/255786670499'),
          mode: LaunchMode.externalApplication,
        ),
      ),
    ];
  }
}
