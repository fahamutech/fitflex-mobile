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

/// M6C.4: My reward cases: every problem the member reported, and their
/// appeals, newest first. Only the member's own cases (the server decides).
class MemberRewardCasesPage extends StatefulWidget {
  const MemberRewardCasesPage({super.key});

  @override
  State<MemberRewardCasesPage> createState() => _MemberRewardCasesPageState();
}

class _MemberRewardCasesPageState extends State<MemberRewardCasesPage> {
  List<RewardCase>? _cases;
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
    if (!_loading) setState(() => _loading = true);
    try {
      final out = await AppScope.of(context).api.rewardCases();
      if (!mounted) return;
      setState(() {
        _cases = RewardCase.listFrom(out['cases']);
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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('rewards.cases.title'))),
    body: RewardsPageBody(
      loading: _loading,
      error: _error,
      hasContent: _cases != null,
      onRefresh: _load,
      children: (context) => [
        if (_cases!.isEmpty)
          FFEmptyState(
            key: const Key('reward-cases-empty'),
            icon: Icons.inbox_outlined,
            title: context.tr('rewards.cases.empty'),
            body: context.tr('rewards.cases.emptyBody'),
          ),
        for (final c in _cases!)
          Padding(
            padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
            child: RewardCaseTile(
              key: Key('reward-case-${c.id}'),
              c: c,
              onTap: () async {
                await context.push(AppRoutes.memberRewardCase(c.id));
                if (mounted) await _load();
              },
            ),
          ),
      ],
    ),
  );
}

