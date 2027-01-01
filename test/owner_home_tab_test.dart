import 'dart:io';

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/screens/owner/owner_shell.dart';
import 'package:fitflexmobile/screens/owner/widgets/owner_action_grid.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/cash_book/cash_book_flag.dart';
import 'package:fitflexmobile/shared/design_tokens.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/light_system_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(
  WidgetTester tester,
  DateTime now, {
  List<String>? staffAccess,
}) async {
  tester.view.physicalSize = const Size(1080, 4800);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final data = OwnerData()
    ..ownerGyms = [
      {'id': 'g1', 'name': 'Mikocheni Fitness'},
    ]
    ..activeGymId = 'g1'
    ..me = {
      'user': {
        'userType': staffAccess == null ? 'gym_operator' : 'gym_staff',
        'aclPermissions': staffAccess ?? <String>[],
      },
    }
    ..dashboard = {
      'totalMembers': 12,
      'periodVisits': 30,
      'prevPeriodVisits': 20,
      'periodMembers': 4,
      'prevPeriodMembers': 4,
      'directMembers': 5,
      'fitflexMembers': 7,
      'chartSeries': [
        {'label': 'W1', 'direct': 2, 'fitflex': 3},
        {'label': 'W2', 'direct': 5, 'fitflex': 7},
      ],
    };
  final api = ApiClient();
  await tester.pumpWidget(
    AppScope(
      api: api,
      auth: AuthState(api),
      child: FFLocaleScope(
        notifier: FFLocale(),
        child: MaterialApp(
          theme: buildTheme(),
          supportedLocales: const [Locale('en'), Locale('sw')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: OwnerDataScope(
              data: data,
              child: OwnerHomeTab(now: now),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() async {
    final family = kLightSystemUi ? 'Plus Jakarta Sans' : 'Inter';
    final file = kLightSystemUi ? 'PlusJakartaSans' : 'Inter';
    final loader = FontLoader(family);
    for (final weight in [400, 500, 600, 700]) {
      loader.addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/$file-$weight.ttf').readAsBytesSync(),
          ),
        ),
      );
    }
    await loader.load();
  });

  testWidgets('greeting follows the time of day, not always morning', (
    tester,
  ) async {
    await _pump(tester, DateTime(2026, 10, 12, 20));
    expect(find.textContaining('Good evening'), findsOneWidget);
    expect(find.textContaining('Good morning'), findsNothing);
    expect(find.text('Mikocheni Fitness'), findsOneWidget);
  });

  testWidgets('check-in leads, then every action tile, then the numbers', (
    tester,
  ) async {
    await _pump(tester, DateTime(2026, 10, 12, 9));
    expect(find.textContaining('Good morning'), findsOneWidget);
    double top(Key k) => tester.getTopLeft(find.byKey(k)).dy;
    final order = [
      top(const Key('owner-checkin-primary')),
      top(const Key('owner-challenges')),
      top(const Key('owner-card-checkins')),
    ];
    expect(order, [...order]..sort());
    // Shop is a bottom tab now; Trainers is reached from Home.
    expect(find.text('Trainers'), findsOneWidget);
    expect(find.text('Shop'), findsNothing);
    // The grow-your-gym promo (a dead end) is gone.
    expect(find.byIcon(Icons.trending_up), findsNothing);
  });

  testWidgets('trend chips show one arrow, not two', (tester) async {
    await _pump(tester, DateTime(2026, 10, 12, 9));
    final labels = [
      for (final w in tester.widgetList<Text>(find.byType(Text)))
        if ((w.data ?? w.textSpan?.toPlainText() ?? '').contains(
          'vs prev period',
        ))
          w.data ?? w.textSpan!.toPlainText(),
    ];
    expect(labels, isNotEmpty);
    for (final l in labels) {
      expect(RegExp(r'[↑↓→].*[↑↓→]').hasMatch(l), isFalse, reason: l);
    }
  });

  group('action tiles', () {
    final now = DateTime(2026, 12, 31, 9);
    Map<double, int> rows(WidgetTester tester) {
      final byTop = <double, int>{};
      for (final a
          in tester
              .widget<OwnerActionGrid>(find.byType(OwnerActionGrid))
              .actions) {
        final top = tester.getTopLeft(find.byKey(a.key)).dy.roundToDouble();
        byTop[top] = (byTop[top] ?? 0) + 1;
      }
      return byTop;
    }

    void expectWholeNames(WidgetTester tester) {
      for (final p in tester.renderObjectList<RenderParagraph>(
        find.descendant(
          of: find.byType(OwnerActionGrid),
          matching: find.byType(RichText),
        ),
      )) {
        expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
      }
    }

    testWidgets('messages, challenges and groups are tiles, not a list below', (
      tester,
    ) async {
      await _pump(tester, now);
      expect(find.text('Messages'), findsOneWidget);
      expect(find.text('Challenges'), findsOneWidget);
      expect(find.text('Groups'), findsOneWidget);
      expect(find.byType(ListTile), findsNothing);
      // Screen readers still hear the full name.
      expect(find.bySemanticsLabel('Messages to members'), findsOneWidget);
    });

    testWidgets('staff see only what they have access to', (tester) async {
      await _pump(tester, now, staffAccess: ['members']);
      expect(find.byKey(const Key('owner-earnings')), findsOneWidget);
      expect(find.byKey(const Key('owner-members')), findsOneWidget);
      expect(find.byKey(const Key('owner-challenges')), findsOneWidget);
      expect(find.byKey(const Key('owner-groups')), findsOneWidget);
      expect(find.byKey(const Key('owner-communications')), findsNothing);
      expect(find.byKey(const Key('owner-trainers')), findsNothing);
      expect(find.byKey(const Key('owner-rewards-action')), findsNothing);
    });

    testWidgets('expenses: only with the switch on, and never for staff', (
      tester,
    ) async {
      const tile = Key('owner-cash-book');
      addTearDown(() => debugGymCashBookOverride = null);
      await _pump(tester, now);
      expect(find.byKey(tile), findsNothing);
      debugGymCashBookOverride = true;
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, now);
      expect(find.byKey(tile), findsOneWidget);
      expect(find.text('Expenses'), findsOneWidget);
      expect(find.bySemanticsLabel('Money in and out'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        now,
        staffAccess: ['members', 'payments', 'communications', 'trainers'],
      );
      expect(find.byKey(tile), findsNothing);
    });

    // The app's own font: the test font is much wider than any real one.
    Future<void> pumpGrid(
      WidgetTester tester, {
      required double phone,
      required String lang,
      double textScale = 1,
      int count = 7,
    }) async {
      tester.view.physicalSize = Size(phone, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final locale = FFLocale()..set(Locale(lang));
      const keys = [
        'owner.earnings',
        'owner.trainers',
        'owner.members',
        'prewards.home.action',
        'comms.tile',
        'challenge.manageTitle',
        'community.yourGroups',
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(phone, 1600),
              textScaler: TextScaler.linear(textScale),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: FFTokens.spacingLg,
                ),
                child: OwnerActionGrid(
                  actions: [
                    for (final k in keys.take(count))
                      OwnerAction(
                        key: Key(k),
                        icon: Icons.star_outline,
                        title: locale.t(k),
                        onTap: () {},
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    for (final lang in ['en', 'sw']) {
      testWidgets('all seven take two rows on a 360-wide phone ($lang)', (
        tester,
      ) async {
        await pumpGrid(tester, phone: 360, lang: lang);
        expect(rows(tester).values, [4, 3]);
        expectWholeNames(tester);
      });

      for (final (phone, scale) in [(320.0, 1.0), (360.0, 1.5), (320.0, 2.0)]) {
        testWidgets('no name is cut ($lang, ${phone.toInt()}, x$scale)', (
          tester,
        ) async {
          await pumpGrid(tester, phone: phone, lang: lang, textScale: scale);
          expectWholeNames(tester);
        });
      }
    }

    testWidgets('no row is left with one tile when access is limited', (
      tester,
    ) async {
      for (final (count, expected) in [
        (4, [4]),
        (5, [3, 2]),
        (6, [3, 3]),
      ]) {
        await pumpGrid(tester, phone: 360, lang: 'sw', count: count);
        expect(rows(tester).values, expected);
      }
    });
  });
}
