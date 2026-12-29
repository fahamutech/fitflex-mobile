import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_campaigns.dart';
import '../../../shared/rewards/rewards_flag.dart';

/// Where a gym is with its first reward campaign.
enum FirstCampaignStep { later, start, resume }

/// FitFlex Rewards: the last step of partner onboarding (founder,
/// 2026-12-30), setting up the first reward campaign. An invitation, never a
/// condition: nothing in verification, approval or payouts waits for it, and
/// nothing is created here. Shown to the owner and to staff who may manage
/// campaigns while the gym has no campaign beyond a draft; anything that
/// fails to load shows nothing. The server decides who may do what: a manager
/// prepares, the owner sends, FitFlex approves.
class FirstCampaignCard extends StatefulWidget {
  const FirstCampaignCard({super.key, this.gymId, this.onboarding = false});

  /// The gym on screen. Without it, the person's first gym.
  final String? gymId;

  /// In the verification centre: also say what comes after approval, and
  /// offer no "Not now".
  final bool onboarding;

  static String dismissedKey(String gymId) => 'ff.firstCampaign.notNow.$gymId';

  @override
  State<FirstCampaignCard> createState() => _FirstCampaignCardState();
}

class _FirstCampaignCardState extends State<FirstCampaignCard> {
  FirstCampaignStep? _step;
  String? _gymId;
  String? _campaignId;
  bool _started = false;

  /// Only the newest load may change the card (the gym can be switched).
  int _run = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  @override
  void didUpdateWidget(FirstCampaignCard old) {
    super.didUpdateWidget(old);
    if (old.gymId == widget.gymId) return;
    _step = null;
    _load();
  }

  Future<void> _load() async {
    final run = ++_run;
    if (!loyaltyPartnerCampaignsEnabled) return;
    final scope = AppScope.of(context);
    if (!canManageCampaigns(scope.auth.user)) return;
    FirstCampaignStep? step;
    String? gymId = widget.gymId;
    String? campaignId;
    try {
      final api = scope.api;
      if (gymId == null) {
        final gyms = jlist(await api.ownerGyms());
        gymId = gyms.isEmpty ? null : '${gyms.first['id']}';
      }
      if (gymId != null && (widget.onboarding || !await _dismissed(gymId))) {
        final settings = await api.campaignSettings(gymId);
        final enablement = jmap(settings['enablement']);
        if (enablement['enabled'] != true) {
          if (widget.onboarding && enablement['state'] == 'opens_on_approval') {
            step = FirstCampaignStep.later;
          }
        } else if (CampaignCaps(settings).can('campaign.manage')) {
          final rows = jlist((await api.campaignOverview(gymId))['campaigns']);
          if (rows.isEmpty) {
            step = FirstCampaignStep.start;
          } else if (rows.every((r) => r['status'] == 'draft')) {
            step = FirstCampaignStep.resume;
            campaignId = '${rows.first['id']}';
          }
        }
      }
    } catch (_) {
      step = null;
    }
    if (!mounted || run != _run) return;
    setState(() {
      _step = step;
      _gymId = gymId;
      _campaignId = campaignId;
    });
  }

  Future<bool> _dismissed(String gymId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(FirstCampaignCard.dismissedKey(gymId)) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _notNow() async {
    final gymId = _gymId;
    setState(() => _step = null);
    if (gymId == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(FirstCampaignCard.dismissedKey(gymId), true);
    } catch (_) {
      // Storage unavailable: hidden until the next visit.
    }
  }

  Future<void> _go() async {
    final gymId = _gymId!;
    await context.push(
      _step == FirstCampaignStep.resume
          ? AppRoutes.partnerCampaignEdit(gymId, _campaignId!)
          : AppRoutes.partnerCampaignNew(gymId),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final step = _step;
    if (step == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final key = 'pc.setup.${step.name}';
    return Padding(
      padding: const EdgeInsets.only(bottom: FFTokens.spacingMd),
      child: FFCard(
        key: Key('pc-setup-${step.name}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.redeem_outlined,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: FFTokens.spacingSm),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      context.tr('$key.title'),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: FFTokens.spacingXs),
            Text(context.tr('$key.body')),
            if (step != FirstCampaignStep.later) ...[
              const SizedBox(height: FFTokens.spacingSm),
              Wrap(
                spacing: FFTokens.spacingSm,
                runSpacing: FFTokens.spacingSm,
                children: [
                  FFButton(
                    key: const Key('pc-setup-go'),
                    label: context.tr('$key.go'),
                    visualDensity: VisualDensity.standard,
                    onPressed: _go,
                  ),
                  if (!widget.onboarding)
                    FFButton(
                      key: const Key('pc-setup-not-now'),
                      label: context.tr('pc.setup.notNow'),
                      variant: FFButtonVariant.ghost,
                      visualDensity: VisualDensity.standard,
                      onPressed: _notNow,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
