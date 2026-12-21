import 'package:flutter/material.dart';

import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_redemption.dart';
import '../../../shared/rewards/rewards.dart';

/// D-R64: the gym being worked at, always on screen.
class PartnerGymBar extends StatelessWidget {
  const PartnerGymBar({
    super.key,
    required this.name,
    required this.canChange,
    this.onChange,
  });

  final String name;
  final bool canChange;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FFCard(
      key: const Key('prewards-gym'),
      padding: const EdgeInsets.symmetric(
        horizontal: FFTokens.spacingMd,
        vertical: FFTokens.spacingSm,
      ),
      child: Row(
        children: [
          Icon(Icons.storefront_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: FFTokens.spacingSm),
          Expanded(
            child: Semantics(
              container: true,
              label: '${context.tr('prewards.gym.label')}: $name',
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('prewards.gym.label'),
                      style: theme.textTheme.labelSmall,
                    ),
                    Text(
                      name,
                      key: const Key('prewards-gym-name'),
                      style: theme.textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (canChange)
            TextButton(
              key: const Key('prewards-gym-change'),
              onPressed: onChange,
              child: Text(context.tr('prewards.gym.change')),
            ),
        ],
      ),
    );
  }
}

/// Picks one of the partner's gyms; returns its id.
class PartnerGymSheet extends StatelessWidget {
  const PartnerGymSheet({
    super.key,
    required this.gyms,
    required this.selected,
  });

  final List<Map<String, dynamic>> gyms;
  final String? selected;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.all(FFTokens.spacingLg),
      children: [
        Text(
          context.tr('prewards.gym.pick'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: FFTokens.spacingMd),
        for (final g in gyms) ...[
          FFChoiceTile(
            key: Key('prewards-gym-${g['id']}'),
            title: g['name']?.toString() ?? '',
            selected: '${g['id']}' == selected,
            onSelected: () => Navigator.of(context).pop('${g['id']}'),
          ),
          const SizedBox(height: FFTokens.spacingXs),
        ],
      ],
    ),
  );
}

/// The camera could not start: say why, offer the code instead.
class PartnerCameraError extends StatelessWidget {
  const PartnerCameraError({
    super.key,
    required this.denied,
    required this.onUseCode,
  });

  final bool denied;
  final VoidCallback onUseCode;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(FFTokens.spacingLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.no_photography_outlined, size: 40),
            const SizedBox(height: FFTokens.spacingSm),
            Text(
              context.tr(
                denied
                    ? 'prewards.redeem.cameraDenied'
                    : 'prewards.redeem.cameraUnavailable',
              ),
              key: const Key('prewards-camera-error'),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: FFTokens.spacingMd),
            FFButton(
              key: const Key('prewards-use-code'),
              label: context.tr('prewards.redeem.manual'),
              onPressed: onUseCode,
            ),
          ],
        ),
      ),
    ),
  );
}

/// What staff see about a checked reward (M6D.3): the reward, the member's
/// first name and initial, where it was earned, validity and conditions.
class PartnerRewardSummary extends StatelessWidget {
  const PartnerRewardSummary({
    super.key,
    required this.title,
    required this.subtitle,
    required this.validation,
    required this.language,
  });

  final String title;
  final String subtitle;
  final PartnerValidation validation;
  final String language;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final v = validation;
    final image = v.imageUrl;
    return FFCard(
      key: const Key('prewards-validation'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.verified_outlined, color: theme.colorScheme.primary),
              const SizedBox(width: FFTokens.spacingSm),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
          Text(subtitle, style: theme.textTheme.bodySmall),
          const SizedBox(height: FFTokens.spacingMd),
          if (image != null && image.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(FFTokens.radiusMd),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.network(
                  image,
                  fit: BoxFit.cover,
                  semanticLabel: v.rewardName.of(language),
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
            const SizedBox(height: FFTokens.spacingSm),
          ],
          Text(
            v.rewardName.of(language),
            key: const Key('prewards-reward-name'),
            style: theme.textTheme.headlineSmall,
          ),
          if (!v.rewardDescription.isEmpty)
            Text(v.rewardDescription.of(language)),
          const SizedBox(height: FFTokens.spacingMd),
          PartnerFact(
            label: context.tr('prewards.valid.member'),
            value: v.memberName,
            valueKey: const Key('prewards-member'),
          ),
          PartnerFact(
            label: context.tr('prewards.valid.issuedBy'),
            value: v.issuingGym,
          ),
          if (v.validUntil != null)
            PartnerFact(
              label: context.tr('prewards.valid.validUntil'),
              value: rewardDate(v.validUntil!, language),
            ),
          if (!v.conditions.isEmpty)
            PartnerFact(
              label: context.tr('prewards.valid.conditions'),
              value: v.conditions.of(language),
            ),
        ],
      ),
    );
  }
}

/// One label and value, wrapping for long Swahili and large text.
class PartnerFact extends StatelessWidget {
  const PartnerFact({
    super.key,
    required this.label,
    required this.value,
    this.valueKey,
  });

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: FFTokens.spacingXs),
      child: Semantics(
        container: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (label.isNotEmpty)
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            Text(value, key: valueKey, style: theme.textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }
}

/// A status chip for a redemption or case.
class PartnerStatusBadge extends StatelessWidget {
  const PartnerStatusBadge({
    super.key,
    required this.label,
    required this.tone,
  });

  final String label;
  final FFBadgeTone tone;

  @override
  Widget build(BuildContext context) =>
      FFBadge(label: label, tone: tone, wrap: true);
}
