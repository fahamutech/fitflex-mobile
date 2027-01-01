// The owner's rate card: day, week and month prices, the gym's own passes, or
// the own passes alone (GYM_CUSTOM_PASSES; docs/custom-gym-passes-api.md in
// fitflex-functions). Every request here is the real ApiClient's.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/screens/member/member_gym_detail_page.dart';
import 'package:fitflexmobile/screens/member/member_shell.dart';
import 'package:fitflexmobile/screens/member/widgets/gym_filters.dart';
import 'package:fitflexmobile/screens/owner/owner_registration_page.dart';
import 'package:fitflexmobile/shared/gym_passes/gym_passes_flag.dart';
import 'package:fitflexmobile/shared/gym_passes/own_passes_controller.dart';
import 'package:fitflexmobile/shared/models.dart';
import 'package:fitflexmobile/shared/widgets/gym_form_page.dart';

import 'support/recording_api.dart';

const _owner = {'id': 'o1', 'userType': 'gym_operator'};
const _plansPath = '/owner/gyms/g1/pass-plans';

Map<String, dynamic> _gym({Object? ownPassesOnly = false}) => {
  'id': 'g1',
  'name': 'Kilimani Gym',
  'location': 'Kilimani',
  'ratePerDay': 20000,
  'ratePerWeek': 100000,
  'ratePerMonth': 300000,
  'ownPassesOnly': ?ownPassesOnly,
};

Map<String, dynamic> _plan(
  String id,
  String name, {
  int months = 1,
  String category = 'individual',
  int price = 300000,
  String status = 'active',
}) => {
  'id': id,
  'gymId': 'g1',
  'name': name,
  'category': category,
  'durationValue': months,
  'durationUnit': 'months',
  'beneficiaryLimit': category == 'couples' ? 2 : 1,
  'priceTzs': price,
  'status': status,
};

/// Opens the form as the owner's gyms page does: PUT for a gym that exists;
/// POST, then its passes, for a new one.
class _Host extends StatelessWidget {
  const _Host(this.gym);
  final Map<String, dynamic>? gym;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(
      key: const Key('open'),
      onPressed: () async {
        final payload = await openGymForm(context, initial: gym);
        if (payload == null || !context.mounted) return;
        final api = AppScope.of(context).api;
        if (gym != null) {
          await api.ownerUpdateGym('g1', payload);
          return;
        }
        final passes = takeNewGymPasses(payload);
        await api.ownerCreateGym(payload);
        await OwnPassesController.createAll(api, 'g9', passes);
      },
      child: const Text('open'),
    ),
  );
}

Future<PageHost> _open(
  WidgetTester tester,
  RecordingApi api, {
  Map<String, dynamic>? gym,
  String lang = 'en',
}) async {
  api.on('GET /owner/trainers', const []);
  final host = await pumpPage(
    tester,
    api,
    _Host(gym),
    user: _owner,
    lang: lang,
    // Tall: the whole form is laid out, so nothing has to be scrolled to.
    size: const Size(390, 2600),
  );
  await tester.tap(find.byKey(const Key('open')));
  await tester.pumpAndSettle();
  return host;
}

Future<void> _tap(WidgetTester tester, String key) =>
    tapVisible(tester, find.byKey(Key(key)));

Future<void> _save(WidgetTester tester) => _tap(tester, 'gym-form-save');

Map<String, dynamic> _body(RecordedRequest r) =>
    Map<String, dynamic>.from(r.body! as Map);

