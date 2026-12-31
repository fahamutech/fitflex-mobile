import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../shared/activity/activity.dart';
import '../../../shared/activity/activity_config.dart';
import '../../../shared/activity/activity_summary.dart';
import '../../../shared/activity/progress_engine.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/models.dart';
import '../member_shell.dart';
import 'activity_widgets.dart' show formatKm, formatSteps;
import 'progress_section.dart'
    show comparePeriods, periodTrend, periodTrendLabel;

/// Whether [day] counts as an active day on the Activity tab: a workout or
/// 30+ active minutes, or a gym check-in. Home's week card counts the same
/// way. Minutes, steps, distance, goals and streaks stay with logged
/// activity only.
bool isActiveDay(DaySummary? day, {required bool visited}) =>
    visited || (day?.countsForStreak ?? false);

/// One period's numbers on the Activity tab, from the DS v1.0 Activity
/// board: Week / Month / Year, six tiles and a bar chart with lime bars on
/// active days. Week and month say how they compare with the same stretch
/// of the period before.
///
/// The shell holds only the last [activityHistoryDays] days of activity and
/// the newest check-ins, so the first look at Year fetches the rest of it.
class ActivityPeriodCard extends StatefulWidget {
  const ActivityPeriodCard({super.key, required this.data, required this.now});

  final MemberData data;
  final DateTime now;

  @override
  State<ActivityPeriodCard> createState() => _ActivityPeriodCardState();
}

class _Bucket {
  _Bucket(this.label, this.value, this.active);
  final String label;
  final int value;
  final bool active;
}

/// What the year needs beyond what the shell holds.
typedef _YearRest = ({
  int year,
  DateTime loadedFrom,
  List<Activity> activities,
  List<CheckIn> checkIns,
});

