// The Activity tab with "Today" and "Progress" in one section (owner
// 2026-12-31, lib/shared/activity_merged_flag.dart).

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/screens/member/member_shell.dart';
import 'package:fitflexmobile/screens/member/widgets/training_widgets.dart';
import 'package:fitflexmobile/shared/activity/activity.dart';
import 'package:fitflexmobile/shared/activity/goal.dart';
import 'package:fitflexmobile/shared/activity/goal_repository.dart';
import 'package:fitflexmobile/shared/activity/mock/mock_activity_provider.dart';
import 'package:fitflexmobile/shared/activity/training_plan.dart';
import 'package:fitflexmobile/shared/activity_merged_flag.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/design_tokens.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wednesday evening.
final _now = DateTime(2026, 9, 23, 20);

DateTime _day(int ago, [int hour = 7]) => DateTime(2026, 9, 23 - ago, hour);

Activity _act(
  int ago, {
  ActivityType type = ActivityType.running,
  int minutes = 40,
  double? km,
  int? steps,
}) => Activity(
  id: 'a$ago',
  userId: 'u1',
  type: type,
  source: ActivitySource.fitflex,
  startedAt: _day(ago),
  durationMinutes: minutes,
  activeMinutes: minutes,
  distanceKm: km,
  steps: steps,
);

CheckIn _visit(String id, DateTime at) => CheckIn(
  id: id,
  memberId: 'u1',
  timestamp: at.toIso8601String(),
  gymTier: 'standard',
);

Goal _goal(
  String id,
  GoalType type,
  num target,
  GoalPeriod period, {
  GoalCreatorType by = GoalCreatorType.member,
  String? name,
}) => Goal(
  id: id,
  userId: 'u1',
  type: type,
  target: target,
  period: period,
  startDate: DateTime(2026, 8),
  createdByType: by,
  createdByName: name,
);

MemberData _data({
  List<Activity> activities = const [],
  List<CheckIn> checkins = const [],
  List<Goal> goals = const [],
}) => MemberData()
  ..activities = activities
  ..checkins = checkins
  ..goals = goals
  ..activityLoaded = true
  ..goalsLoaded = true
  ..workoutsLoaded = true
  ..trainingLoaded = true
  ..challengesLoaded = true;

/// Today a 5 km run with 6,240 steps, activity on Tuesday, a gym visit and
/// nothing logged on Monday; the same Monday to Wednesday last week had one
/// 40-minute run.
MemberData _member() => _data(
  activities: [
    _act(0, km: 5, steps: 6240),
    _act(1, type: ActivityType.strength),
    _act(8, km: 4),
    _act(20, km: 4),
  ],
  checkins: [_visit('v1', _day(2, 18))],
  goals: [
    _goal('steps', GoalType.steps, 8000, GoalPeriod.day),
    _goal('workouts', GoalType.workouts, 4, GoalPeriod.week),
    _goal(
      'km',
      GoalType.distanceKm,
      50,
      GoalPeriod.month,
      by: GoalCreatorType.trainer,
      name: 'Neema',
    ),
  ],
);

class _Api extends ApiClient {
  _Api({this.fail = false});

  bool fail;
  final asked = <(DateTime?, DateTime?)>[];

  @override
  Future<List<dynamic>> myCheckins({DateTime? from, DateTime? to}) async {
    asked.add((from, to));
    if (fail) throw Exception('offline');
    return [
      if (from != null &&
          !from.isAfter(DateTime(2026, 2, 10)) &&
          to!.isAfter(DateTime(2026, 2, 10)))
        <String, dynamic>{
          'id': 'feb',
          'memberId': 'u1',
          'timestamp': DateTime(2026, 2, 10, 18).toIso8601String(),
          'gymTier': 'standard',
        },
    ];
  }
}

class _History extends MockActivityProvider {
  final asked = <(DateTime, DateTime)>[];

