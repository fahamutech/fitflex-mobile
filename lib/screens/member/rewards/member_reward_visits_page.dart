import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/formatters.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/rewards.dart';
import 'reward_widgets.dart';

/// Missing stamp: my recorded visits, what each did, and asking FitFlex to
/// check one. Nothing here can add a visit or a stamp.
class MemberRewardVisitsPage extends StatefulWidget {
  const MemberRewardVisitsPage({super.key});

  @override
  State<MemberRewardVisitsPage> createState() => _MemberRewardVisitsPageState();
}

class _MemberRewardVisitsPageState extends State<MemberRewardVisitsPage> {
  List<RewardVisit>? _visits;
  String? _next;
  bool _more = false;
  Object? _error;
  bool _loading = true;
  bool _started = false;
  final _asking = <String>{};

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
      final page = _parse(await api.rewardVisitsPage());
      if (!mounted) return;
      setState(() {
        _visits = page.items;
        _next = page.next;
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

  RewardPage<RewardVisit> _parse(Map<String, dynamic> out) => RewardPage([
    for (final v in (out['visits'] as List?) ?? const [])
      if (v is Map) RewardVisit.fromJson(Map<String, dynamic>.from(v)),
  ], out['next']?.toString());

  Future<void> _loadMore() async {
    final next = _next;
    if (next == null || _more) return;
    setState(() => _more = true);
    try {
      final page = _parse(
        await AppScope.of(context).api.rewardVisitsPage(cursor: next),
      );
      if (!mounted) return;
      setState(() {
        _visits = [..._visits!, ...page.items];
        _next = page.next;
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

  Future<void> _ask(RewardVisit v) async {
    if (!_asking.add(v.checkinId)) return;
    setState(() {});
    try {
      await AppScope.of(context).api.reportMissingStamp(v.checkinId);
      if (!mounted) return;
      FFSnack.success(context, context.tr('rewards.report.sent'));
    } catch (e) {
      if (!mounted) return;
      FFSnack.error(context, rewardsErrorMessage(FFLocaleScope.of(context), e));
    }
    if (!mounted) return;
    await _load();
    _asking.remove(v.checkinId);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('rewards.missing'))),
    body: RewardsPageBody(
      loading: _loading,
      error: _error,
      hasContent: _visits != null,
      onRefresh: _load,
      children: (context) => [
        Text(
          context.tr('rewards.visits.intro'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: FFTokens.spacingMd),
        if (_visits!.isEmpty)
          FFEmptyState(
            key: const Key('reward-visits-empty'),
            icon: Icons.event_available_outlined,
            title: context.tr('rewards.visits.empty'),
            body: context.tr('rewards.visits.emptyBody'),
          ),
        for (final v in _visits!) _visit(context, v),
        if (_next != null)
          FFButton(
            key: const Key('reward-visits-more'),
            label: context.tr('rewards.more'),
            variant: FFButtonVariant.secondary,
            loading: _more,
            onPressed: _more ? null : _loadMore,
          ),
      ],
    ),
  );

  Widget _visit(BuildContext context, RewardVisit v) {
    final theme = Theme.of(context);
    final lang = FFLocaleScope.of(context).locale.languageCode;
    return FFCard(
      key: Key('reward-visit-${v.checkinId}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            v.businessDate == null
                ? v.gymName
                : formatDate(v.businessDate, locale: lang),
            style: theme.textTheme.titleSmall,
          ),
          if (v.businessDate != null)
            Text(v.gymName, style: theme.textTheme.bodySmall),
          const SizedBox(height: FFTokens.spacingXs),
          FFBadge(
            label: context.tr(v.statusKey),
            tone: switch (v.status) {
              'stamped' => FFBadgeTone.success,
              'under_review' || 'pending' => FFBadgeTone.warning,
              _ => FFBadgeTone.gray,
            },
            dot: true,
            wrap: true,
          ),
          if (v.reasonKey case final key?) ...[
            const SizedBox(height: FFTokens.spacingXs),
            Text(context.tr(key), style: theme.textTheme.bodySmall),
          ],
          if (v.request case final r?) ...[
            const SizedBox(height: FFTokens.spacingXs),
            Text(
              context.tr(r.messageKey),
              key: Key('reward-request-${v.checkinId}'),
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (v.request?.reference ?? v.reference case final ref?) ...[
            const SizedBox(height: FFTokens.spacingXs),
            SelectableText(
              context.tr('rewards.report.reference').replaceFirst('{ref}', ref),
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (v.status == 'pending' && !v.canReport && v.request == null) ...[
            const SizedBox(height: FFTokens.spacingXs),
            Text(
              v.reportableFrom == null
                  ? context.tr('rewards.report.wait')
                  : context
                        .tr('rewards.report.waitUntil')
                        .replaceFirst(
                          '{time}',
                          rewardTime(
                            v.reportableFrom!,
                            FFLocaleScope.of(context).locale.languageCode,
                          ),
                        ),
              key: Key('reward-wait-${v.checkinId}'),
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (v.canReport) ...[
            const SizedBox(height: FFTokens.spacingSm),
            FFButton(
              key: Key('reward-report-${v.checkinId}'),
              label: context.tr('rewards.report'),
              variant: FFButtonVariant.secondary,
              maxLines: 2,
              loading: _asking.contains(v.checkinId),
              onPressed: _asking.contains(v.checkinId) ? null : () => _ask(v),
            ),
          ],
        ],
      ),
    );
  }
}