/// One case in the list.
class RewardCaseTile extends StatelessWidget {
  const RewardCaseTile({super.key, required this.c, required this.onTap});
  final RewardCase c;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lang = FFLocaleScope.of(context).locale.languageCode;
    final theme = Theme.of(context);
    final status = rewardCaseStatusKey(c);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(FFTokens.radiusLg),
        child: FFCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      c.rewardNameIn(lang),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  FFBadge(
                    label: context.tr(status),
                    tone: rewardCaseTone(c),
                    wrap: true,
                  ),
                ],
              ),
              Text(c.gymName, style: theme.textTheme.bodyMedium),
              Text(
                [
                  context.tr(
                    c.isAppeal
                        ? 'rewards.cases.kind.appeal'
                        : 'rewards.cases.kind.report',
                  ),
                  c.reference,
                  if (c.openedAt != null) rewardDate(c.openedAt!, lang),
                ].join(' · '),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// M6C.4: one case: its status, a timeline, what the member sent, FitFlex's
/// request for more information (answered here), the decision in the
/// member's words, an appeal when one is allowed, and the restored reward.
class MemberRewardCasePage extends StatefulWidget {
  const MemberRewardCasePage({super.key, required this.caseId, this.now});

  final String caseId;
  final DateTime? now;

  @override
  State<MemberRewardCasePage> createState() => _MemberRewardCasePageState();
}

class _MemberRewardCasePageState extends State<MemberRewardCasePage> {
  RewardCase? _case;
  Object? _error;
  bool _loading = true;
  bool _started = false;

  final _answer = TextEditingController();
  final _appeal = TextEditingController();
  String? _answerKey, _answerSent, _appealKey, _appealSent;
  bool _sending = false;
  Object? _sendError;
  bool _appealOpen = false;
  String? _restoredRewardId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  @override
  void dispose() {
    _answer.dispose();
    _appeal.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final api = AppScope.of(context).api;
    if (!_loading) setState(() => _loading = true);
    try {
      final out = await api.rewardCase(widget.caseId);
      final c = RewardCase.fromJson(out['case']);
      String? restored;
      if (c != null && c.restored) {
        // The reward that was given back: the one whose history has this
        // reference.
        try {
          final list = MemberReward.listFrom(
            (await api.memberRewards())['rewards'],
          );
          restored = list
              .where((r) => r.history.any((h) => h.reference == c.reference))
              .firstOrNull
              ?.id;
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _case = c;
        _restoredRewardId = restored;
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

  Future<void> _sendAnswer() async {
    final text = _answer.text.trim();
    if (_sending) return;
    if (text.length < 3) {
      setState(() => _sendError = const _TooShort(3));
      return;
    }
    if (_answerKey == null || _answerSent != text) {
      _answerKey = newCheckoutKey();
      _answerSent = text;
    }
    await _submit(
      () => AppScope.of(context).api.answerRewardCase(
        widget.caseId,
        explanation: text,
        idempotencyKey: _answerKey!,
      ),
      clear: _answer,
    );
  }

  Future<void> _sendAppeal() async {
    final text = _appeal.text.trim();
    if (_sending) return;
    if (text.length < 10) {
      setState(() => _sendError = const _TooShort(10));
      return;
    }
    if (_appealKey == null || _appealSent != text) {
      _appealKey = newCheckoutKey();
      _appealSent = text;
    }
    final c = await _submit(
      () => AppScope.of(context).api.appealRewardCase(
        widget.caseId,
        explanation: text,
        idempotencyKey: _appealKey!,
      ),
      clear: _appeal,
    );
    // The appeal is its own case (or joins the one under way): open it.
    if (c != null && c.id != widget.caseId && mounted) {
      context.pushReplacement(AppRoutes.memberRewardCase(c.id));
    }
  }

  Future<RewardCase?> _submit(
    Future<Map<String, dynamic>> Function() call, {
    required TextEditingController clear,
  }) async {
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      final out = await call();
      final c = RewardCase.fromJson(out['case']);
      if (!mounted) return c;
      clear.clear();
      FFSnack.success(context, context.tr('rewards.cases.sent'));
      setState(() => _appealOpen = false);
      await _load();
      return c;
    } catch (e) {
      // What the member typed stays in the box.
      if (mounted) setState(() => _sendError = e);
      if (e is ApiException && e.status == 409) await _load();
      return null;
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('rewards.cases.one'))),
    body: RewardsPageBody(
      loading: _loading,
      error: _error,
      hasContent: _case != null,
      onRefresh: _load,
      children: _content,
    ),
  );

  String _errorText(BuildContext context, Object e) => e is _TooShort
      ? context.tr('rewards.cases.tooShort').replaceFirst('{n}', '${e.n}')
      : rewardCaseErrorMessage(FFLocaleScope.of(context), e);

  List<Widget> _content(BuildContext context) {
    final c = _case!;
    final lang = FFLocaleScope.of(context).locale.languageCode;
    final theme = Theme.of(context);
    return [
      FFCard(
        key: const Key('reward-case-summary'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    c.rewardNameIn(lang),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                FFBadge(
                  key: Key('reward-case-status-${c.status}'),
                  label: context.tr(rewardCaseStatusKey(c)),
                  tone: rewardCaseTone(c),
                  wrap: true,
                ),
              ],
            ),
            RewardFact(label: context.tr('rewards.item.gym'), value: c.gymName),
            RewardFact(
              label: context.tr('rewards.cases.caseNumber'),
              value: rewardCaseNumber(c.id),
            ),
            RewardFact(
              label: context.tr('rewards.item.reference'),
              value: c.reference,
            ),
            if (c.redeemedAt != null)
              RewardFact(
                label: context.tr('rewards.item.redeemedAt'),
                value:
                    '${rewardDate(c.redeemedAt!, lang)} · ${rewardTime(c.redeemedAt!, lang)} EAT',
              ),
            const SizedBox(height: FFTokens.spacingXs),
            Text(
              context.tr(rewardCaseExplainKey(c)),
              key: const Key('reward-case-explain'),
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
      if (c.late && !c.resolved) ...[
        const SizedBox(height: FFTokens.spacingSm),
        FFAlert(message: context.tr('rewards.cases.late')),
      ],
      // FitFlex asked the member for more.
      if (c.infoRequested && !c.resolved) ...[
        FFSectionTitle(context.tr('rewards.cases.info.title')),
        FFAlert(
          key: const Key('reward-case-info-request'),
          tone: FFAlertTone.warning,
          message: (c.infoMessage?.trim().isNotEmpty ?? false)
              ? c.infoMessage!.trim()
              : context.tr('rewards.cases.info.generic'),
        ),
        const SizedBox(height: FFTokens.spacingSm),
        FFTextField(
          key: const Key('reward-case-answer'),
          controller: _answer,
          label: context.tr('rewards.cases.info.answer'),
          maxLines: 5,
          minLines: 3,
          maxLength: 2000,
          enabled: !_sending,
        ),
        FFButton(
          key: const Key('reward-case-answer-send'),
          label: context.tr('rewards.cases.info.send'),
          fullWidth: true,
          loading: _sending,
          onPressed: _sending ? null : _sendAnswer,
        ),
      ],
      // The decision, in FitFlex's words to the member.
      if (c.resolved) ...[
        FFSectionTitle(context.tr('rewards.cases.decision')),
        FFAlert(
          key: Key('reward-case-outcome-${c.outcome}'),
          tone: c.restored ? FFAlertTone.success : FFAlertTone.info,
          message: context.tr(
            c.restored
                ? 'rewards.cases.outcome.restored'
                : 'rewards.cases.outcome.stands',
          ),
        ),
        if (c.message?.trim().isNotEmpty ?? false) ...[
          const SizedBox(height: FFTokens.spacingXs),
          Text(
            context.tr('rewards.cases.fromFitFlex'),
            style: theme.textTheme.labelMedium,
          ),
          Text(
            c.message!.trim(),
            key: const Key('reward-case-message'),
            style: theme.textTheme.bodyMedium,
          ),
        ],
        if (c.restored && _restoredRewardId != null) ...[
          const SizedBox(height: FFTokens.spacingSm),
          FFButton(
            key: const Key('reward-case-open-reward'),
            label: context.tr('rewards.cases.openReward'),
            fullWidth: true,
            onPressed: () =>
                context.push(AppRoutes.memberRewardItem(_restoredRewardId!)),
          ),
        ],
      ],
      // An appeal: allowed once, within 7 days (the server decides).
      if (c.resolved && !c.isAppeal) ...[
        FFSectionTitle(context.tr('rewards.cases.appeal.title')),
        if (c.appealAllowed) ...[
          Text(
            context
                .tr('rewards.cases.appeal.allowed')
                .replaceFirst(
                  '{date}',
                  c.appealDeadline == null
                      ? ''
                      : '${rewardDate(c.appealDeadline!, lang)} · ${rewardTime(c.appealDeadline!, lang)} EAT',
                ),
            key: const Key('reward-case-appeal-allowed'),
          ),
          const SizedBox(height: FFTokens.spacingSm),
          if (!_appealOpen)
            FFButton(
              key: const Key('reward-case-appeal-start'),
              label: context.tr('rewards.cases.appeal.start'),
              variant: FFButtonVariant.secondary,
              fullWidth: true,
              onPressed: () => setState(() => _appealOpen = true),
            )
          else ...[
            FFTextField(
              key: const Key('reward-case-appeal-text'),
              controller: _appeal,
              label: context.tr('rewards.cases.appeal.explain'),
              hint: context.tr('rewards.cases.appeal.hint'),
              maxLines: 5,
              minLines: 3,
              maxLength: 2000,
              enabled: !_sending,
            ),
            FFButton(
              key: const Key('reward-case-appeal-send'),
              label: context.tr('rewards.cases.appeal.send'),
              fullWidth: true,
              loading: _sending,
              onPressed: _sending ? null : _sendAppeal,
            ),
          ],
        ] else
          Text(
            context.tr(
              'rewards.cases.appeal.no.${c.appealReason ?? 'not_decided'}',
            ),
            key: const Key('reward-case-appeal-closed'),
            style: theme.textTheme.bodyMedium,
          ),
        for (final id in c.appealCaseIds)
          FFActionTile(
            key: Key('reward-case-appeal-$id'),
            icon: Icons.gavel_outlined,
            title: context.tr('rewards.cases.appeal.view'),
            onTap: () => context.push(AppRoutes.memberRewardCase(id)),
          ),
      ],
      if (_sendError != null) ...[
        const SizedBox(height: FFTokens.spacingSm),
        FFAlert(
          key: const Key('reward-case-send-error'),
          tone: FFAlertTone.error,
          message: _errorText(context, _sendError!),
        ),
      ],
      FFSectionTitle(context.tr('rewards.cases.timeline')),
      for (final e in rewardCaseTimeline(c))
        RewardTimelineLine(
          key: Key('reward-case-event-${e.kind}'),
          text: context.tr('rewards.cases.event.${e.kind}'),
          at: e.at,
        ),
      if (c.submissions.isNotEmpty) ...[
        FFSectionTitle(context.tr('rewards.cases.yours')),
        for (final s in c.submissions)
          FFCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    context.tr('rewards.cases.sub.${s.kind}'),
                    if (s.reason != null)
                      context.tr('rewards.problem.reason.${s.reason}'),
                    if (s.at != null) rewardDate(s.at!, lang),
                  ].join(' · '),
                  style: theme.textTheme.labelMedium,
                ),
                Text(s.explanation, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
      ],
    ];
  }
}

class _TooShort {
  const _TooShort(this.n);
  final int n;
}