  @override
  Future<List<Activity>> getActivities({
    required DateTime from,
    required DateTime to,
    String userId = '',
  }) async {
    asked.add((from, to));
    final at = DateTime(2026, 3, 5, 7);
    return [
      if (!at.isBefore(from) && at.isBefore(to))
        Activity(
          id: 'march',
          userId: 'u1',
          type: ActivityType.running,
          source: ActivitySource.fitflex,
          startedAt: at,
          durationMinutes: 60,
          activeMinutes: 60,
        ),
    ];
  }
}

Future<void> _pump(
  WidgetTester tester,
  MemberData data, {
  String section = 'overview',
  String lang = 'en',
  double textScale = 1,
  Size size = const Size(390, 844),
  ApiClient? api,
  _History? history,
  Widget? child,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final client = api ?? _Api();
  await tester.pumpWidget(
    AppScope(
      api: client,
      auth: AuthState(client),
      goalRepository: LocalGoalRepository(clock: () => _now),
      activityProvider: history,
      child: FFLocaleScope(
        notifier: FFLocale()..set(Locale(lang)),
        child: MaterialApp(
          theme: buildTheme(),
          locale: Locale(lang),
          supportedLocales: const [Locale('en'), Locale('sw')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: app!,
          ),
          home: Scaffold(
            body: MemberDataScope(
              data: data,
              child:
                  child ??
                  MemberActivityTab(now: _now, initialSection: section),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(
    f,
    250,
    scrollable: find
        .descendant(
          of: find.byKey(const Key('activity-scroll')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.ensureVisible(f);
  await tester.pump();
}

/// The text inside the tile keyed activity-stat-[id].
Finder _inTile(String id, String text) => find.descendant(
  of: find.byKey(Key('activity-stat-$id')),
  matching: find.text(text),
);

void main() {
  setUp(() => debugActivityProgressMergedOverride = true);
  tearDown(() {
    debugActivityProgressMergedOverride = null;
    FFLocale().set(const Locale('en'));
  });

  testWidgets('one section, called Progress, and the old link opens it', (
    tester,
  ) async {
    await _pump(tester, _member(), section: 'progress');
    Finder section(String label) => find.descendant(
      of: find.byKey(const Key('activity-sections')),
      matching: find.text(label),
    );
    expect(section('Progress'), findsOneWidget);
    expect(section('Training'), findsOneWidget);
    expect(section('Challenges'), findsOneWidget);
    expect(section('Today'), findsNothing);
    expect(find.byKey(const Key('activity-today')), findsOneWidget);
  });

  testWidgets('each thing shows once', (tester) async {
    // Tall enough to hold the whole page.
    await _pump(tester, _member(), size: const Size(390, 4000));
    expect(find.byKey(const Key('activity-period')), findsOneWidget);
    expect(find.byKey(const Key('progress-weekly')), findsNothing);
    expect(find.byKey(const Key('progress-monthly')), findsNothing);
    expect(find.byKey(const Key('activity-streak')), findsOneWidget);
    expect(find.byKey(const Key('progress-streaks')), findsNothing);
    // The daily step goal is on today's card, with its menu, and not in the
    // list of goals.
    expect(find.text('Daily step goal'), findsOneWidget);
    expect(find.byKey(const Key('goal-menu-steps')), findsOneWidget);
    expect(find.byKey(const Key('goal-steps')), findsNothing);
    expect(find.text('Other goals'), findsOneWidget);
    expect(find.byKey(const Key('goal-workouts')), findsOneWidget);
    expect(find.textContaining('Assigned by Neema'), findsOneWidget);
    // Three recent entries, then the way to the rest.
    expect(find.byKey(const Key('activity-view-more')), findsOneWidget);
    expect(find.byKey(const Key('activity-a0')), findsOneWidget);
    expect(find.byKey(const Key('visit-v1')), findsOneWidget);
    expect(find.byKey(const Key('activity-a8')), findsNothing);
  });

  testWidgets('a gym visit counts as an active day, not as minutes', (
    tester,
  ) async {
    await _pump(tester, _member(), size: const Size(390, 4000));
    // Monday (visit only), Tuesday and Wednesday.
    expect(_inTile('days', '3'), findsOneWidget);
    expect(_inTile('visits', '1'), findsOneWidget);
    expect(_inTile('minutes', '80'), findsOneWidget);
    expect(_inTile('workouts', '2'), findsOneWidget);
    expect(_inTile('steps', '6,240'), findsOneWidget);
    expect(_inTile('distance', '5.0 km'), findsOneWidget);
    // Against the same Monday to Wednesday last week.
    expect(_inTile('days', '↑ +200%'), findsOneWidget);
    expect(_inTile('minutes', '↑ +100%'), findsOneWidget);
    expect(_inTile('visits', '↑ new'), findsOneWidget);
    // The streak keeps its own rule: logged activity only.
    expect(find.text('2-day activity streak'), findsOneWidget);
    expect(find.text('Active on 5 of the last 28 days'), findsOneWidget);
  });

  testWidgets('Month compares with the month before', (tester) async {
    await _pump(tester, _member(), size: const Size(390, 4000));
    await tester.tap(find.text('Month'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Compared with this time last month'), findsOneWidget);
    expect(_inTile('days', '5'), findsOneWidget);
    expect(_inTile('minutes', '160'), findsOneWidget);
  });

  testWidgets('Year fetches what the app does not hold, once', (tester) async {
    final api = _Api();
    final history = _History();
    await _pump(
      tester,
      _member(),
      size: const Size(390, 4000),
      api: api,
      history: history,
    );
    expect(history.asked, isEmpty);
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    // From 1 January, without gaps, up to what the shell holds.
    final windows = [...history.asked]..sort((a, b) => a.$1.compareTo(b.$1));
    expect(windows.first.$1, DateTime(2026));
    expect(windows.last.$2, DateTime(2026, 6, 25));
    for (var i = 1; i < windows.length; i++) {
      expect(windows[i].$1, windows[i - 1].$2);
    }
    // 4 days logged + 5 March, and visits on Monday and 10 February.
    expect(_inTile('days', '7'), findsOneWidget);
    expect(_inTile('visits', '2'), findsOneWidget);
    expect(_inTile('minutes', '220'), findsOneWidget);
    // Nothing to compare a year with.
    expect(find.textContaining('Compared with'), findsNothing);
    expect(find.textContaining('%', findRichText: true), findsWidgets);
    expect(
      find.descendant(
        of: find.byKey(const Key('activity-period')),
        matching: find.textContaining('%'),
      ),
      findsNothing,
    );

    final calls = history.asked.length;
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    expect(history.asked, hasLength(calls));
  });

  testWidgets('a year that fails to load says so and can be retried', (
    tester,
  ) async {
    final api = _Api(fail: true);
    await _pump(
      tester,
      _member(),
      size: const Size(390, 4000),
      api: api,
      history: _History(),
    );
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('activity-year-failed')), findsOneWidget);
    expect(find.byKey(const Key('activity-stat-days')), findsNothing);
    api.fail = false;
    await tester.tap(find.byKey(const Key('activity-year-retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('activity-year-failed')), findsNothing);
    expect(_inTile('days', '7'), findsOneWidget);
  });

  testWidgets('All streaks opens every streak with its rule', (tester) async {
    await _pump(tester, _member());
    await _scrollTo(tester, find.byKey(const Key('activity-streak')));
    await tester.tap(find.byKey(const Key('activity-streak')));
    await tester.pumpAndSettle();
    for (final kind in ['activity', 'workout', 'goal', 'gymAttendance']) {
      expect(find.byKey(Key('streak-$kind')), findsOneWidget, reason: kind);
    }
    expect(find.textContaining('Weeks with 2 or more'), findsOneWidget);
  });

  testWidgets('trends and records wait closed, and open in place', (
    tester,
  ) async {
    await _pump(tester, _member(), size: const Size(390, 5000));
    expect(find.byKey(const Key('progress-trend-metric')), findsNothing);
    expect(find.text('Longest run: 5.0 km'), findsOneWidget);
    for (final id in ['trends', 'consistency', 'records']) {
      await tester.tap(find.byKey(Key('progress-$id-toggle')));
      await tester.pump();
    }
    expect(find.byKey(const Key('progress-trend-metric')), findsOneWidget);
    expect(
      find.text(
        'Filled days had a workout, 30+ active minutes or a gym visit.',
      ),
      findsOneWidget,
    );
    expect(find.text('Most steps in a day'), findsOneWidget);
    await tester.tap(find.byKey(const Key('progress-records-toggle')));
    await tester.pump();
    expect(find.text('Most steps in a day'), findsNothing);
  });

  testWidgets('a new member gets ways to start, not zeros', (tester) async {
    await _pump(tester, _data(), size: const Size(390, 4000));
    expect(find.byKey(const Key('activity-get-started')), findsOneWidget);
    expect(find.text('No goals yet'), findsOneWidget);
    expect(find.byKey(const Key('activity-no-challenge')), findsOneWidget);
    expect(find.byKey(const Key('activity-period')), findsNothing);
    expect(find.byKey(const Key('activity-view-more')), findsNothing);
    expect(find.byKey(const Key('progress-records')), findsNothing);
  });

  testWidgets('a member with only gym visits sees them, and all goals', (
    tester,
  ) async {
    await _pump(
      tester,
      _data(
        checkins: [_visit('v1', _day(2, 18))],
        goals: [_goal('steps', GoalType.steps, 8000, GoalPeriod.day)],
      ),
      size: const Size(390, 4000),
    );
    expect(_inTile('visits', '1'), findsOneWidget);
    expect(_inTile('days', '1'), findsOneWidget);
    expect(find.byKey(const Key('visit-v1')), findsOneWidget);
    // Today's card isn't there to carry the step goal, so the list does.
    expect(find.text('Current goals'), findsOneWidget);
    expect(find.byKey(const Key('goal-steps')), findsOneWidget);
  });

  testWidgets('Training says what was skipped or missed', (tester) async {
    await _pump(
      tester,
      MemberData(),
      child: Builder(
        builder: (context) => ListView(
          children: [
            TrainingPlanCard(
              data: _data()
                ..trainingPlan = TrainingPlan(
                  id: 'p1',
                  name: 'Strong start',
                  goal: 'general_fitness',
                  durationWeeks: 4,
                  daysPerWeek: 3,
                  sessionMinutes: 45,
                  startDate: DateTime(2026, 9, 7),
                  endDate: DateTime(2026, 10, 4),
                  weeks: const [],
                  sessions: 12,
                  completed: 3,
                  skipped: 1,
                  missed: 2,
                  currentWeek: 3,
                ),
              now: _now,
            ),
          ],
        ),
      ),
    );
    expect(find.byKey(const Key('training-not-done')), findsOneWidget);
  });

  for (final lang in ['en', 'sw']) {
    for (final (size, scale) in [
      (const Size(390, 844), 1.0),
      (const Size(320, 640), 1.0),
      (const Size(320, 640), 2.0),
      (const Size(1000, 800), 1.0),
    ]) {
      testWidgets('fits at $size, text x$scale ($lang)', (tester) async {
        await _pump(
          tester,
          _member(),
          lang: lang,
          size: size,
          textScale: scale,
        );
        for (final id in ['trends', 'consistency', 'records']) {
          await _scrollTo(tester, find.byKey(Key('progress-$id-toggle')));
          await tester.tap(find.byKey(Key('progress-$id-toggle')));
          await tester.pump();
        }
        expect(tester.takeException(), isNull);
        expect(find.textContaining('SW:Pending'), findsNothing);
      });
    }
  }

  testWidgets('off: Today and Progress stay two sections', (tester) async {
    debugActivityProgressMergedOverride = false;
    await _pump(tester, _member(), section: 'progress');
    expect(find.text('Today'), findsOneWidget);
    expect(find.byKey(const Key('progress-weekly')), findsOneWidget);
  });
}
