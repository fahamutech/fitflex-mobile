import 'package:flutter/material.dart';

import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_campaigns.dart';
import '../../../shared/tone_theme.dart';

/// D-R129: what FitFlex asked the gym to change. The category, the
/// partner-facing explanation (or a safe sentence when an older decision has
/// none that may be shown), and each required change with a readable field
/// name and a way to the field it names. A change with no field is about the
/// whole campaign.
class CampaignRejectionFeedback extends StatelessWidget {
  const CampaignRejectionFeedback({
    super.key,
    required this.rejection,
    required this.title,
    this.next,
    this.onFix,
    this.keyPrefix = 'pc-changes',
  });
  final CampaignRejection rejection;
  final String title;
  final String? next;

  /// Opens the builder at the field (null: the campaign in general). Null
  /// when this person may not edit: the changes are shown without the action.
  final ValueChanged<String?>? onFix;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = FFToneTheme.of(context).warning;
    final body = theme.textTheme.bodyMedium?.copyWith(color: tone.fg);
    final strong = theme.textTheme.labelLarge?.copyWith(color: tone.fg);
    return Container(
      key: Key(keyPrefix),
      width: double.infinity,
      padding: const EdgeInsets.all(FFTokens.spacingMd),
      decoration: BoxDecoration(
        color: tone.bg,
        border: Border.all(color: tone.border),
        borderRadius: BorderRadius.circular(FFTokens.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title, style: strong)),
          if (rejection.category != null) ...[
            const SizedBox(height: FFTokens.spacingXs),
            Text(
              fill(context.tr('pc.rj.category'), {
                'category': context.tr('pc.rj.cat.${rejection.category}'),
              }),
              key: Key('$keyPrefix-category'),
              style: body,
            ),
          ],
          const SizedBox(height: FFTokens.spacingSm),
          if (rejection.explanation != null) ...[
            Text(context.tr('pc.rj.explanation'), style: strong),
            Text(
              rejection.explanation!,
              key: Key('$keyPrefix-explanation'),
              style: body,
            ),
          ] else
            Text(
              context.tr('pc.rj.fallback'),
              key: Key('$keyPrefix-fallback'),
              style: body,
            ),
          if (rejection.changes.isNotEmpty) ...[
            const SizedBox(height: FFTokens.spacingSm),
            Text(context.tr('pc.rj.changes'), style: strong),
            for (final (i, r) in rejection.changes.indexed)
              _Change(
                key: Key('$keyPrefix-item-$i'),
                index: i,
                field: r.field,
                message: r.message,
                onFix: onFix,
                keyPrefix: keyPrefix,
              ),
          ],
          if (next != null) ...[
            const SizedBox(height: FFTokens.spacingSm),
            Text(
              next!,
              style: theme.textTheme.bodySmall?.copyWith(color: tone.fg),
            ),
          ],
        ],
      ),
    );
  }
}

class _Change extends StatelessWidget {
  const _Change({
    super.key,
    required this.index,
    required this.field,
    required this.message,
    required this.onFix,
    required this.keyPrefix,
  });
  final int index;
  final String? field;
  final String message;
  final ValueChanged<String?>? onFix;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = field == null
        ? context.tr('pc.rj.scope.campaign')
        : context.tr(campaignFieldLabelKey(field!));
    final linkable =
        onFix != null &&
        (field == null || kCampaignEditableFields.contains(field));
    return Container(
      margin: const EdgeInsets.only(top: FFTokens.spacingSm),
      padding: const EdgeInsets.all(FFTokens.spacingSm),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(FFTokens.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FFBadge(
            key: Key('$keyPrefix-field-$index'),
            label: label,
            tone: FFBadgeTone.gray,
            wrap: true,
          ),
          const SizedBox(height: FFTokens.spacingXs),
          Text(message, style: theme.textTheme.bodyMedium),
          if (linkable)
            Semantics(
              button: true,
              label: field == null
                  ? context.tr('pc.rj.goto.general')
                  : fill(context.tr('pc.rj.goto.aria'), {'field': label}),
              excludeSemantics: true,
              child: FFButton(
                key: Key('$keyPrefix-goto-$index'),
                label: context.tr(
                  field == null ? 'pc.rj.goto.general' : 'pc.rj.goto',
                ),
                variant: FFButtonVariant.ghost,
                size: FFButtonSize.sm,
                onPressed: () => onFix!(field),
              ),
            ),
        ],
      ),
    );
  }
}
