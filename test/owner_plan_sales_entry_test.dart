// The way from Earnings to the gym's own plans sold in the app: only with
// GYM_PLAN_SALES on, and only for the gym's owner.

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/router.dart';
import 'package:fitflexmobile/screens/owner/owner_shell.dart';
import 'package:fitflexmobile/screens/owner/plan_sales/owner_plan_statements_page.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/design_tokens.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/plan_sales/plan_sales_flag.dart';
import 'package:fitflexmobile/shared/plan_sales/plan_statement_models.dart';
import 'package:fitflexmobile/shared/theme_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Api extends ApiClient {
  _Api() : super(baseUrl: 'http://localhost:0');

  @override
  Future<Map<String, dynamic>> ownerEarnings({String? gymId}) async => {
    'totalPaid': 0,
    'totalPending': 0,
  };

  @override
  Future<List<dynamic>> ownerSettlements({String? gymId}) async => const [];

  @override
  Future<PlanStatements> ownerPlanStatements(String gymId) async =>
      PlanStatements.fromJson({
        'gym': {'id': gymId, 'name': 'Gym ya Mfano'},
        'statements': [
          {
            'id': 'gps_1',
            'periodStartDate': '2027-01-11',
            'periodEndDate': '2027-01-17',
            'finalNetTzs': 41500,
            'status': 'paid',
          },
        ],
        'payoutReady': true,
      });

  @override
  Future<List<dynamic>> ownerInvoices() async => const [];
}

Future<void> _pump(
  WidgetTester tester,
  String userType, {
  String at = '/',
}) async {
  tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final api = _Api();
  final data = OwnerData()
    ..me = {
      'user': {
        'userType': userType,
        'aclPermissions': ['payments'],
      },
    }
    ..ownerGyms = [
      {'id': 'g1', 'name': 'Gym ya Mfano'},
    ]
    ..activeGymId = 'g1';
  final router = GoRouter(
    initialLocation: at,
    routes: [
      GoRoute(path: '/', builder: (_, _) => const OwnerEarningsPage()),
      GoRoute(
        path: AppRoutes.ownerPlanSales,
        builder: (_, s) => Text('sales of ${s.pathParameters['gymId']}'),
      ),
      GoRoute(
        path: '/weeks',
        builder: (_, _) => const OwnerPlanStatementsPage(gymId: 'g1'),
      ),
      GoRoute(
        path: AppRoutes.ownerPlanStatement,
        builder: (_, s) => Text(
          'week ${s.pathParameters['id']} of ${s.pathParameters['gymId']}',
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    AppScope(
      api: api,
      auth: AuthState(api),
      child: ThemeScope(
        notifier: ThemeNotifier(),
        child: FFLocaleScope(
          notifier: FFLocale()..set(const Locale('sw')),
          child: OwnerDataScope(
            data: data,
            child: MaterialApp.router(
              theme: buildTheme(),
              supportedLocales: const [Locale('en'), Locale('sw')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              routerConfig: router,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  const row = Key('owner-plan-sales');
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => debugGymPlanSalesOverride = null);

  testWidgets('off: Earnings is as it was', (tester) async {
    await _pump(tester, 'gym_operator');
    expect(find.byKey(row), findsNothing);
  });

  testWidgets('on: the owner opens the gym in view', (tester) async {
    debugGymPlanSalesOverride = true;
    await _pump(tester, 'gym_operator');
    await tester.tap(find.byKey(row));
    await tester.pumpAndSettle();
    expect(find.text('sales of g1'), findsOneWidget);
  });

  testWidgets('on: gym staff do not see it', (tester) async {
    debugGymPlanSalesOverride = true;
    await _pump(tester, 'gym_staff');
    expect(find.byKey(row), findsNothing);
  });

  testWidgets('a week opens from the list of weeks', (tester) async {
    await _pump(tester, 'gym_operator', at: '/weeks');
    await tester.tap(find.byKey(const Key('plan-pay-gps_1')));
    await tester.pumpAndSettle();
    expect(find.text('week gps_1 of g1'), findsOneWidget);
  });
}
