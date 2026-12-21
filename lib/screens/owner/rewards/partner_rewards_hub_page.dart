import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_redemption.dart';
import 'partner_rewards_widgets.dart';

/// M6D.1: the partner's Rewards entries for one gym at a time. Only people
/// who may redeem see this; the server still checks every request.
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
    if (picked != null && mounted) setState(() => _gymId = picked);
  }

  @override
  Widget build(BuildContext context) {
    final allowed = canRedeemRewards(AppScope.of(context).auth.user);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('prewards.title'))),
      body: SafeArea(child: _body(context, allowed)),
    );
  }

  Widget _body(BuildContext context, bool allowed) {
    if (!allowed) {
      return Center(
        child: FFEmptyState(
          key: const Key('prewards-no-access'),
          icon: Icons.lock_outline,
          title: context.tr('prewards.noAccess.title'),
          body: context.tr('prewards.noAccess.body'),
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
    final entries = [
      (
        'prewards-hub-redeem',
        Icons.qr_code_scanner,
        'prewards.hub.redeem',
        AppRoutes.partnerRewardRedeem(gymId),
      ),
      (
        'prewards-hub-history',
        Icons.receipt_long_outlined,
        'prewards.hub.history',
        AppRoutes.partnerRewardHistory(gymId),
      ),
      (
        'prewards-hub-mistake',
        Icons.report_gmailerrorred_outlined,
        'prewards.hub.mistake',
        AppRoutes.partnerRewardHistory(gymId, pickMistake: true),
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
    return ListView(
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
                for (final (key, icon, label, route) in entries) ...[
                  FFActionTile(
                    key: Key(key),
                    icon: icon,
                    title: context.tr(label),
                    subtitle: context.tr('$label.sub'),
                    onTap: () => context.push(route),
                  ),
                  const SizedBox(height: FFTokens.spacingSm),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
