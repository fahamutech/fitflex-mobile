import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../router.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/gym_directory/listed_gym.dart';
import '../../../shared/i18n.dart';
import '../../../shared/media/media_src.dart';

/// A gym that is listed for information only: photo, name, area and the
/// "Not on FitFlex yet" badge. No tier, price, rating or verified tick.
class ListedGymCard extends StatelessWidget {
  const ListedGymCard({super.key, required this.gym, this.distanceKm});

  final ListedGym gym;
  final double? distanceKm;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final placeholder = ColoredBox(
      color: cs.surfaceContainerHighest,
      child: Icon(Icons.fitness_center, size: 28, color: cs.onSurfaceVariant),
    );
    final km = distanceKm;
    return FFCard(
      child: InkWell(
        onTap: () => context.go(AppRoutes.memberListedGym(gym.id)),
        borderRadius: BorderRadius.circular(FFTokens.radiusXl),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(FFTokens.radiusLg),
              child: SizedBox(
                width: 72,
                height: 72,
                child: gym.photos.isEmpty
                    ? placeholder
                    : FFRemoteImage(
                        src: ListedGymPhoto.url(
                          mediaApiBaseOf(context),
                          gym.photos.first.small,
                        ),
                        width: 72,
                        height: 72,
                        fit: BoxFit.cover,
                        fallback: placeholder,
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    gym.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  if (gym.area.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      gym.area,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 6),
                  ListedGymBadges(
                    gym: gym,
                    distance: km == null
                        ? null
                        : km < 10
                        ? '${km.toStringAsFixed(1)} km'
                        : '${km.round()} km',
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: cs.outline, size: 20),
          ],
        ),
      ),
    );
  }
}

/// "Not on FitFlex yet", and "Closed for now" when it is.
class ListedGymBadges extends StatelessWidget {
  const ListedGymBadges({super.key, required this.gym, this.distance});

  final ListedGym gym;
  final String? distance;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 4,
    children: [
      // Read in full at any text size: it is what tells the two kinds apart.
      FFBadge(
        label: context.tr('listedGym.badge'),
        tone: FFBadgeTone.gray,
        wrap: true,
      ),
      if (gym.temporarilyClosed)
        FFBadge(
          label: context.tr('listedGym.closedForNow'),
          tone: FFBadgeTone.warning,
          wrap: true,
        ),
      if (distance != null)
        FFBadge(label: distance!, tone: FFBadgeTone.gray),
    ],
  );
}
