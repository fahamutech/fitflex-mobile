import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../router.dart';
import '../../../shared/activity/activity.dart';
import '../../../shared/activity/activity_summary.dart';
import '../../../shared/activity/goal.dart';
import '../../../shared/activity/progress_engine.dart';
import '../../../shared/activity/streaks.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../member_shell.dart';
import 'activity_period_card.dart';
import 'activity_widgets.dart';
import 'challenge_widgets.dart';
import 'goal_widgets.dart';
import 'gym_visit_tile.dart';
import 'health_connect_card.dart';
import 'phone_steps_card.dart';
import 'progress_section.dart';
import 'run_widgets.dart';
import 'workout_widgets.dart';

/// How many recent entries show here; View more opens the full history.
const _recentShown = 3;

/// The Activity tab's Progress section (owner 2026-12-31): what used to be
/// "Today" and "Progress", each thing once. Today first, then the week or
/// month with its goals, the challenge and what was done lately; trends and
/// records wait closed at the end, so the page stays short.
List<Widget> buildActivityProgressSection(
  BuildContext context,
  MemberData data,
  DateTime now,
) {
  final acts = data.activities;
  final hasActivity = acts.isNotEmpty;
  final hasHistory = hasActivity || data.checkins.isNotEmpty;
  // Today's card carries the daily step goal, so the list leaves it out.
  final stepGoal = hasActivity ? dailyStepGoal(data.goals) : null;
  return [
    // Planning lives in Training; only a workout that's on today shows here.
    if (todaysWorkouts(data.workouts, now).isNotEmpty)
      TodayWorkoutCard(data: data, now: now),
    FFSectionTitle(context.tr('activity.today')),
    if (hasActivity)
      _TodayCard(data: data, now: now, stepGoal: stepGoal)
    else
      const ActivityGetStartedCard(),
    const HealthConnectCard(),
    const PhoneStepsCard(),
    const RecordRunButton(),
    // A new member gets ways to start, not a card of zeros.
    if (hasHistory) ...[
      const SizedBox(height: FFTokens.spacingMd),
      ActivityPeriodCard(data: data, now: now),
    ],
    _Goals(data: data, now: now, stepGoal: stepGoal),
    FFSectionTitle(context.tr('activity.currentChallenge')),
    currentChallengeBlock(context, data, now),
    if (hasHistory) _Recent(data: data, now: now),
    if (hasActivity) _TrendsAndRecords(data: data, now: now),
  ];
}

// ── Today ───────────────────────────────────────────────────────────────────

