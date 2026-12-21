import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/api_client.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_redemption.dart';
import '../../../shared/rewards/redemption.dart';
import '../../../shared/rewards/rewards.dart';
import '../../../shared/shop_checkout.dart' show newCheckoutKey;
import 'partner_rewards_widgets.dart';

String _statusKey(RewardCase c) => c.resolved
    ? (c.restored
          ? 'prewards.case.outcome.reward_restored'
          : 'prewards.case.status.resolved')
    : 'prewards.case.status.${c.status}';

FFBadgeTone _tone(RewardCase c) {
  if (c.resolved) return c.restored ? FFBadgeTone.success : FFBadgeTone.gray;
  if (c.status == 'information_needed') return FFBadgeTone.warning;
  return FFBadgeTone.brand;
}

String _caseErrorKey(Object e) {
  final code = e is ApiException ? e.code : null;
  const own = {
    'information_not_requested',
    'appeal_exists',
    'appeal_window_closed',
    'appeal_not_allowed',
    'case_open',
    'already_corrected',
    'case_not_found',
    'duplicate_submission',
    'validation_failed',
  };
  if (code != null && own.contains(code)) return 'rewards.caseError.$code';
  final k = partnerErrorKey(e);
  return k == 'prewards.error.unavailable'
      ? 'prewards.error.casesUnavailable'
      : k;
}

/// M6D.8: this gym's reward cases (its correction requests, and cases where
/// FitFlex asked it for information). With [requestsOnly], only the ones
/// this gym asked for. Partner-safe: the server never sends the member's own
/// submissions or FitFlex's internal notes.
class PartnerRewardCasesPage extends StatefulWidget {
  const PartnerRewardCasesPage({
    super.key,
    required this.gymId,
    this.requestsOnly = false,
  });

  final String gymId;
  final bool requestsOnly;

  @override
  State<PartnerRewardCasesPage> createState() => _PartnerRewardCasesPageState();
}

