import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_campaigns.dart';
import '../../../shared/rewards/partner_redemption.dart';
import '../../../shared/rewards/rewards_flag.dart';
import 'partner_rewards_widgets.dart';

/// M6D.1 / M7-5A: the partner's Rewards entries for one gym at a time,
/// grouped Overview / Campaigns / Give rewards / Activity. Each group shows
/// only to people who hold its permission (D-R119: managing campaigns and
/// giving rewards are separate); the server still checks every request.
class PartnerRewardsHubPage extends StatefulWidget {
  const PartnerRewardsHubPage({super.key, this.gymId});

  /// The gym to start on (e.g. the one active on Home).
  final String? gymId;

  @override
  State<PartnerRewardsHubPage> createState() => _PartnerRewardsHubPageState();
}

class _PartnerRewardsHubPageState extends State<PartnerRewardsHubPage> {
  List<Map<String, dynamic>> _gyms = const [];
  String? _gymId;
  bool _loading = true;
  Object? _error;
  bool _started = false;

  /// M7-5A: campaign figures for the Overview group (managers and owners).
  Map<String, dynamic>? _overview;
  Map<String, dynamic>? _notices;
  bool _overviewFailed = false;
  int _overviewAsk = 0;

  bool get _campaigns =>
      loyaltyPartnerCampaignsEnabled &&
      canManageCampaigns(AppScope.of(context).auth.user);
  bool get _redeem =>
      loyaltyPartnerRedemptionEnabled &&
      canRedeemRewards(AppScope.of(context).auth.user);

  Future<void> _loadOverview() async {
    final gymId = _gymId;
    if (gymId == null || !_campaigns) return;
    final ask = ++_overviewAsk;
    final api = AppScope.of(context).api;
    try {
      final both = await Future.wait([
        api.campaignOverview(gymId),
        api.campaignNotices(gymId),
      ]);
      if (!mounted || ask != _overviewAsk) return;
      setState(() {
        _overview = both[0];
        _notices = both[1];
        _overviewFailed = false;
      });
    } catch (_) {
      if (!mounted || ask != _overviewAsk) return;
      setState(() {
        _overview = null;
        _notices = null;
        _overviewFailed = true;
      });
    }
  }

  Future<void> _go(String route) async {
    await context.push(route);
    if (mounted) await _loadOverview();
  }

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
      final rows = await AppScope.of(context).api.ownerGyms();
      if (!mounted) return;
      final gyms = [
        for (final g in rows)
          if (g is Map) Map<String, dynamic>.from(g),
      ];
      setState(() {
        _gyms = gyms;
        final wanted = widget.gymId ?? _gymId;
        _gymId = gyms.any((g) => '${g['id']}' == wanted)
            ? wanted
            : (gyms.isEmpty ? null : '${gyms.first['id']}');
        _loading = false;
      });
      await _loadOverview();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  String get _gymName {
    for (final g in _gyms) {
      if ('${g['id']}' == _gymId) return g['name']?.toString() ?? '';
    }
    return '';
  }

