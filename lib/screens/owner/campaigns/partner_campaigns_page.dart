import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_campaigns.dart';
import 'campaign_widgets.dart';

/// M7-5A: the campaign dashboard for one gym. Role line, totals, what needs
/// attention, current campaigns and ended ones kept as records. What the
/// person may do comes from the server's settings answer.
class PartnerCampaignsPage extends StatefulWidget {
  const PartnerCampaignsPage({super.key, required this.gymId});
  final String gymId;

  @override
  State<PartnerCampaignsPage> createState() => _PartnerCampaignsPageState();
}

class _PartnerCampaignsPageState extends State<PartnerCampaignsPage> {
  Json? _settings;
  Json? _overview;
  Json? _notices;
  Object? _error;
  bool _loading = true;
  bool _started = false;
  bool _showEnded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    final scope = AppScope.of(context);
    // No request at all for someone without the permission (D-R119).
    if (!canManageCampaigns(scope.auth.user)) {
      setState(() => _loading = false);
      return;
    }
    final api = scope.api;
    if (_overview == null) setState(() => _loading = true);
    try {
      final settings = await api.campaignSettings(widget.gymId);
      Json? overview;
      Json? notices;
      if (jmap(settings['enablement'])['enabled'] == true) {
        final both = await Future.wait([
          api.campaignOverview(widget.gymId),
          api.campaignNotices(widget.gymId),
        ]);
        overview = both[0];
        notices = both[1];
      }
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _overview = overview;
        _notices = notices;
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

  Future<void> _open(String route) async {
    await context.push(route);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final allowed = canManageCampaigns(AppScope.of(context).auth.user);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('pc.title'))),
      body: SafeArea(child: _body(context, allowed)),
    );
  }

  Widget _body(BuildContext context, bool allowed) {
    if (!allowed) {
      return Center(
        child: FFEmptyState(
          key: const Key('pc-no-access'),
          icon: Icons.lock_outline,
          title: context.tr('pc.noAccess.title'),
          body: context.tr('pc.noAccess.body'),
        ),
      );
    }
    if (_loading) return const Center(child: FFSpinner(size: 32));
    final settings = _settings;
    if (settings == null) {
      return CampaignGate(error: _error ?? 'x', onRetry: _load);
    }
    final enablement = jmap(settings['enablement']);
    if (enablement['enabled'] != true) {
      // Why, as far as the server says (an older one sends no state).
      final why = switch (enablement['state']) {
        'opens_on_approval' => 'pc.notEnabled.approval',
        'turned_off' => 'pc.notEnabled.off',
        _ => 'pc.notEnabled',
      };
      return Center(
        child: FFEmptyState(
          key: const Key('pc-not-enabled'),
          icon: Icons.storefront_outlined,
          title: context.tr('$why.title'),
          body: context.tr('$why.body'),
        ),
      );
    }
    final caps = CampaignCaps(settings);
    final overview = _overview ?? const {};
    final rows = jlist(overview['campaigns']);
    // D-R133: a campaign FitFlex ended is listed with the ended ones.
    final current = [
      for (final r in rows)
        if (!campaignIsOver(r)) r,
    ];
    final ended = [
      for (final r in rows)
        if (campaignIsOver(r)) r,
    ];
    final totals = jmap(overview['totals']);
    final notices = _notices ?? const {};
    final unread = jint(notices['unread']);
    final actions = jint(notices['openActions']);
    // M7-5A shows campaigns; creating one arrives with the wizard (M7-5B).
    final canCreate = caps.can('campaign.manage') && kCampaignWizardInApp;
    final newButton = canCreate
        ? FFButton(
            key: const Key('pc-new'),
            label: context.tr('pc.new'),
            icon: Icons.add,
            fullWidth: true,
            onPressed: () => _open(AppRoutes.partnerCampaignNew(widget.gymId)),
          )
        : null;

    return CampaignBody(
      key: const Key('pc-dashboard'),
      onRefresh: _load,
      children: [
        Text(
          context.tr(caps.isOwner ? 'pc.you.owner' : 'pc.you.manager'),
          key: const Key('pc-role'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: FFTokens.spacingMd),
        if (_error != null) ...[
          FFAlert(
            message: campaignErrorMessage(FFLocaleScope.of(context), _error!),
            tone: FFAlertTone.error,
          ),
          const SizedBox(height: FFTokens.spacingMd),
        ],
        FFActionTile(
          key: const Key('pc-notices'),
          icon: actions > 0
              ? Icons.notification_important_outlined
              : Icons.notifications_none,
          title: context.tr('pc.notices'),
          subtitle: actions > 0
              ? '${context.tr('pcm.notice.actionRequired')} · $actions'
              : unread > 0
              ? fill(context.tr('pc.notices.unread'), {'count': unread})
              : context.tr('pc.notices.empty'),
          onTap: () => _open(AppRoutes.partnerCampaignNotices(widget.gymId)),
        ),
        const SizedBox(height: FFTokens.spacingMd),
        if (rows.isEmpty)
          FFCard(
            key: const Key('pc-first'),
            padding: const EdgeInsets.all(FFTokens.spacingLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    context.tr('pc.first.title'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: FFTokens.spacingSm),
                Text(context.tr('pc.first.body')),
                const SizedBox(height: FFTokens.spacingSm),
                Text(
                  context.tr('pc.first.example'),
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
                const SizedBox(height: FFTokens.spacingSm),
                Text(
                  context.tr('pc.first.steps'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (newButton != null) ...[
                  const SizedBox(height: FFTokens.spacingMd),
                  newButton,
                ],
              ],
            ),
          )
        else ...[
          Semantics(
            container: true,
            label: context.tr('pc.dash.totals'),
            child: Wrap(
              spacing: FFTokens.spacingSm,
              runSpacing: FFTokens.spacingSm,
              children: [
                for (final (key, label) in const [
                  ('live', 'pc.dash.live'),
                  ('needsAttention', 'pc.dash.attention'),
                  ('activeMembers', 'pc.dash.members'),
                  ('available', 'pc.dash.available'),
                ])
                  _Total(
                    key: Key('pc-total-$key'),
                    value: jint(totals[key]),
                    label: context.tr(label),
                  ),
              ],
            ),
          ),
          const SizedBox(height: FFTokens.spacingLg),
          FFSectionTitle(context.tr('pc.o.current.title')),
          const SizedBox(height: FFTokens.spacingSm),
          if (current.isEmpty)
            Text(
              context.tr('pc.o.current.none'),
              key: const Key('pc-current-none'),
            )
          else
            for (final r in current) _row(context, r),
          if (newButton != null) ...[
            const SizedBox(height: FFTokens.spacingSm),
            newButton,
          ],
          const SizedBox(height: FFTokens.spacingLg),
          FFSectionTitle(context.tr('pc.o.ended.title')),
          const SizedBox(height: FFTokens.spacingSm),
          if (ended.isEmpty)
            Text(context.tr('pc.o.ended.none'))
          else ...[
            FFButton(
              key: const Key('pc-ended-toggle'),
              variant: FFButtonVariant.ghost,
              label: fill(context.tr('pc.o.ended.count'), {
                'count': ended.length,
              }),
              trailingIcon: _showEnded ? Icons.expand_less : Icons.expand_more,
              onPressed: () => setState(() => _showEnded = !_showEnded),
            ),
            if (_showEnded)
              for (final r in ended) _row(context, r),
          ],
        ],
      ],
    );
  }

  Widget _row(BuildContext context, Json r) {
    final lang = context.lang;
    final theme = Theme.of(context);
    final name = biText(r['name'], lang);
    final inv = r['inventory'] is Map ? jmap(r['inventory']) : null;
    final live = const {
      'scheduled',
      'active',
      'paused',
      'closing',
    }.contains('${r['status']}');
    final flags = jstrings(r['attention']);
    // D-R131: one primary status per row. A server that does not send the
    // row's hold and closure fields still says them as attention flags.
    final standingOf = <String, dynamic>{
      ...r,
      if (r['holdBy'] == null && flags.contains('held_by_fitflex'))
        'holdBy': 'admin',
      if (r['holdBy'] == null && flags.contains('paused_by_gym'))
        'holdBy': 'owner',
      if (r['enrolmentClosed'] == null && flags.contains('enrolment_closed'))
        'enrolmentClosed': true,
    };
    final primary = campaignStanding(standingOf).primary;
    final said = kCampaignAttentionOfPrimary[primary] ?? const <String>{};
    final attention = [
      for (final a in flags)
        if (!said.contains(a) && campaignHasWord(context, 'pc.att', a)) a,
    ];
    final members = jint(r['activeMembers']);
    final owed = r['terminated'] == true ? campaignOwed(r) : 0;
    final end = jdate(r['endsAt']);
    return Padding(
      padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
      child: Semantics(
        button: true,
        label: '${context.tr('pc.dash.open')}: $name',
        child: InkWell(
          key: Key('pc-row-${r['id']}'),
          borderRadius: BorderRadius.circular(FFTokens.radiusLg),
          onTap: () =>
              _open(AppRoutes.partnerCampaign(widget.gymId, '${r['id']}')),
          child: FFCard(
            padding: const EdgeInsets.all(FFTokens.spacingMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? '—' : name,
                  style: theme.textTheme.titleMedium,
                ),
                if (biText(r['rewardName'], lang).isNotEmpty)
                  Text(
                    biText(r['rewardName'], lang),
                    style: theme.textTheme.bodySmall,
                  ),
                const SizedBox(height: FFTokens.spacingXs),
                CampaignPrimaryBadge(standingOf),
                const SizedBox(height: FFTokens.spacingXs),
                Text(
                  fill(context.tr('pc.dash.dates'), {
                    'start': campaignDay(r['startsAt'], lang),
                    'end': end == null ? '' : campaignDay(lastDayOf(end), lang),
                  }),
                  style: theme.textTheme.bodySmall,
                ),
                if (inv != null && live)
                  Text(
                    '${members == 1 ? context.tr('pc.dash.members.one') : fill(context.tr('pc.dash.members.count'), {'count': members})} · '
                    '${fill(context.tr('pc.dash.inventory'), {'committed': jint(inv['committed']), 'total': jint(inv['total'])})}',
                    style: theme.textTheme.bodySmall,
                  ),
                if (owed > 0)
                  Text(
                    fill(context.tr('pc.dash.owed'), {'count': owed}),
                    key: Key('pc-row-owed-${r['id']}'),
                    style: theme.textTheme.bodySmall,
                  ),
                if (attention.isNotEmpty) ...[
                  const SizedBox(height: FFTokens.spacingXs),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final a in attention)
                        FFBadge(
                          label: context.tr('pc.att.$a'),
                          tone: kCampaignWarnAttention.contains(a)
                              ? FFBadgeTone.warning
                              : FFBadgeTone.info,
                          wrap: true,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({super.key, required this.value, required this.label});
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final width = MediaQuery.sizeOf(context).width;
        // Two across on a phone; one across when text is very large or the
        // screen is very narrow, so nothing is cut off.
        final perRow = scale > 1.5 || width < 340 ? 1 : (width >= 600 ? 4 : 2);
        final max =
            width.clamp(0, 640 + 2 * FFTokens.spacingLg) -
            2 * FFTokens.spacingLg;
        final w = (max - (perRow - 1) * FFTokens.spacingSm) / perRow;
        return SizedBox(
          width: w,
          child: Semantics(
            container: true,
            label: '$label: $value',
            child: ExcludeSemantics(
              child: FFCard(
                padding: const EdgeInsets.all(FFTokens.spacingMd),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$value', style: theme.textTheme.headlineSmall),
                    Text(label, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