class _PartnerRewardCasesPageState extends State<PartnerRewardCasesPage> {
  List<RewardCase> _cases = const [];
  bool _loading = true;
  Object? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final out = await AppScope.of(
        context,
      ).api.partnerRewardCases(widget.gymId);
      if (!mounted) return;
      var cases = RewardCase.listFrom(out['cases']);
      if (widget.requestsOnly) {
        cases = cases
            .where(
              (c) => c.submissions.any((s) => s.kind == 'correction_request'),
            )
            .toList();
      }
      setState(() {
        _cases = cases;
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
  Widget build(BuildContext context) {
    final lang = FFLocaleScope.of(context).locale.languageCode;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.tr(
            widget.requestsOnly
                ? 'prewards.hub.requests'
                : 'prewards.hub.cases',
          ),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(FFTokens.spacingLg),
            children: [
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(FFTokens.spacingXl),
                  child: Center(child: FFSpinner(size: 32)),
                )
              else if (_error != null)
                FFEmptyState(
                  key: const Key('prewards-cases-error'),
                  icon: Icons.wifi_off,
                  title: context.tr(_caseErrorKey(_error!)),
                  action: FFButton(
                    label: context.tr('prewards.retry'),
                    onPressed: _load,
                  ),
                )
              else if (_cases.isEmpty)
                FFEmptyState(
                  key: const Key('prewards-cases-empty'),
                  icon: Icons.gavel_outlined,
                  title: context.tr(
                    widget.requestsOnly
                        ? 'prewards.cases.requestsEmpty'
                        : 'prewards.cases.empty',
                  ),
                )
              else
                for (final c in _cases) ...[
                  FFActionTile(
                    key: Key('prewards-case-${c.id}'),
                    icon: c.isAppeal ? Icons.gavel : Icons.gavel_outlined,
                    title:
                        '${context.tr(c.isAppeal ? 'prewards.case.kind.appeal' : 'prewards.case.kind.standard')} · ${c.reference}',
                    subtitleWidget: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          [
                            c.rewardNameIn(lang),
                            c.memberName,
                          ].where((x) => x.isNotEmpty).join(' · '),
                        ),
                        const SizedBox(height: FFTokens.spacingXs),
                        PartnerStatusBadge(
                          label: context.tr(_statusKey(c)),
                          tone: _tone(c),
                        ),
                      ],
                    ),
                    onTap: () async {
                      await context.push(
                        AppRoutes.partnerRewardCase(widget.gymId, c.id),
                      );
                      if (mounted) _load();
                    },
                  ),
                  const SizedBox(height: FFTokens.spacingSm),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One case: status, timeline, FitFlex's question and the reply, the
/// outcome, and the appeal (once, within the window, decided by someone
/// else).
class PartnerRewardCasePage extends StatefulWidget {
  const PartnerRewardCasePage({
    super.key,
    required this.gymId,
    required this.caseId,
  });

  final String gymId;
  final String caseId;

  @override
  State<PartnerRewardCasePage> createState() => _PartnerRewardCasePageState();
}

class _PartnerRewardCasePageState extends State<PartnerRewardCasePage> {
  RewardCase? _case;
  bool _loading = true;
  Object? _error;
  bool _started = false;
  final _reply = TextEditingController();
  final _appeal = TextEditingController();
  bool _appealOpen = false;
  bool _sending = false;
  String? _key;
  String? _keyFor;
  String? _sendError;
  String? _notice;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  @override
  void dispose() {
    _reply.dispose();
    _appeal.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final out = await AppScope.of(
        context,
      ).api.partnerRewardCase(widget.gymId, widget.caseId);
      if (!mounted) return;
      setState(() {
        _case = RewardCase.fromJson(out['case']);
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

  String _keyOf(String what) {
    if (_key == null || _keyFor != what) {
      _key = newCheckoutKey().replaceFirst('chk_', 'pcs_');
      _keyFor = what;
    }
    return _key!;
  }

  Future<void> _sendReply() async {
    final text = _reply.text.trim();
    if (text.length < 3) {
      setState(() => _sendError = context.tr('prewards.corr.explainShort'));
      return;
    }
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      final out = await AppScope.of(context).api.partnerAnswerRewardCase(
        widget.gymId,
        widget.caseId,
        explanation: text,
        idempotencyKey: _keyOf('reply|$text'),
      );
      if (!mounted) return;
      setState(() {
        _case = RewardCase.fromJson(out['case']) ?? _case;
        _reply.clear();
        _key = null;
        _notice = context.tr('prewards.case.replied');
        _sending = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sendError = context.tr(_caseErrorKey(e));
        _sending = false;
      });
    }
  }

  Future<void> _sendAppeal() async {
    final text = _appeal.text.trim();
    if (text.length < 10) {
      setState(() => _sendError = context.tr('prewards.case.appealShort'));
      return;
    }
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      final out = await AppScope.of(context).api.partnerAppealRewardCase(
        widget.gymId,
        widget.caseId,
        explanation: text,
        idempotencyKey: _keyOf('appeal|$text'),
      );
      if (!mounted) return;
      final appeal = RewardCase.fromJson(out['case']);
      setState(() {
        _appeal.clear();
        _appealOpen = false;
        _key = null;
        _notice = context.tr('prewards.case.appealSent');
        _sending = false;
      });
      if (appeal != null) {
        await context.push(
          AppRoutes.partnerRewardCase(widget.gymId, appeal.id),
        );
        if (mounted) _load();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sendError = context.tr(_caseErrorKey(e));
        _sending = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        context.tr('prewards.case.title').replaceFirst('{id}', widget.caseId),
      ),
    ),
    body: SafeArea(child: _body(context)),
  );

  Widget _body(BuildContext context) {
    if (_loading) return const Center(child: FFSpinner(size: 32));
    final c = _case;
    if (_error != null || c == null) {
      return Center(
        child: FFEmptyState(
          key: const Key('prewards-case-error'),
          icon: Icons.wifi_off,
          title: context.tr(
            _error == null ? 'prewards.error.generic' : _caseErrorKey(_error!),
          ),
          action: FFButton(
            label: context.tr('prewards.retry'),
            onPressed: _load,
          ),
        ),
      );
    }
    final lang = FFLocaleScope.of(context).locale.languageCode;
    final theme = Theme.of(context);
    final events = <(String, DateTime)>[
      if (c.openedAt != null) ('opened', c.openedAt!),
      for (final s in c.submissions)
        if (s.at != null) (s.kind, s.at!),
      if (c.infoRequestedAt != null)
        ('information_requested', c.infoRequestedAt!),
      if (c.decidedAt != null) ('decided', c.decidedAt!),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    return ListView(
      padding: const EdgeInsets.all(FFTokens.spacingLg),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FFCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        context.tr(
                          c.isAppeal
                              ? 'prewards.case.kind.appeal'
                              : 'prewards.case.kind.standard',
                        ),
                        style: theme.textTheme.labelMedium,
                      ),
                      Text(c.reference, style: theme.textTheme.titleLarge),
                      const SizedBox(height: FFTokens.spacingXs),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: PartnerStatusBadge(
                          key: const Key('prewards-case-status'),
                          label: context.tr(_statusKey(c)),
                          tone: _tone(c),
                        ),
                      ),
                      const SizedBox(height: FFTokens.spacingSm),
                      if (c.rewardNameIn(lang).isNotEmpty)
                        PartnerFact(
                          label: context.tr('rewards.item.reward'),
                          value: c.rewardNameIn(lang),
                        ),
                      if (c.memberName.isNotEmpty)
                        PartnerFact(
                          label: context.tr('prewards.valid.member'),
                          value: c.memberName,
                        ),
                      if (c.redeemedAt != null)
                        PartnerFact(
                          label: context.tr('prewards.success.when'),
                          value:
                              '${rewardDate(c.redeemedAt!, lang)} · ${rewardTime(c.redeemedAt!, lang)}',
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: FFTokens.spacingMd),
                if (_notice != null) ...[
                  Semantics(
                    liveRegion: true,
                    child: FFAlert(
                      key: const Key('prewards-case-notice'),
                      tone: FFAlertTone.success,
                      message: _notice!,
                    ),
                  ),
                  const SizedBox(height: FFTokens.spacingMd),
                ],
                if (!c.resolved)
                  FFAlert(message: context.tr('prewards.case.noReverse')),
                if (c.resolved) ...[
                  FFAlert(
                    key: const Key('prewards-case-outcome'),
                    tone: c.restored ? FFAlertTone.success : FFAlertTone.info,
                    message: context.tr(
                      c.restored
                          ? 'prewards.case.outcome.reward_restored'
                          : 'prewards.case.outcome.redemption_stands',
                    ),
                  ),
                  if (c.message != null && c.message!.isNotEmpty) ...[
                    const SizedBox(height: FFTokens.spacingSm),
                    PartnerFact(
                      label: context.tr('prewards.case.message'),
                      value: c.message!,
                    ),
                  ],
                ],
                if (c.infoRequested && !c.resolved) ..._infoBox(context, c),
                if (c.resolved && c.appealAllowed) ..._appealBox(context, c),
                if (c.appealCaseIds.isNotEmpty) ...[
                  const SizedBox(height: FFTokens.spacingSm),
                  for (final id in c.appealCaseIds)
                    TextButton.icon(
                      key: Key('prewards-open-appeal-$id'),
                      icon: const Icon(Icons.gavel),
                      label: Text(context.tr('prewards.case.openAppeal')),
                      onPressed: () => context.push(
                        AppRoutes.partnerRewardCase(widget.gymId, id),
                      ),
                    ),
                ],
                const SizedBox(height: FFTokens.spacingLg),
                Text(
                  context.tr('prewards.case.timeline'),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: FFTokens.spacingSm),
                for (final (kind, at) in events)
                  Semantics(
                    container: true,
                    child: ListTile(
                      key: Key('prewards-event-$kind'),
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.circle, size: 10),
                      title: Text(context.tr('prewards.case.event.$kind')),
                      subtitle: Text(
                        '${rewardDate(at, lang)} · ${rewardTime(at, lang)}',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _infoBox(BuildContext context, RewardCase c) => [
    const SizedBox(height: FFTokens.spacingMd),
    FFCard(
      key: const Key('prewards-case-ask'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('prewards.case.ask'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (c.infoMessage != null) ...[
            const SizedBox(height: FFTokens.spacingXs),
            Text(c.infoMessage!),
          ],
          const SizedBox(height: FFTokens.spacingSm),
          Semantics(
            container: true,
            child: FFTextField(
              key: const Key('prewards-case-reply'),
              controller: _reply,
              label: context.tr('prewards.case.reply'),
              maxLines: 5,
              minLines: 3,
              maxLength: 2000,
            ),
          ),
          if (_sendError != null) ...[
            FFAlert(tone: FFAlertTone.error, message: _sendError!),
            const SizedBox(height: FFTokens.spacingSm),
          ],
          FFButton(
            key: const Key('prewards-case-reply-send'),
            label: context.tr('prewards.case.replySend'),
            loading: _sending,
            onPressed: _sending ? null : _sendReply,
          ),
        ],
      ),
    ),
  ];

  List<Widget> _appealBox(BuildContext context, RewardCase c) {
    final lang = FFLocaleScope.of(context).locale.languageCode;
    return [
      const SizedBox(height: FFTokens.spacingMd),
      if (c.appealDeadline != null)
        Text(
          context
              .tr('prewards.case.appealUntil')
              .replaceFirst('{date}', rewardDate(c.appealDeadline!, lang)),
        ),
      const SizedBox(height: FFTokens.spacingSm),
      if (!_appealOpen)
        FFButton(
          key: const Key('prewards-case-appeal'),
          label: context.tr('prewards.case.appeal'),
          variant: FFButtonVariant.secondary,
          onPressed: () => setState(() => _appealOpen = true),
        )
      else ...[
        Semantics(
          container: true,
          child: FFTextField(
            key: const Key('prewards-case-appeal-text'),
            controller: _appeal,
            label: context.tr('prewards.case.appealWhy'),
            maxLines: 5,
            minLines: 3,
            maxLength: 2000,
          ),
        ),
        if (_sendError != null) ...[
          FFAlert(tone: FFAlertTone.error, message: _sendError!),
          const SizedBox(height: FFTokens.spacingSm),
        ],
        FFButton(
          key: const Key('prewards-case-appeal-send'),
          label: context.tr('prewards.case.appealSend'),
          loading: _sending,
          onPressed: _sending ? null : _sendAppeal,
        ),
      ],
    ];
  }
}