/// Today's steps (with the daily goal and its menu), the other numbers, and
/// the activity streak, which opens every streak.
class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.data,
    required this.now,
    required this.stepGoal,
  });

  final MemberData data;
  final DateTime now;
  final Goal? stepGoal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final s = summarizeDay(data.activities, now);
    final goal = stepGoal;
    final estimated = data.activities.any(
      (a) =>
          a.devicePlatform == DevicePlatform.phoneSensor &&
          (a.distanceKm ?? 0) > 0 &&
          dayOf(a.startedAt) == dayOf(now),
    );
    final cells = <(IconData, String, String)>[
      (
        Icons.straighten,
        formatKm(s.distanceKm),
        context.tr(
          estimated ? 'activity.distanceEstimated' : 'activity.distance',
        ),
      ),
      (
        Icons.timer_outlined,
        '${s.activeMinutes}',
        context.tr('activity.activeMinutes'),
      ),
      (
        Icons.local_fire_department_outlined,
        s.calories == null ? '—' : formatSteps(s.calories!),
        context.tr('activity.calories'),
      ),
      (Icons.timeline, '${s.activityCount}', context.tr('activity.activities')),
      (
        Icons.fitness_center,
        '${s.workoutCount}',
        context.tr('activity.workoutCount'),
      ),
    ];
    // Three across; two at large text.
    final across = MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 2 : 3;
    return FFCard(
      key: const Key('activity-today'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  key: goal == null ? null : const Key('activity-daily-goal'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(
                        goal == null ? 'activity.steps' : 'activity.dailyGoal',
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: FFTokens.spacingXs),
                    Row(
                      children: [
                        Icon(
                          Icons.directions_walk,
                          size: 20,
                          color: cs.primary,
                        ),
                        const SizedBox(width: FFTokens.spacingXs),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              text: formatSteps(s.steps),
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              children: [
                                if (goal != null)
                                  TextSpan(
                                    text:
                                        ' / ${formatSteps(goal.target.round())}',
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                          color: cs.onSurfaceVariant,
                                          fontWeight: FontWeight.w400,
                                        ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (goal != null) GoalMenu(goal: goal),
            ],
          ),
          if (goal != null) ...[
            const SizedBox(height: FFTokens.spacingSm),
            ActivityGoalBar(steps: s.steps, goal: goal.target.round()),
          ],
          const SizedBox(height: FFTokens.spacingMd),
          Wrap(
            runSpacing: FFTokens.spacingMd,
            children: [
              for (final (icon, value, label) in cells)
                FractionallySizedBox(
                  widthFactor: 1 / across,
                  child: Padding(
                    padding: const EdgeInsets.only(right: FFTokens.spacingXs),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(icon, size: 16, color: cs.primary),
                            const SizedBox(width: FFTokens.spacingXs),
                            Flexible(
                              child: Text(
                                value,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          label,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const Divider(height: FFTokens.spacingLg),
          _StreakLine(data: data, now: now),
        ],
      ),
    );
  }
}

/// The activity streak in one line; tap for all of them with their rules.
class _StreakLine extends StatelessWidget {
  const _StreakLine({required this.data, required this.now});

  final MemberData data;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = computeStreak(
      StreakKind.activity,
      today: now,
      activities: data.activities,
    )!;
    return Semantics(
      button: true,
      child: InkWell(
        key: const Key('activity-streak'),
        borderRadius: BorderRadius.circular(FFTokens.radiusMd),
        onTap: () => showFFSheet<void>(
          context,
          title: context.tr('progress.allStreaks'),
          child: Column(
            key: const Key('all-streaks'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final s in memberStreaks(data, now)) StreakCard(streak: s),
            ],
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Icon(
                Icons.local_fire_department,
                color: s.current > 0
                    ? FFTokens.warning500
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: FFTokens.spacingSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      streakText(context, s),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (s.best > 0)
                      Text(
                        context
                            .tr('streak.best')
                            .replaceAll('{n}', '${s.best}'),
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: FFTokens.spacingSm),
              _BesideTitle(
                share: 0.35,
                child: Text(
                  context.tr('progress.allStreaks'),
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// A button next to a section title, kept to under half the screen's width
/// so a long label (Swahili, large text) wraps instead of pushing the row
/// off screen.
class _BesideTitle extends StatelessWidget {
  const _BesideTitle({required this.child, this.share = 0.45});

  final Widget child;

  /// The most of the screen's width it may take.
  final double share;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxWidth: MediaQuery.sizeOf(context).width * share,
    ),
    child: child,
  );
}

// ── Goals ───────────────────────────────────────────────────────────────────

/// The member's goals in one card, plus Add goal. [stepGoal] is on today's
/// card already.
class _Goals extends StatelessWidget {
  const _Goals({required this.data, required this.now, required this.stepGoal});

  final MemberData data;
  final DateTime now;
  final Goal? stepGoal;

  @override
  Widget build(BuildContext context) {
    final goals = [
      for (final g in data.goals)
        if (g.status != GoalStatus.archived && g.id != stepGoal?.id) g,
    ];
    return Column(
      key: const Key('progress-goals'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: FFSectionTitle(
                context.tr(
                  stepGoal == null
                      ? 'progress.currentGoals'
                      : 'progress.otherGoals',
                ),
              ),
            ),
            _BesideTitle(
              child: FFButton(
                key: const Key('goal-add'),
                label: context.tr('progress.addGoal'),
                onPressed: () => showAddGoalSheet(context),
                variant: FFButtonVariant.ghost,
                size: FFButtonSize.sm,
                icon: Icons.add,
                maxLines: 2,
              ),
            ),
          ],
        ),
        if (!data.goalsLoaded)
          const Center(child: FFSpinner(size: 32))
        else if (goals.isNotEmpty)
          FFCard(
            padding: const EdgeInsets.fromLTRB(
              FFTokens.spacingMd,
              FFTokens.spacingXs,
              FFTokens.spacingXs,
              FFTokens.spacingXs,
            ),
            child: Column(
              children: [
                for (final (i, g) in goals.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  Padding(
                    key: Key('goal-${g.id}'),
                    padding: const EdgeInsets.symmetric(
                      vertical: FFTokens.spacingSm,
                    ),
                    child: GoalRow(
                      progress: evaluateGoal(g, data.activities, now),
                      compact: true,
                    ),
                  ),
                ],
              ],
            ),
          )
        else if (stepGoal == null)
          FFEmptyState(
            title: context.tr('progress.noGoals'),
            body: context.tr('progress.noGoalsBody'),
          ),
      ],
    );
  }
}

// ── Recent ──────────────────────────────────────────────────────────────────

class _Recent extends StatelessWidget {
  const _Recent({required this.data, required this.now});

  final MemberData data;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(child: FFSectionTitle(context.tr('activity.recent'))),
          _BesideTitle(
            child: FFButton(
              key: const Key('data-origins-info'),
              label: context.tr('origin.link'),
              onPressed: () => showDataOriginsSheet(context),
              variant: FFButtonVariant.ghost,
              size: FFButtonSize.sm,
              icon: Icons.info_outline,
              maxLines: 2,
            ),
          ),
        ],
      ),
      for (final e in recentTimeline(
        data.activities,
        data.checkins,
        limit: _recentShown,
      ))
        recentEntryTile(e, passNames: data.gymPassNames, now: now),
      Align(
        alignment: Alignment.centerRight,
        child: FFButton(
          key: const Key('activity-view-more'),
          label: context.tr('activity.viewMore'),
          onPressed: () => context.push(AppRoutes.memberActivityHistory),
          variant: FFButtonVariant.ghost,
          size: FFButtonSize.sm,
          icon: Icons.history,
        ),
      ),
    ],
  );
}

// ── Trends and records ──────────────────────────────────────────────────────

/// Trends, the last 28 days, milestones and records in one card. Each row
/// says its main number closed; a tap opens the rest in place.
class _TrendsAndRecords extends StatefulWidget {
  const _TrendsAndRecords({required this.data, required this.now});

  final MemberData data;
  final DateTime now;

  @override
  State<_TrendsAndRecords> createState() => _TrendsAndRecordsState();
}

class _TrendsAndRecordsState extends State<_TrendsAndRecords>
    with AutomaticKeepAliveClientMixin {
  final _open = <String>{};

  /// What was opened stays open after a scroll past the card.
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final acts = widget.data.activities;
    final now = widget.now;
    final byDay = groupByDay(acts);
    final visitDays = {
      for (final m in widget.data.checkInMoments) dayOf(m.at.toLocal()),
    };
    bool active(DateTime d) =>
        isActiveDay(byDay[d], visited: visitDays.contains(d));
    final today = dayOf(now);
    final activeCount = [
      for (var i = 0; i < 28; i++)
        DateTime(today.year, today.month, today.day - i),
    ].where(active).length;
    final milestones = topMilestones(acts);
    final records = personalRecords(acts, today: now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FFSectionTitle(context.tr('progress.trendsRecords')),
        FFCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _row(
                'trends',
                Icons.bar_chart,
                context.tr('progress.trends'),
                context.tr('progress.trendsCaption'),
                () => ActivityTrendsChart(activities: acts, now: now),
              ),
              const Divider(height: 1),
              _row(
                'consistency',
                Icons.calendar_month_outlined,
                context.tr('progress.consistency'),
                context
                    .tr('progress.activeDaysOf')
                    .replaceAll('{n}', '$activeCount'),
                () => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ConsistencyGrid(
                      today: now,
                      isActive: active,
                      cellHeight: 26,
                    ),
                    const SizedBox(height: FFTokens.spacingSm),
                    Text(
                      context.tr('progress.activeDayLegend'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // The line says it all, so there is nothing to open.
              _row(
                'milestones',
                Icons.emoji_events_outlined,
                context.tr('progress.milestones'),
                milestones.isEmpty
                    ? context.tr('progress.noMilestones')
                    : milestones
                          .map((m) => milestoneLabel(context, m))
                          .join(' · '),
                null,
              ),
              const Divider(height: 1),
              _row(
                'records',
                Icons.star_outline,
                context.tr('progress.records'),
                records.isEmpty
                    ? context.tr('progress.noRecords')
                    : records.longestRun == null
                    ? context.tr('progress.recordsCaption')
                    : '${context.tr('record.longestRun')}: '
                          '${formatKm(records.longestRun!.distanceKm!)}',
                records.isEmpty ? null : () => _RecordsList(records: records),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(
    String id,
    IconData icon,
    String title,
    String line,
    Widget Function()? body,
  ) {
    final theme = Theme.of(context);
    final open = body != null && _open.contains(id);
    final head = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FFTokens.spacingMd,
        vertical: FFTokens.spacingMd - 2,
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: theme.colorScheme.primary),
          const SizedBox(width: FFTokens.spacingMd - 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(line, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          if (body != null)
            Icon(
              open ? Icons.expand_less : Icons.expand_more,
              color: theme.colorScheme.onSurfaceVariant,
            ),
        ],
      ),
    );
    return Column(
      key: Key('progress-$id'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (body == null)
          head
        else
          Semantics(
            button: true,
            expanded: open,
            child: InkWell(
              key: Key('progress-$id-toggle'),
              onTap: () => setState(() {
                if (!_open.remove(id)) _open.add(id);
              }),
              child: head,
            ),
          ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FFTokens.spacingMd,
              0,
              FFTokens.spacingMd,
              FFTokens.spacingMd,
            ),
            child: body(),
          ),
      ],
    );
  }
}

class _RecordsList extends StatelessWidget {
  const _RecordsList({required this.records});

  final PersonalRecords records;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fmt = DateFormat('d MMM');
    final r = records;
    final min = context.tr('activity.min');
    final rows = <(String, String, String)>[
      if (r.longestRun case final run?)
        (
          context.tr('record.longestRun'),
          formatKm(run.distanceKm!),
          fmt.format(run.startedAt.toLocal()),
        ),
      if (r.mostStepsDay case final day?)
        (
          context.tr('record.mostSteps'),
          formatSteps(day.steps),
          fmt.format(day.day),
        ),
      if (r.longestWorkout case final w?)
        (
          context.tr('record.longestWorkout'),
          '${w.durationMinutes} $min',
          '${activityTypeLabel(context, w.type)} · '
              '${fmt.format(w.startedAt.toLocal())}',
        ),
      if (r.bestWeek case final week?)
        (
          context.tr('record.bestWeek'),
          '${formatSteps(week.activeMinutes)} $min',
          context
              .tr('progress.weekOf')
              .replaceAll('{date}', fmt.format(week.window.start)),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('progress.recordsCaption'),
          style: theme.textTheme.bodySmall,
        ),
        for (final (label, value, sub) in rows)
          Padding(
            padding: const EdgeInsets.only(top: FFTokens.spacingSm),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: theme.textTheme.bodyMedium),
                      Text(sub, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: FFTokens.spacingSm),
                Text(
                  value,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
