import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/api_client.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/redemption.dart';
import '../../../shared/rewards/rewards.dart';
import '../../../shared/shop_checkout.dart' show newCheckoutKey;
import 'reward_widgets.dart';

/// M6C.4: report a problem with one redemption (M6b member dispute): a
/// structured reason and an explanation, nothing uploaded. Within 30 days it
/// is a standard report; later FitFlex reviews it as an exception. What the
/// member typed stays on screen if sending fails, and a retry reuses the same
/// key so it can never be filed twice.
class MemberRewardProblemPage extends StatefulWidget {
  const MemberRewardProblemPage({
    super.key,
    required this.rewardId,
    required this.reference,
    this.now,
  });

  final String rewardId;
  final String reference;
  final DateTime? now;

  @override
  State<MemberRewardProblemPage> createState() =>
      _MemberRewardProblemPageState();
}

class _MemberRewardProblemPageState extends State<MemberRewardProblemPage> {
  final _text = TextEditingController();
  MemberReward? _reward;
  Object? _loadError;
  bool _loading = true;
  bool _started = false;
  String? _reason;
  bool _sending = false;
  String? _key;
  String? _sentWith;
  String? _fieldError;
  Object? _sendError;
  RewardCase? _case;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final out = await AppScope.of(context).api.memberReward(widget.rewardId);
      if (!mounted) return;
      setState(() {
        _reward = MemberReward.fromJson(out['reward']);
        _loadError = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e;
        _loading = false;
      });
    }
  }

  RewardRedemptionEntry? get _entry => _reward?.history
      .where((h) => h.reference == widget.reference)
      .firstOrNull;

  Future<void> _send() async {
    if (_sending) return;
    final text = _text.text.trim();
    if (_reason == null) {
      setState(() => _fieldError = context.tr('rewards.problem.pickReason'));
      return;
    }
    if (text.length < 3) {
      setState(() => _fieldError = context.tr('rewards.problem.tooShort'));
      return;
    }
    // The same words and reason again reuse the key: a lost answer is safe.
    final fingerprint = '$_reason|$text';
    if (_key == null || _sentWith != fingerprint) {
      _key = newCheckoutKey();
      _sentWith = fingerprint;
    }
    setState(() {
      _sending = true;
      _fieldError = null;
      _sendError = null;
    });
    try {
      final out = await AppScope.of(context).api.reportRewardProblem(
        widget.reference,
        reason: _reason!,
        explanation: text,
        idempotencyKey: _key!,
      );
      if (!mounted) return;
      setState(() => _case = RewardCase.fromJson(out['case']));
    } catch (e) {
      if (!mounted) return;
      setState(() => _sendError = e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('rewards.problem.title'))),
    body: RewardsPageBody(
      loading: _loading,
      error: _loadError,
      hasContent: _reward != null,
      onRefresh: _load,
      children: (context) =>
          _case != null ? _acknowledged(context, _case!) : _form(context),
    ),
  );

  List<Widget> _form(BuildContext context) {
    final r = _reward!;
    final lang = FFLocaleScope.of(context).locale.languageCode;
    final theme = Theme.of(context);
    final at = _entry?.confirmedAt;
    final now = widget.now ?? DateTime.now();
    final late = at != null && now.difference(at) > rewardDisputeWindow;
    final code = _sendError is ApiException
        ? (_sendError as ApiException).code
        : null;
    return [
      FFCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RewardFact(
              label: context.tr('rewards.item.reward'),
              value: r.rewardName.of(lang),
            ),
            RewardFact(label: context.tr('rewards.item.gym'), value: r.gymName),
            RewardFact(
              label: context.tr('rewards.item.reference'),
              value: widget.reference,
            ),
            if (at != null)
              RewardFact(
                label: context.tr('rewards.item.redeemedAt'),
                value: '${rewardDate(at, lang)} · ${rewardTime(at, lang)} EAT',
              ),
          ],
        ),
      ),
      const SizedBox(height: FFTokens.spacingSm),
      FFAlert(
        key: Key(late ? 'reward-problem-late' : 'reward-problem-window'),
        tone: late ? FFAlertTone.warning : FFAlertTone.info,
        message: context.tr(
          late ? 'rewards.problem.late' : 'rewards.problem.window',
        ),
      ),
      FFSectionTitle(context.tr('rewards.problem.reason')),
      for (final reason in rewardProblemReasons)
        Padding(
          padding: const EdgeInsets.only(bottom: FFTokens.spacingXs),
          child: FFChoiceTile(
            key: Key('reward-problem-reason-$reason'),
            title: context.tr('rewards.problem.reason.$reason'),
            selected: _reason == reason,
            onSelected: _sending
                ? () {}
                : () => setState(() {
                    _reason = reason;
                    _fieldError = null;
                  }),
          ),
        ),
      const SizedBox(height: FFTokens.spacingSm),
      FFTextField(
        key: const Key('reward-problem-text'),
        controller: _text,
        label: context.tr('rewards.problem.explain'),
        hint: context.tr('rewards.problem.explainHint'),
        maxLines: 5,
        minLines: 3,
        maxLength: 2000,
        enabled: !_sending,
      ),
      Text(
        context.tr('rewards.problem.noUploads'),
        style: theme.textTheme.bodySmall,
      ),
      if (_fieldError != null) ...[
        const SizedBox(height: FFTokens.spacingSm),
        FFAlert(
          key: const Key('reward-problem-field-error'),
          tone: FFAlertTone.error,
          message: _fieldError!,
        ),
      ],
      if (_sendError != null) ...[
        const SizedBox(height: FFTokens.spacingSm),
        FFAlert(
          key: const Key('reward-problem-send-error'),
          tone: FFAlertTone.error,
          message: rewardCaseErrorMessage(
            FFLocaleScope.of(context),
            _sendError!,
          ),
        ),
        if (code == 'duplicate_submission' || code == 'already_decided')
          FFButton(
            key: const Key('reward-problem-see-cases'),
            label: context.tr('rewards.cases.title'),
            variant: FFButtonVariant.ghost,
            onPressed: () => context.push(AppRoutes.memberRewardCases),
          ),
      ],
      const SizedBox(height: FFTokens.spacingMd),
      FFButton(
        key: const Key('reward-problem-send'),
        label: context.tr('rewards.problem.send'),
        fullWidth: true,
        loading: _sending,
        onPressed: _sending ? null : _send,
      ),
    ];
  }

  List<Widget> _acknowledged(BuildContext context, RewardCase c) => [
    Semantics(
      liveRegion: true,
      child: FFEmptyState(
        key: const Key('reward-problem-sent'),
        icon: Icons.mark_email_read_outlined,
        title: context.tr('rewards.problem.sent.title'),
        body: context.tr(
          c.late ? 'rewards.problem.sent.late' : 'rewards.problem.sent.body',
        ),
      ),
    ),
    FFCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RewardFact(
            label: context.tr('rewards.cases.caseNumber'),
            value: rewardCaseNumber(c.id),
            valueKey: const Key('reward-problem-case-number'),
          ),
          RewardFact(
            label: context.tr('rewards.item.reference'),
            value: c.reference,
          ),
        ],
      ),
    ),
    const SizedBox(height: FFTokens.spacingSm),
    Text(context.tr('rewards.problem.sent.nothingYet')),
    const SizedBox(height: FFTokens.spacingMd),
    FFButton(
      key: const Key('reward-problem-open-case'),
      label: context.tr('rewards.cases.open'),
      fullWidth: true,
      onPressed: () =>
          context.pushReplacement(AppRoutes.memberRewardCase(c.id)),
    ),
  ];
}