void main() {
  setUp(() => debugGymCustomPassesOverride = true);
  tearDown(() => debugGymCustomPassesOverride = null);

  apiTest('a gym can switch to its own passes only', (tester, api) async {
    api.on('GET $_plansPath', {
      'plans': [_plan('p1', '1 month')],
    });
    final host = await _open(tester, api, gym: _gym());

    expect(find.text(host.tr('ownerReg.ratePerWeek')), findsOneWidget);
    expect(find.text('1 month'), findsWidgets);

    await _tap(tester, 'rate-card-own');
    // Week and month are no longer asked; the day price says what it is for.
    expect(find.text(host.tr('ownerReg.ratePerWeek')), findsNothing);
    expect(find.text(host.tr('ownPass.dayForPass')), findsOneWidget);

    await _save(tester);
    final body = _body(api.only('PUT', '/owner/gyms/g1'));
    expect(body['ownPassesOnly'], isTrue);
    expect(body['ratePerDay'], 20000);
    // Kept, so switching back brings the old prices back.
    expect(body['ratePerWeek'], 100000);
    expect(body['ratePerMonth'], 300000);
    expect(body.containsKey(kNewGymPasses), isFalse);
  });

  apiTest('own passes only needs one pass on sale', (tester, api) async {
    api.on('GET $_plansPath', {
      'plans': [_plan('p1', '1 month', status: 'inactive')],
    });
    final host = await _open(tester, api, gym: _gym());
    await _tap(tester, 'rate-card-own');
    await _save(tester);
    expect(find.text(host.tr('ownPass.error.needOne')), findsOneWidget);
    expect(api.sent('PUT', '/owner/gyms/g1'), isFalse);

    // Day, week and month need no pass.
    await _tap(tester, 'rate-card-standard');
    await _save(tester);
    expect(_body(api.only('PUT', '/owner/gyms/g1'))['ownPassesOnly'], isFalse);
  });

  apiTest('adds a couple pass for 3 months with the gym\'s rules', (
    tester,
    api,
  ) async {
    api.on('GET $_plansPath', {'plans': <Object>[]});
    api.onCall(
      'POST $_plansPath',
      (r) => {
        'plan': {..._body(r), 'id': 'p2', 'gymId': 'g1'},
      },
    );
    await _open(tester, api, gym: _gym());

    await _tap(tester, 'own-pass-add');
    await _tap(tester, 'own-pass-length-3-months');
    await tapVisible(tester, find.text('Couple'));
    await typeInto(tester, find.byKey(const Key('own-pass-price')), '1500000');
    await typeInto(
      tester,
      find.byKey(const Key('own-pass-terms')),
      'From 16 years.',
    );
    await _tap(tester, 'own-pass-save');

    expect(_body(api.only('POST', _plansPath)), {
      'name': '3 months couple',
      'description': null,
      'category': 'couples',
      'durationValue': 3,
      'durationUnit': 'months',
      'beneficiaryLimit': 2,
      'priceTzs': 1500000,
      'terms': 'From 16 years.',
      'status': 'active',
    });
    expect(find.byKey(const Key('own-pass-p2')), findsOneWidget);
  });

  apiTest('a length and price outside the limits are said, not sent', (
    tester,
    api,
  ) async {
    api.on('GET $_plansPath', {'plans': <Object>[]});
    final host = await _open(tester, api, gym: _gym());
    await _tap(tester, 'own-pass-add');
    await _tap(tester, 'own-pass-length-other');
    await typeInto(
      tester,
      find.byKey(const Key('own-pass-length-value')),
      '25',
    );
    await _tap(tester, 'own-pass-save');
    expect(find.text('Enter a number from 1 to 24.'), findsOneWidget);
    expect(find.text(host.tr('ownPass.error.price')), findsOneWidget);
    expect(api.sent('POST', _plansPath), isFalse);
  });

  apiTest('changes a price and takes a pass off sale', (tester, api) async {
    final plan = _plan('p1', '1 month');
    api.on('GET $_plansPath', {
      'plans': [plan],
    });
    api.on('PUT $_plansPath/p1', {
      'plan': {...plan, 'priceTzs': 350000},
    });
    api.on('POST $_plansPath/p1/deactivate', {
      'plan': {...plan, 'priceTzs': 350000, 'status': 'inactive'},
    });
    final host = await _open(tester, api, gym: _gym());
    await _tap(tester, 'own-pass-p1');
    await typeInto(tester, find.byKey(const Key('own-pass-price')), '350000');
    await _tap(tester, 'own-pass-on-sale');
    await _tap(tester, 'own-pass-save');

    expect(_body(api.only('PUT', '$_plansPath/p1'))['priceTzs'], 350000);
    expect(api.sent('POST', '$_plansPath/p1/deactivate'), isTrue);
    expect(find.text(host.tr('ownPass.offSale')), findsOneWidget);
  });

  apiTest('a refused pass stays in the form with the reason', (
    tester,
    api,
  ) async {
    api.on('GET $_plansPath', {'plans': <Object>[]});
    api.fail('POST $_plansPath', 500);
    await _open(tester, api, gym: _gym());
    await _tap(tester, 'own-pass-add');
    await typeInto(tester, find.byKey(const Key('own-pass-price')), '400000');
    await _tap(tester, 'own-pass-save');
    expect(find.byKey(const Key('own-pass-save')), findsOneWidget);
    expect(find.byKey(const Key('own-pass-')), findsNothing);
  });

  apiTest('an older server: passes can be set, the switch is not offered', (
    tester,
    api,
  ) async {
    api.on('GET $_plansPath', {
      'plans': [_plan('p1', '1 month')],
    });
    await _open(tester, api, gym: _gym(ownPassesOnly: null));
    expect(find.byKey(const Key('rate-card-own')), findsNothing);
    expect(find.byKey(const Key('own-pass-p1')), findsOneWidget);
    await _save(tester);
    final body = _body(api.only('PUT', '/owner/gyms/g1'));
    expect(body.containsKey('ownPassesOnly'), isFalse);
  });

  apiTest('passes off on the server: only the three prices', (
    tester,
    api,
  ) async {
    api.fail('GET $_plansPath', 404, {'error': 'feature_disabled'});
    final host = await _open(tester, api, gym: _gym());
    expect(find.byKey(const Key('rate-card-own')), findsNothing);
    expect(find.byKey(const Key('own-pass-add')), findsNothing);
    expect(find.text(host.tr('ownerReg.ratePerMonth')), findsOneWidget);
    await _save(tester);
    final body = _body(api.only('PUT', '/owner/gyms/g1'));
    expect(body.containsKey('ownPassesOnly'), isFalse);
  });

  apiTest('passes off in the build: nothing is asked or shown', (
    tester,
    api,
  ) async {
    debugGymCustomPassesOverride = false;
    await _open(tester, api, gym: _gym());
    expect(api.sent('GET', _plansPath), isFalse);
    expect(find.byKey(const Key('own-pass-add')), findsNothing);
  });

  apiTest('a new gym: its passes are saved after the gym', (tester, api) async {
    await _open(tester, api);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'New Gym');
    await tester.enterText(fields.at(1), 'Mikocheni');
    await _tap(tester, 'rate-card-own');
    await tester.enterText(find.byType(TextFormField).at(2), '20000');
    for (final price in ['150000', '400000']) {
      await _tap(tester, 'own-pass-add');
      if (price == '150000') await _tap(tester, 'own-pass-length-1-weeks');
      await typeInto(tester, find.byKey(const Key('own-pass-price')), price);
      await _tap(tester, 'own-pass-save');
    }
    expect(api.requests.where((r) => r.method == 'POST'), isEmpty);

    await _save(tester);
    final posts = api.requests.where((r) => r.method == 'POST').toList();
    expect(posts.map((r) => r.path), [
      '/owner/gyms',
      '/owner/gyms/g9/pass-plans',
      '/owner/gyms/g9/pass-plans',
    ]);
    expect(_body(posts[0])['ownPassesOnly'], isTrue);
    expect(_body(posts[0]).containsKey(kNewGymPasses), isFalse);
    // Shortest first.
    expect(posts.skip(1).map((r) => _body(r)['priceTzs']), [150000, 400000]);
  });

  apiTest('gym owner sign-up saves the passes of each gym', (
    tester,
    api,
  ) async {
    api.on('POST /gym-owner/register', {
      'gyms': [
        {'id': 'g7'},
      ],
    });
    api.on('GET /me/terms', {'required': false});
    await pumpPage(
      tester,
      api,
      const OwnerRegistrationPage(),
      user: _owner,
      size: const Size(390, 2600),
    );
    await tester.enterText(find.byType(TextFormField).first, 'Asha Said');
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Asha Gym');
    await tester.enterText(find.byType(TextFormField).at(1), 'Mikocheni');
    await _tap(tester, 'rate-card-own');
    await tester.enterText(find.byType(TextFormField).at(2), '20000');
    await _tap(tester, 'own-pass-add');
    await typeInto(tester, find.byKey(const Key('own-pass-price')), '400000');
    await _tap(tester, 'own-pass-save');
    await tapVisible(tester, find.text('Submit'));

    final register = _body(
      api.requests.firstWhere((r) => r.path.endsWith('/register')),
    );
    expect((register['gyms'] as List).single['ownPassesOnly'], isTrue);
    final pass = api.only('POST', '/owner/gyms/g7/pass-plans');
    expect(_body(pass)['priceTzs'], 400000);
  });

  group('the member side of a gym that sells only its own passes', () {
    Gym gym({required bool own}) => Gym.fromJson({
      'id': 'g1',
      'name': 'Kilimani Gym',
      'location': 'Kilimani',
      'tier': 'standard',
      'ratePerDay': own ? 0 : 20000,
      'ratePerWeek': own ? 0 : 100000,
      'ratePerMonth': own ? 0 : 300000,
      'perVisitRate': own ? 0 : 20000,
      if (own) 'ownPassesOnly': true,
    });

    for (final own in [true, false]) {
      apiTest(
        own ? 'its page lists the passes alone' : 'any other gym keeps both',
        (tester, api) async {
          api.on('GET /gyms/g1/pass-plans', {
            'plans': [_plan('p1', '3 months', months: 3, price: 1100000)],
          });
          final data = MemberData()..gyms = [gym(own: own)];
          final host = await pumpPage(
            tester,
            api,
            MemberDataScope(
              data: data,
              child: MemberGymDetailPage(gymId: 'g1'),
            ),
            user: const {'id': 'm1', 'userType': 'member'},
            size: const Size(390, 3600),
          );
          expect(find.text('3 months'), findsWidgets);
          expect(
            find.text(host.tr('gymPass.sectionNoteOwnOnly')),
            own ? findsOneWidget : findsNothing,
          );
          expect(
            find.textContaining('20,000'),
            own ? findsNothing : findsWidgets,
          );
        },
      );
    }

    apiTest('Subscribe goes up to the passes, not to empty plans', (
      tester,
      api,
    ) async {
      api.on('GET /gyms/g1/pass-plans', {
        'plans': [_plan('p1', '3 months', months: 3, price: 1100000)],
      });
      await pumpPage(
        tester,
        api,
        MemberDataScope(
          data: MemberData()..gyms = [gym(own: true)],
          child: const MemberGymDetailPage(gymId: 'g1'),
        ),
        user: const {'id': 'm1', 'userType': 'member'},
        // Short, so the passes and the button never fit together.
        size: const Size(360, 420),
      );
      final button = find.byKey(const Key('gym-subscribe-button'));
      // Down to the very end, where the button is.
      for (var i = 0; i < 12; i++) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
        await tester.pumpAndSettle();
      }
      expect(find.text('3 months').hitTestable(), findsNothing);
      await tapVisible(tester, button);
      expect(find.text('3 months').hitTestable(), findsWidgets);
      expect(find.byType(BottomSheet), findsNothing);
    });

    test('it is in no price band', () {
      final own = gym(own: true);
      expect(own.ownPassesOnly, isTrue);
      for (final price in ['<60k', '<350k', '350k+']) {
        expect(
          applyGymFilter([own], GymFilter(price: price)),
          isEmpty,
          reason: price,
        );
      }
      expect(applyGymFilter([own], const GymFilter()), [own]);
    });
  });

  test('every build members use has the passes on', () {
    for (final f in [
      'deploy-web.yml',
      'deploy-web-rc-preview.yml',
      'ios-testflight.yml',
    ]) {
      expect(
        File('.github/workflows/$f').readAsStringSync(),
        contains('--dart-define=GYM_CUSTOM_PASSES='),
        reason: f,
      );
    }
  });
}