class _ActivityPeriodCardState extends State<ActivityPeriodCard>
    with AutomaticKeepAliveClientMixin {
  String _period = 'week';
  _YearRest? _year;
  bool _yearFailed = false;
  bool _yearLoading = false;

  /// The chosen period outlives a scroll past the card.
  @override
  bool get wantKeepAlive => true;

  static const _dayKeys = [
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'saturday',
    'sunday',
  ];

  void _choose(String period) {
    setState(() => _period = period);
    if (period == 'year' && _year?.year != widget.now.year) _loadYear();
  }

  Future<void> _loadYear() async {
    if (_yearLoading) return;
    final scope = AppScope.of(context);
    final userId = scope.auth.user?['id']?.toString() ?? '';
    final today = dayOf(widget.now);
    final start = DateTime(today.year);
    final loadedFrom = DateTime(
      today.year,
      today.month,
      today.day - activityHistoryDays + 1,
    );
    setState(() {
      _yearLoading = true;
      _yearFailed = false;
    });
    try {
      // The same window size as Activity history, so no request asks the
      // server for more than it already serves.
      final windows = <PeriodWindow>[
        PeriodWindow(
          loadedFrom.isBefore(start) ? start : loadedFrom,
          today.add(const Duration(days: 1)),
        ),
      ];
      while (windows.last.start.isAfter(start)) {
        final to = windows.last.start;
        final from = DateTime(to.year, to.month, to.day - activityHistoryDays);
        windows.add(PeriodWindow(from.isBefore(start) ? start : from, to));
      }
      final (activities, checkIns) = await (
        Future.wait([
          for (final w in windows.skip(1))
            scope.activity.getActivities(
              userId: userId,
              from: w.start,
              to: w.end,
            ),
        ]),
        Future.wait([
          for (final w in windows)
            scope.api.myCheckins(from: w.start, to: w.end),
        ]),
      ).wait;
      if (!mounted) return;
      setState(() {
        _yearLoading = false;
        _year = (
          year: today.year,
          loadedFrom: loadedFrom,
          activities: [for (final a in activities) ...a],
          checkIns: [
            for (final rows in checkIns)
              for (final c in rows.whereType<Map<String, dynamic>>())
                CheckIn.fromJson(c),
          ],
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _yearLoading = false;
        _yearFailed = true;
      });
    }
  }

  /// The member's activities for the chosen period: for the year, what was
  /// fetched here goes under what the shell holds (and keeps fresh).
  List<Activity> _activities() {
    final held = widget.data.activities;
    final rest = _year;
    if (_period != 'year' || rest == null) return held;
    final known = {for (final a in held) a.id};
    return [
      ...held,
      for (final a in rest.activities)
        if (!known.contains(a.id) &&
            a.startedAt.toLocal().isBefore(rest.loadedFrom))
          a,
    ];
  }

  /// The day of every gym visit, one entry a visit.
  List<DateTime> _visits() {
    final held = widget.data.checkins;
    final known = {for (final c in held) c.id};
    return [
      for (final c in [
        ...held,
        if (_period == 'year' && _year != null)
          for (final c in _year!.checkIns)
            if (!known.contains(c.id)) c,
      ])
        if (DateTime.tryParse(c.timestamp) case final at?) dayOf(at.toLocal()),
    ];
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final waiting = _period == 'year' && _year?.year != widget.now.year;
    return Column(
      key: const Key('activity-period'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FFSegmented(
          key: const Key('activity-period-tabs'),
          value: _period,
          options: [
            ('week', context.tr('activity.period.week')),
            ('month', context.tr('activity.period.month')),
            ('year', context.tr('activity.period.year')),
          ],
          onChanged: _choose,
        ),
        const SizedBox(height: FFTokens.spacingSm),
        if (waiting && _yearFailed)
          FFEmptyState(
            key: const Key('activity-year-failed'),
            title: context.tr('activity.historyLoadFailed'),
            action: FFButton(
              key: const Key('activity-year-retry'),
              label: context.tr('home.retry'),
              onPressed: _loadYear,
              variant: FFButtonVariant.secondary,
              size: FFButtonSize.sm,
            ),
          )
        else if (waiting)
          const Padding(
            key: Key('activity-year-loading'),
            padding: EdgeInsets.all(FFTokens.spacingXl),
            child: Center(child: FFSpinner(size: 32)),
          )
        else
          ..._numbers(context),
      ],
    );
  }

  List<Widget> _numbers(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final now = widget.now;
    final today = dayOf(now);
    final activities = _activities();
    final visits = _visits();
    final visitDays = visits.toSet();
    final byDay = groupByDay(activities);
    bool isActive(DateTime d) =>
        isActiveDay(byDay[d], visited: visitDays.contains(d));

    final year = _period == 'year';
    final (start, previousStart) = switch (_period) {
      'month' => (monthStart(now), DateTime(now.year, now.month - 1)),
      'year' => (DateTime(now.year), DateTime(now.year - 1)),
      _ => (
        weekStart(now),
        DateTime(now.year, now.month, now.day - (now.weekday - 1) - 7),
      ),
    };
    final c = comparePeriods(activities, start, previousStart, now);
    int activeDays(PeriodWindow w) {
      var n = 0;
      for (
        var d = w.start;
        d.isBefore(w.end);
        d = DateTime(d.year, d.month, d.day + 1)
      ) {
        if (isActive(d)) n++;
      }
      return n;
    }

    int visitsIn(PeriodWindow w) => visits.where(w.contains).length;

    final cur = c.current;
    final prev = c.previous;
    final days = activeDays(cur.window);
    Widget tile(
      String id,
      String label,
      String shown,
      num value,
      num before, {
      bool dark = false,
    }) => _Tile(
      key: Key('activity-stat-$id'),
      value: shown,
      label: label,
      dark: dark,
      // The year before isn't loaded, so a year has nothing to compare with.
      direction: year ? null : periodTrend(value, before),
      trend: year ? null : periodTrendLabel(context, value, before),
    );
    final tiles = [
      tile(
        'days',
        context.tr('activity.stat.activeDays'),
        '$days',
        days,
        year ? 0 : activeDays(prev.window),
        dark: true,
      ),
      tile(
        'visits',
        context.tr('activity.stat.visits'),
        '${visitsIn(cur.window)}',
        visitsIn(cur.window),
        visitsIn(prev.window),
      ),
      tile(
        'minutes',
        context.tr('activity.stat.minutes'),
        formatSteps(cur.activeMinutes),
        cur.activeMinutes,
        prev.activeMinutes,
      ),
      tile(
        'workouts',
        context.tr('activity.workoutCount'),
        '${cur.workouts}',
        cur.workouts,
        prev.workouts,
      ),
      tile(
        'steps',
        context.tr('activity.steps'),
        formatSteps(cur.steps),
        cur.steps,
        prev.steps,
      ),
      tile(
        'distance',
        context.tr('activity.distance'),
        formatKm(cur.distanceKm),
        cur.distanceKm,
        prev.distanceKm,
      ),
    ];
    // Three across; two at large text, so no label is cut.
    final across = MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 2 : 3;

    return [
      if (!year)
        Padding(
          padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
          child: Text(
            context.tr(
              _period == 'month'
                  ? 'progress.vsLastMonth'
                  : 'progress.vsLastWeek',
            ),
            style: theme.textTheme.bodySmall,
          ),
        ),
      for (var i = 0; i < tiles.length; i += across)
        Padding(
          padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = i; j < i + across; j++) ...[
                  if (j > i) const SizedBox(width: FFTokens.spacingSm),
                  Expanded(child: tiles[j]),
                ],
              ],
            ),
          ),
        ),
      FFCard(
        key: const Key('activity-chart'),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              // Year bars count days; the others count minutes.
              context.tr(
                year ? 'activity.stat.activeDays' : 'activity.stat.minutes',
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: FFTokens.spacingSm),
            Semantics(
              label: context
                  .tr('activity.chart.summary')
                  .replaceAll('{n}', '$days'),
              child: ExcludeSemantics(
                child: _Bars(
                  buckets: _buckets(context, start, today, byDay, isActive),
                  dense: _period == 'month',
                  inactive: cs.surfaceContainerHighest,
                  labelColor: cs.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: FFTokens.spacingSm),
            Text(
              context.tr('progress.activeDayRule'),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    ];
  }

  List<_Bucket> _buckets(
    BuildContext context,
    DateTime start,
    DateTime today,
    Map<DateTime, DaySummary> byDay,
    bool Function(DateTime) isActive,
  ) {
    if (_period == 'year') {
      return [
        for (var m = 1; m <= 12; m++)
          () {
            var n = 0;
            for (
              var d = DateTime(today.year, m);
              d.month == m && !d.isAfter(today);
              d = DateTime(d.year, d.month, d.day + 1)
            ) {
              if (isActive(d)) n++;
            }
            return _Bucket('$m', n, n > 0);
          }(),
      ];
    }
    final month = _period == 'month';
    final sw = FFLocaleScope.of(context).locale.languageCode == 'sw';
    String dayLetter(int weekday) {
      final s = context.tr('cal.day.${_dayKeys[weekday - 1]}');
      return sw ? s : s.substring(0, 1);
    }

    final length = month ? DateTime(start.year, start.month + 1, 0).day : 7;
    return [
      for (var i = 0; i < length; i++)
        () {
          final d = DateTime(start.year, start.month, start.day + i);
          return _Bucket(
            !month
                ? dayLetter(d.weekday)
                : i == 0 || d.day % 7 == 0
                ? '${d.day}'
                : '',
            byDay[d]?.activeMinutes ?? 0,
            !d.isAfter(today) && isActive(d),
          );
        }(),
    ];
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.value,
    required this.label,
    this.dark = false,
    this.direction,
    this.trend,
  });

  final String value;
  final String label;
  final bool dark;

  /// Against the period before; null when there is nothing to compare.
  final FFTrendDirection? direction;
  final String? trend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = dark ? FFTokens.ink : theme.colorScheme.surface;
    final number = dark ? FFTokens.volt : theme.colorScheme.onSurface;
    final muted = dark
        ? const Color(0xFFC9D3CD)
        : theme.colorScheme.onSurfaceVariant;
    return Semantics(
      label: trend == null ? '$label: $value' : '$label: $value, $trend',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(FFTokens.radiusXl),
            boxShadow: dark || theme.brightness == Brightness.dark
                ? null
                : [
                    BoxShadow(
                      color: FFTokens.ink.withValues(alpha: 0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: number,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
              if (trend != null) ...[
                const Spacer(),
                const SizedBox(height: FFTokens.spacingXs),
                Text(
                  '${switch (direction) {
                    FFTrendDirection.up => '\u2191',
                    FFTrendDirection.down => '\u2193',
                    _ => '\u2014',
                  }} $trend',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: dark ? FFTokens.volt : muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars({
    required this.buckets,
    required this.dense,
    required this.inactive,
    required this.labelColor,
  });

  final List<_Bucket> buckets;
  final bool dense;
  final Color inactive;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    final peak = buckets.fold<int>(1, (m, b) => b.value > m ? b.value : m);
    const chart = 80.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final b in buckets)
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: dense ? 1 : 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: b.active
                        ? (chart * (b.value / peak)).clamp(12.0, chart)
                        : 6,
                    decoration: BoxDecoration(
                      color: b.active ? FFTokens.volt : inactive,
                      borderRadius: BorderRadius.circular(dense ? 3 : 8),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 14,
                    child: OverflowBox(
                      maxWidth: 24,
                      child: Text(
                        b.label,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, color: labelColor),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
