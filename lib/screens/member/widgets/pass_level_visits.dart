import 'package:flutter/material.dart';

import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/models.dart';
import '../../../shared/pass_gyms.dart';
import '../../../shared/pass_visits.dart';
import '../member_shell.dart';

/// "Luxury", "Premium"…: a gym level as the pass texts say it.
String passLevelName(BuildContext context, String level) =>
    context.tr('passLevels.level.$level');

/// "2 times" / "mara 2"; a visit for every day of the month is "every day".
String passTimes(BuildContext context, int n) => n >= 30
    ? context.tr('passLevels.daily')
    : context
          .tr(n == 1 ? 'passLevels.timesOne' : 'passLevels.times')
          .replaceAll('{n}', '$n');

/// "Luxury 1 time": one level and its visits. On sale ([upTo]) the number is
/// the most it can be: "Luxury up to 1 time".
String passLevelVisits(
  BuildContext context,
  PassLevelLeft l, {
  bool upTo = false,
}) => [
  passLevelName(context, l.level),
  if (upTo && l.left < 30) context.tr('passLevels.upTo'),
  passTimes(context, l.left),
].join(' ');

/// "Luxury 1 time, or Premium 2 times": the levels that still have visits.
String passLevelList(
  BuildContext context,
  List<PassLevelLeft> levels, {
  bool upTo = false,
}) => levels
    .where((l) => l.left > 0)
    .map((l) => passLevelVisits(context, l, upTo: upTo))
    .join(context.tr('passLevels.join'));

/// What is left after a check-in, as one sentence.
String passLeftSentence(BuildContext context, PassVisits visits) {
  final list = passLevelList(context, visits.listed);
  return list.isEmpty
      ? context.tr('pass.state.noVisits')
      : context.tr('passLevels.leftList').replaceAll('{list}', list);
}

/// Refused because this gym's level is used up: say so, and what is left.
/// [prefix] `ownerScan` says it about the member, to gym staff.
String passUsedUpSentence(
  BuildContext context,
  PassVisits visits,
  String? level, {
  String prefix = 'passLevels',
}) {
  final list = passLevelList(context, visits.listed);
  if (list.isEmpty) return context.tr('pass.state.noVisits');
  final known = passGymTierOrder.contains(level);
  final used = known
      ? context
            .tr('$prefix.usedUp')
            .replaceAll('{level}', passLevelName(context, level!))
      : context.tr('$prefix.usedUpHere');
  return '$used ${context.tr('$prefix.still').replaceAll('{list}', list)}';
}

/// "If you check in here, your Luxury visits drop from 2 to 1."
String passDropSentence(
  BuildContext context,
  PassLevelDrop drop, {
  String key = 'passLevels.drop',
}) => context
    .tr(drop.to == 0 ? '${key}None' : key)
    .replaceAll('{level}', passLevelName(context, drop.level))
    .replaceAll('{to}', '${drop.to}')
    .replaceAll('{from}', '${drop.from}');

/// The four levels side by side with "or" between them: a big number over the
/// level's name. At large text, or when a name would not fit, one line each.
class PassLevelCells extends StatelessWidget {
  const PassLevelCells({
    super.key,
    required this.levels,
    this.color,
    this.numberSize = 26,
    this.upTo = false,
  });

  final List<PassLevelLeft> levels;
  final Color? color;
  final double numberSize;

  /// For a pass on sale: "up to" over every number, since a visit at one level
  /// leaves fewer at the others.
  final bool upTo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = color ?? theme.colorScheme.onSurface;
    final or = context.tr('passLevels.or');
    final name = theme.textTheme.bodySmall?.copyWith(color: ink);
    final small = theme.textTheme.labelSmall?.copyWith(
      color: ink.withValues(alpha: 0.75),
    );
    if (MediaQuery.textScalerOf(context).scale(1) > 1.2) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, l) in levels.indexed)
            Text(
              '${i == 0 ? '' : '$or '}'
              '${passLevelVisits(context, l, upTo: upTo)}',
              style: theme.textTheme.bodyMedium?.copyWith(color: ink),
            ),
        ],
      );
    }
    return Semantics(
      container: true,
      label: passLevelList(context, levels, upTo: upTo),
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: upTo
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            for (final (i, l) in levels.indexed) ...[
              if (i > 0)
                Padding(
                  padding: EdgeInsets.only(top: upTo ? 0 : numberSize * 0.4),
                  child: Text(or, style: small),
                ),
              Expanded(
                child: Opacity(
                  opacity: l.left == 0 ? 0.45 : 1,
                  child: Column(
                    children: [
                      if (upTo)
                        Text(
                          context.tr('passLevels.upTo'),
                          maxLines: 1,
                          style: name,
                        ),
                      Text(
                        '${l.left}',
                        key: Key('pass-level-${l.level}'),
                        maxLines: 1,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: ink,
                          fontSize: numberSize,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          passLevelName(context, l.level),
                          maxLines: 1,
                          style: name,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// What a pass on sale gives: any gym, up to so many visits at each level.
class PassLevelOffer extends StatelessWidget {
  const PassLevelOffer({super.key, required this.levels});

  final List<PassLevelLeft> levels;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.tr('passLevels.any'), style: theme.textTheme.bodyMedium),
        const SizedBox(height: FFTokens.spacingSm),
        Text(context.tr('passLevels.monthly'), style: muted),
        const SizedBox(height: 4),
        PassLevelCells(levels: levels, upTo: true),
        const SizedBox(height: 6),
        Text(context.tr('passLevels.mix'), style: muted),
      ],
    );
  }
}

/// On a gym's page, for a member whose every-gym pass is running: how many
/// times they can still come here, and what a visit here takes from a higher
/// level. Nothing for anyone else (the page stays the gym's own).
class GymPassVisitsCard extends StatelessWidget {
  const GymPassVisitsCard({super.key, required this.gym});

  final Gym gym;

  @override
  Widget build(BuildContext context) {
    final data = MemberDataScope.of(context);
    final visits = data.me?.passVisits;
    if (visits == null ||
        data.me?.activeFitflexPass == null ||
        gym.isFreeOnline ||
        !isActiveGym(gym)) {
      return const SizedBox.shrink();
    }
    final level = passLevelOfGym(gym);
    final here = visits.at(level);
    if (here == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    // A gym that counts as another level is not named by it.
    final named = level == passGymTierKey(gym.tier);
    final drop = visits.dropAt(level);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FFCard(
        key: const Key('gym-pass-visits'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.card_membership_outlined,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    here.left == 0
                        ? passUsedUpSentence(
                            context,
                            visits,
                            named ? level : null,
                          )
                        : [
                            if (named) '${passLevelName(context, level)}.',
                            context
                                .tr('passLevels.here')
                                .replaceAll(
                                  '{times}',
                                  passTimes(context, here.left),
                                ),
                          ].join(' '),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
            if (drop != null) ...[
              const SizedBox(height: FFTokens.spacingSm),
              FFAlert(
                key: const Key('gym-pass-drop'),
                message: passDropSentence(context, drop),
                tone: FFAlertTone.warning,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