  Future<void> _pickGym() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (_) => PartnerGymSheet(gyms: _gyms, selected: _gymId),
    );
    if (picked != null && mounted) {
      setState(() {
        _gymId = picked;
        _overview = null;
        _notices = null;
        _overviewFailed = false;
      });
      await _loadOverview();
    }
  }

  @override
  Widget build(BuildContext context) {
    final allowed = _redeem || _campaigns;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('prewards.title'))),
      body: SafeArea(child: _body(context, allowed)),
    );
  }

  Widget _body(BuildContext context, bool allowed) {
    if (!allowed) {
      final both = loyaltyPartnerCampaignsEnabled;
      return Center(
        child: FFEmptyState(
          key: const Key('prewards-no-access'),
          icon: Icons.lock_outline,
          title: context.tr(
            both ? 'pcm.hub.noAccess.title' : 'prewards.noAccess.title',
          ),
          body: context.tr(
            both ? 'pcm.hub.noAccess.body' : 'prewards.noAccess.body',
          ),
        ),
      );
    }
    if (_loading) return const Center(child: FFSpinner(size: 32));
    if (_error != null) {
      return Center(
        child: FFEmptyState(
          icon: Icons.wifi_off,
          title: context.tr('prewards.loadError'),
          action: FFButton(
            label: context.tr('prewards.retry'),
            onPressed: _load,
          ),
        ),
      );
    }
    final gymId = _gymId;
    if (gymId == null) {
      return Center(
        child: FFEmptyState(
          key: const Key('prewards-no-gyms'),
          icon: Icons.storefront_outlined,
          title: context.tr('prewards.noGyms'),
        ),
      );
    }
    final grouped = loyaltyPartnerCampaignsEnabled;
    final redeemEntries = [
      (
        'prewards-hub-redeem',
        Icons.qr_code_scanner,
        'prewards.hub.redeem',
        AppRoutes.partnerRewardRedeem(gymId),
      ),
      (
        'prewards-hub-mistake',
        Icons.report_gmailerrorred_outlined,
        'prewards.hub.mistake',
        AppRoutes.partnerRewardHistory(gymId, pickMistake: true),
      ),
    ];
    final activityEntries = [
      (
        'prewards-hub-history',
        Icons.receipt_long_outlined,
        'prewards.hub.history',
        AppRoutes.partnerRewardHistory(gymId),
      ),
      (
        'prewards-hub-requests',
        Icons.outbox_outlined,
        'prewards.hub.requests',
        AppRoutes.partnerRewardCases(gymId, requestsOnly: true),
      ),
      (
        'prewards-hub-cases',
        Icons.gavel_outlined,
        'prewards.hub.cases',
        AppRoutes.partnerRewardCases(gymId),
      ),
    ];
    List<Widget> tiles(List<(String, IconData, String, String)> entries) => [
      for (final (key, icon, label, route) in entries) ...[
        FFActionTile(
          key: Key(key),
          icon: icon,
          title: context.tr(label),
          subtitle: context.tr('$label.sub'),
          onTap: () => _go(route),
        ),
        const SizedBox(height: FFTokens.spacingSm),
      ],
    ];
    List<Widget> group(String key, String title, List<Widget> children) => [
      if (grouped) ...[
        const SizedBox(height: FFTokens.spacingSm),
        FFSectionTitle(context.tr(title), key: Key('prewards-group-$key')),
        const SizedBox(height: FFTokens.spacingSm),
      ],
      ...children,
    ];
    final totals = Map<String, dynamic>.from(
      (_overview?['totals'] as Map?) ?? const {},
    );
    final actions = jint(_notices?['openActions']);
    final unread = jint(_notices?['unread']);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(FFTokens.spacingLg),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PartnerGymBar(
                    name: _gymName,
                    canChange: _gyms.length > 1,
                    onChange: _pickGym,
                  ),
                  const SizedBox(height: FFTokens.spacingMd),
                  if (_campaigns) ...[
                    ...group('overview', 'pcm.hub.overview', [
                      FFCard(
                        key: const Key('prewards-overview'),
                        padding: const EdgeInsets.all(FFTokens.spacingMd),
                        child: _overviewFailed
                            ? Text(context.tr('pcm.ov.unavailable'))
                            : _overview == null
                            ? const Center(child: FFSpinner(size: 24))
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final (field, label) in const [
                                    ('live', 'pc.dash.live'),
                                    ('needsAttention', 'pc.dash.attention'),
                                    ('activeMembers', 'pc.dash.members'),
                                    ('available', 'pc.dash.available'),
                                  ])
                                    Semantics(
                                      container: true,
                                      label:
                                          '${context.tr(label)}: ${jint(totals[field])}',
                                      child: ExcludeSemantics(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 2,
                                          ),
                                          child: Wrap(
                                            alignment:
                                                WrapAlignment.spaceBetween,
                                            spacing: FFTokens.spacingMd,
                                            children: [
                                              Text(context.tr(label)),
                                              Text(
                                                '${jint(totals[field])}',
                                                key: Key('prewards-ov-$field'),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                      ),
                      const SizedBox(height: FFTokens.spacingSm),
                    ]),
                    ...group('campaigns', 'pcm.hub.campaigns', [
                      FFActionTile(
                        key: const Key('prewards-hub-campaigns'),
                        icon: Icons.campaign_outlined,
                        title: context.tr('pcm.hub.campaigns.open'),
                        subtitle: context.tr('pcm.hub.campaigns.open.sub'),
                        onTap: () => _go(AppRoutes.partnerCampaigns(gymId)),
                      ),
                      const SizedBox(height: FFTokens.spacingSm),
                      FFActionTile(
                        key: const Key('prewards-hub-notices'),
                        icon: actions > 0
                            ? Icons.notification_important_outlined
                            : Icons.notifications_none,
                        title: context.tr('pcm.hub.notices'),
                        subtitle: actions > 0
                            ? '${context.tr('pcm.notice.actionRequired')} · $actions'
                            : unread > 0
                            ? fill(context.tr('pc.notices.unread'), {
                                'count': unread,
                              })
                            : context.tr('pcm.hub.notices.sub'),
                        onTap: () =>
                            _go(AppRoutes.partnerCampaignNotices(gymId)),
                      ),
                      const SizedBox(height: FFTokens.spacingSm),
                    ]),
                  ],
                  if (_redeem) ...[
                    ...group('redeem', 'pcm.hub.redeem', tiles(redeemEntries)),
                    ...group(
                      'activity',
                      'pcm.hub.activity',
                      tiles(activityEntries),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
