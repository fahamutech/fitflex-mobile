import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/api_client.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/rewards.dart';
import '../../../shared/shop_checkout.dart' show newCheckoutKey;
import 'reward_situation.dart';
import 'reward_widgets.dart';

/// One campaign: the reward, how it works in plain words, the terms, and
/// joining. Terms are accepted by the member's own tick, never for them.
class MemberRewardCampaignPage extends StatefulWidget {
  const MemberRewardCampaignPage({super.key, required this.campaignId});

  final String campaignId;

  @override
  State<MemberRewardCampaignPage> createState() =>
      _MemberRewardCampaignPageState();
}

class _MemberRewardCampaignPageState extends State<MemberRewardCampaignPage> {
  RewardCampaign? _campaign;
  List<RewardCard> _cards = const [];
  Object? _error;
  bool _loading = true;
  bool _started = false;
  bool _accepted = false;
  bool _joining = false;

  /// The terms were replaced while the member was reading.
  bool _termsChanged = false;
  Object? _joinError;

  /// One key per set of terms: a retry after a lost answer is the same
  /// request, and new terms are a new one.
  String? _key;
  String? _keyTerms;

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
      final out = await api.rewardCampaign(widget.campaignId);
      if (!mounted) return;
      final next = RewardCampaign.fromJson(out['campaign']);
      setState(() {
        // Acceptance belongs to the exact terms that were on screen.
        if (_campaign != null && next?.terms.id != _campaign!.terms.id) {
          _accepted = false;
          _termsChanged = true;
        }
        _campaign = next;
        _cards = RewardCard.listFrom(out['cards']);
        _error = next == null
            ? ApiException(404, const {'error': 'campaign_not_found'})
            : null;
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

  Future<void> _join() async {
    final c = _campaign;
    if (c == null || _joining || !_accepted) return;
    if (_keyTerms != c.terms.id) {
      _key = newCheckoutKey();
      _keyTerms = c.terms.id;
    }
    setState(() {
      _joining = true;
      _joinError = null;
      _termsChanged = false;
    });
    try {
      final out = await AppScope.of(context).api.joinRewardCampaign(
        c.id,
        termsId: c.terms.id,
        consentVersion: rewardsConsentVersion,
        idempotencyKey: _key!,
      );
      if (!mounted) return;
      final card = RewardCard.fromJson(out['enrolment']);
      FFSnack.success(context, context.tr('rewards.joined'));
      if (card == null) return _load();
      context.pushReplacement(AppRoutes.memberRewardCard(card.enrolmentId));
    } catch (e) {
      if (!mounted) return;
      final changed = e is ApiException && e.code == 'terms_changed';
      setState(() {
        _joinError = changed ? null : e;
        if (changed) {
          _accepted = false;
          _termsChanged = true;
        }
      });
      // A refusal means something moved on: show the page as it is now.
      if (e is ApiException && e.status == 409) await _load();
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('rewards.campaign.title'))),
    body: RewardsPageBody(
      loading: _loading,
      error: _error,
      hasContent: _campaign != null,
      onRefresh: _load,
      children: _content,
    ),
  );

  List<Widget> _content(BuildContext context) {
    final c = _campaign!;
    final t = c.terms;
    final theme = Theme.of(context);
    final description = rewardText(context, t.rewardDescription);
    final about = rewardText(context, t.description);
    final card = _cards.where((x) => x.isActive).firstOrNull;
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RewardPicture(url: t.rewardImageUrl, gymImage: c.gymImage, size: 88),
          const SizedBox(width: FFTokens.spacingMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    rewardText(context, t.rewardName),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  context
                      .tr('rewards.campaign.from')
                      .replaceFirst('{gym}', c.gymName),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: FFTokens.spacingXs),
                FFBadge(
                  key: const Key('reward-eligibility'),
                  label: context.tr(rewardEligibilityKey(c.eligibility)),
                  tone: c.canJoin || c.eligibility == 'already_enrolled'
                      ? FFBadgeTone.brand
                      : FFBadgeTone.gray,
                  wrap: true,
                ),
              ],
            ),
          ),
        ],
      ),
      if (c.situation != null) ...[
        const SizedBox(height: FFTokens.spacingMd),
        RewardSituationCard(
          situation: c.situation!,
          joined: card != null,
          remaining: card?.remaining,
          completed: card?.completed ?? false,
        ),
      ],
      if (description.isNotEmpty) ...[
        const SizedBox(height: FFTokens.spacingMd),
        Text(description, style: theme.textTheme.bodyLarge),
      ],
      FFSectionTitle(context.tr('rewards.campaign.how')),
      Text(rewardText(context, t.name), style: theme.textTheme.titleSmall),
      if (about.isNotEmpty) Text(about, style: theme.textTheme.bodyMedium),
      const SizedBox(height: FFTokens.spacingSm),
      for (final rule in [
        if (c.endsAt != null)
          context
              .tr('rewards.rule.visits')
              .replaceFirst('{n}', '${t.stampsRequired}')
              .replaceFirst('{gym}', c.gymName)
              .replaceFirst('{date}', rewardEndDay(context, c.endsAt!)),
        context.tr('rewards.rule.after'),
        context.tr('rewards.rule.scan'),
        if (t.gymMembersOnly) context.tr('rewards.rule.direct'),
        if (t.passVisitors && t.gymMembers) context.tr('rewards.rule.both'),
        if (t.passVisitors && !t.gymMembers) context.tr('rewards.rule.pass'),
        if (t.passVisitors)
          context
              .tr(
                t.passVisitsRequired == 1
                    ? 'rewards.rule.passJoin.one'
                    : 'rewards.rule.passJoin.many',
              )
              .replaceFirst('{n}', '${t.passVisitsRequired}')
              .replaceFirst('{days}', '${t.passWindowDays}')
              .replaceFirst('{gym}', c.gymName),
        if (t.welcomeCredits > 0)
          context
              .tr('rewards.rule.welcome')
              .replaceFirst('{n}', '${t.welcomeCredits}'),
        context
            .tr('rewards.rule.daily')
            .replaceFirst('{n}', '${t.maxStampsPerDay}'),
        context
            .tr('rewards.rule.validity')
            .replaceFirst('{n}', '${t.rewardValidityDays}'),
        context.tr('rewards.rule.once'),
      ])
        _Bullet(rule),
      if (_termsChanged)
        Padding(
          padding: const EdgeInsets.only(top: FFTokens.spacingMd),
          child: Semantics(
            liveRegion: true,
            child: FFAlert(
              key: const Key('reward-terms-changed'),
              tone: FFAlertTone.warning,
              message: context.tr('rewards.termsChanged'),
            ),
          ),
        ),
      FFSectionTitle(context.tr('rewards.terms')),
      Text(
        rewardText(context, t.terms),
        key: const Key('reward-terms'),
        style: theme.textTheme.bodyMedium,
      ),
      FFSectionTitle(context.tr('rewards.privacy.title')),
      Text(
        context.tr('rewards.privacy.body'),
        style: theme.textTheme.bodyMedium,
      ),
      const SizedBox(height: FFTokens.spacingMd),
      if (_joinError != null)
        Padding(
          padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
          child: Semantics(
            liveRegion: true,
            child: FFAlert(
              key: const Key('reward-join-error'),
              tone: FFAlertTone.error,
              message: rewardsErrorMessage(
                FFLocaleScope.of(context),
                _joinError!,
              ),
            ),
          ),
        ),
      // M7-5F: a campaign closed to new members never offers joining, whatever
      // an older answer said; the server refuses it too.
      if (c.canJoin && !c.enrolmentClosed) ...[
        CheckboxListTile(
          key: const Key('reward-accept'),
          contentPadding: EdgeInsets.zero,
          tileColor: Colors.transparent,
          // The theme's outline is too faint to find on the dark ground.
          side: BorderSide(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            width: 2,
          ),
          controlAffinity: ListTileControlAffinity.leading,
          value: _accepted,
          onChanged: _joining
              ? null
              : (v) => setState(() => _accepted = v ?? false),
          title: Text(context.tr('rewards.accept')),
        ),
        const SizedBox(height: FFTokens.spacingSm),
        FFButton(
          key: const Key('reward-join'),
          label: context.tr('rewards.join'),
          fullWidth: true,
          loading: _joining,
          onPressed: _accepted && !_joining ? _join : null,
        ),
      ] else if (c.eligibility == 'eligible' && !c.enrolmentClosed)
        // Consent wording this build does not have.
        FFAlert(
          key: const Key('reward-update-app'),
          tone: FFAlertTone.warning,
          message: context.tr('rewards.updateApp'),
        )
      else if (card != null)
        FFButton(
          key: const Key('reward-view-card'),
          label: context.tr('rewards.viewCard'),
          fullWidth: true,
          onPressed: () =>
              context.push(AppRoutes.memberRewardCard(card.enrolmentId)),
        )
      else if (c.eligibility == 'membership_required' ||
          c.eligibility == 'membership_expired')
        FFButton(
          key: const Key('reward-see-gym'),
          label: context.tr('rewards.seeGym'),
          fullWidth: true,
          variant: FFButtonVariant.secondary,
          onPressed: () => context.go('${AppRoutes.memberGyms}/${c.gymId}'),
        ),
    ];
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: FFTokens.spacingXs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.only(top: 2, right: FFTokens.spacingSm),
            child: Icon(
              Icons.check_circle_outline,
              size: 18,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );
}
