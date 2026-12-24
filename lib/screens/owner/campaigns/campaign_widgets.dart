import 'package:flutter/material.dart';

import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_campaigns.dart';

/// M7-5 shared pieces for the partner campaign screens.

const _statusTones = <String, FFBadgeTone>{
  'draft': FFBadgeTone.gray,
  'rejected': FFBadgeTone.warning,
  'pending_approval': FFBadgeTone.info,
  'scheduled': FFBadgeTone.info,
  'active': FFBadgeTone.success,
  'paused': FFBadgeTone.warning,
  'closing': FFBadgeTone.gray,
  'completed': FFBadgeTone.gray,
  'cancelled': FFBadgeTone.gray,
};

/// A campaign's status in words (never colour alone).
class CampaignStatusBadge extends StatelessWidget {
  const CampaignStatusBadge(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) => FFBadge(
    label: context.tr(
      _statusTones.containsKey(status) ||
              const {'approved', 'withdrawn', 'superseded'}.contains(status)
          ? 'pc.status.$status'
          : 'pc.status.draft',
    ),
    tone: _statusTones[status] ?? FFBadgeTone.gray,
    wrap: true,
  );
}

/// D-R131 / D-R133: the one badge for a campaign. Under a restriction it is
/// the primary status (never the lifecycle word beside it, so "Ending" and
/// "Ended" cannot appear together); otherwise the lifecycle status.
class CampaignPrimaryBadge extends StatelessWidget {
  const CampaignPrimaryBadge(this.c, {super.key});
  final Json c;

  @override
  Widget build(BuildContext context) {
    final primary = campaignStanding(c).primary;
    if (primary == null || primary == 'active') {
      return CampaignStatusBadge('${c['displayStatus']}');
    }
    return FFBadge(
      key: Key('pc-primary-$primary'),
      label: context.tr('pc.ps.$primary'),
      tone: primary == 'terminated'
          ? FFBadgeTone.danger
          : primary == 'enrolment_closed'
          ? FFBadgeTone.info
          : FFBadgeTone.warning,
      wrap: true,
    );
  }
}

/// Attention chips that only repeat what the primary badge already says.
const kCampaignAttentionOfPrimary = {
  'terminated': {
    'closing',
    'held_by_fitflex',
    'paused_by_gym',
    'enrolment_closed',
  },
  'fitflex_restricted': {'held_by_fitflex'},
  'gym_paused': {'paused_by_gym'},
  'enrolment_closed': {'enrolment_closed'},
};

const kCampaignWarnAttention = {
  'changes_requested',
  'held_by_fitflex',
  'inventory_critical',
  'inventory_full',
};

/// Centres content and keeps a comfortable reading width on tablets.
class CampaignBody extends StatelessWidget {
  const CampaignBody({
    super.key,
    required this.children,
    this.onRefresh,
    this.padBottom = 0,
    this.controller,
  });
  final ScrollController? controller;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final double padBottom;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        FFTokens.spacingLg,
        FFTokens.spacingLg,
        FFTokens.spacingLg,
        FFTokens.spacingLg + padBottom,
      ),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ],
    );
    return onRefresh == null
        ? list
        : RefreshIndicator(onRefresh: onRefresh!, child: list);
  }
}

/// A titled block inside a card.
class CampaignSection extends StatelessWidget {
  const CampaignSection({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
  });
  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: FFTokens.spacingMd),
    child: FFCard(
      padding: const EdgeInsets.all(FFTokens.spacingMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: FFTokens.spacingSm),
          ...children,
        ],
      ),
    ),
  );
}

/// One "label: value" line that wraps instead of truncating at large text.
class CampaignFact extends StatelessWidget {
  const CampaignFact(this.label, this.value, {super.key, this.valueKey});
  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      label: '$label: $value',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: FFTokens.spacingMd,
            children: [
              Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                value,
                key: valueKey,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The whole-screen states every campaign screen shares: no permission,
/// switched off, not enabled for the gym, or a failed load with a retry.
class CampaignGate extends StatelessWidget {
  const CampaignGate({super.key, required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final code = campaignErrorKey(error);
    if (code == 'pc.e.acl_forbidden' || code == 'pc.e.not_your_gym') {
      return Center(
        child: FFEmptyState(
          key: const Key('pc-no-access'),
          icon: Icons.lock_outline,
          title: context.tr('pc.noAccess.title'),
          body: context.tr('pc.noAccess.body'),
        ),
      );
    }
    if (code == 'pc.e.feature_disabled') {
      return Center(
        child: FFEmptyState(
          key: const Key('pc-disabled'),
          icon: Icons.pause_circle_outline,
          title: context.tr('pcm.disabled.title'),
          body: context.tr('pcm.disabled.body'),
        ),
      );
    }
    if (code == 'pc.e.gym_not_enabled') {
      return Center(
        child: FFEmptyState(
          key: const Key('pc-not-enabled'),
          icon: Icons.storefront_outlined,
          title: context.tr('pc.notEnabled.title'),
          body: context.tr('pc.notEnabled.body'),
        ),
      );
    }
    return Center(
      child: FFEmptyState(
        key: const Key('pc-load-error'),
        icon: Icons.wifi_off,
        title: context.tr(
          code == 'pc.e.network' ? 'pc.e.network' : 'pc.err.load',
        ),
        action: FFButton(
          key: const Key('pc-retry'),
          label: context.tr('pc.retry'),
          onPressed: onRetry,
        ),
      ),
    );
  }
}

/// A notice's sentence, with the sender's name where the server gave one.
String campaignNoticeText(BuildContext context, Json n) {
  const kinds = {
    'handover_ready',
    'handover_returned',
    'manager_pause',
    'inventory_low',
    'inventory_critical',
    'inventory_full',
    'enrolment_closed',
    'termination_under_review',
    'campaign_terminated',
  };
  final kind = kinds.contains('${n['kind']}') ? '${n['kind']}' : 'other';
  final by = jmap(n['by'])['name'];
  return fill(context.tr('pc.notice.$kind'), {
    'name': by == null || '$by'.isEmpty ? context.tr('pc.notice.someone') : by,
  });
}

/// D-R134: the words for a code the server sent (a category, a reason, an
/// effect). A code this build has no words for gets [fallback]'s words, never
/// the code or the string key itself.
String campaignWord(
  BuildContext context,
  String prefix,
  Object? code, {
  String fallback = 'pc.rj.cat.other',
}) {
  final key = '$prefix.$code';
  final words = context.tr(key);
  return words == key ? context.tr(fallback) : words;
}

/// True when this build has words for [code] under [prefix].
bool campaignHasWord(BuildContext context, String prefix, Object? code) =>
    context.tr('$prefix.$code') != '$prefix.$code';

extension CampaignLang on BuildContext {
  /// 'en' or 'sw'.
  String get lang => FFLocaleScope.of(this).locale.languageCode;
}
