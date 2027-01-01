// Events beyond running races (lib/shared/events/event_types.dart): the
// added types show only when the server offers them, running events read
// exactly as before, and a class or a meet-up never talks about runners,
// race kits or results.
import 'package:fitflexmobile/screens/member/events/event_card.dart';
import 'package:fitflexmobile/screens/member/events/events_discovery_view.dart';
import 'package:fitflexmobile/screens/member/events/member_event_detail_page.dart';
import 'package:fitflexmobile/screens/member/events/results/event_result_entry.dart';
import 'package:fitflexmobile/screens/member/events/tickets/member_event_ticket_page.dart';
import 'package:fitflexmobile/shared/events/event_filter.dart';
import 'package:fitflexmobile/shared/events/event_summary.dart';
import 'package:fitflexmobile/shared/events/event_types.dart';
import 'package:fitflexmobile/shared/events/event_types_strings.dart';
import 'package:fitflexmobile/shared/events/events_cache.dart';
import 'package:fitflexmobile/shared/events/events_options.dart';
import 'package:fitflexmobile/shared/events_flag.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/ff_harness.dart';
import '../support/recording_api.dart';
import 'fixtures.dart';
import 's3_support.dart';
import 's6_support.dart';

const _all = [
  'meetup',
  'indoor_cycling',
  'group_workout',
  'jog_walk',
  'cycling',
  'hiking',
];

EventsOptions _opts({List<Object?> moreTypes = _all}) =>
    EventsOptions.fromJson({...optionsOn, 'moreTypes': moreTypes});

Map<String, dynamic> _class(String id, {String type = 'indoor_cycling'}) =>
    summary(
      id,
      title: 'Saturday Ride',
      type: type,
      distancesM: const [],
      heroThumbUrl: null,
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    debugEventsDiscoveryOverride = true;
    EventsCache.reset();
  });
  tearDown(() => debugEventsDiscoveryOverride = null);

  group('options and query', () {
    test('no key, an older server: nothing is added', () {
      expect(EventsOptions.fromJson(optionsOn).moreTypes, isEmpty);
      expect(EventsOptions.off.moreTypes, isEmpty);
      expect(EventFilter.none.toQuery(), isEmpty);
    });

    test('only types this app knows, in its own order', () {
      expect(_opts(moreTypes: ['hiking', 'padel', 'meetup', 7]).moreTypes, [
        'meetup',
        'hiking',
      ]);
    });

    test('moreTypes=1 goes with every list call while they are offered', () {
      final q = const EventFilter(
        types: {'hiking', 'road'},
      ).toQuery(moreTypes: _all);
      expect(q['moreTypes'], ['1']);
      expect(q['type'], ['road', 'hiking']);
    });

    test('an added type is not sent to a server that does not offer it', () {
      final q = const EventFilter(types: {'hiking', 'road'}).toQuery();
      expect(q.containsKey('moreTypes'), isFalse);
      expect(q['type'], ['road']);
    });

    test('the signature tells two added types apart', () {
      expect(EventFilter.none.signature, isEmpty);
      expect(
        const EventFilter(types: {'hiking'}).signature,
        isNot(const EventFilter(types: {'meetup'}).signature),
      );
    });
  });

  group('words', () {
    FFLocale locale(String lang) => FFLocale()..set(Locale(lang));

    test('every text exists in both languages, with the same blanks', () {
      expect(
        kEventTypesStringsSw.keys.toSet(),
        kEventTypesStringsEn.keys.toSet(),
      );
      final blank = RegExp(r'\{[a-z]+\}');
      for (final e in kEventTypesStringsEn.entries) {
        expect(
          blank
              .allMatches(kEventTypesStringsSw[e.key]!)
              .map((m) => m[0])
              .toSet(),
          blank.allMatches(e.value).map((m) => m[0]).toSet(),
          reason: e.key,
        );
      }
    });

    test('no added text speaks of runners or race kits', () {
      for (final s in [
        ...kEventTypesStringsEn.values,
        ...kEventTypesStringsSw.values,
      ]) {
        expect(
          s.toLowerCase(),
          isNot(matches(r'\b(runner|race|mkimbiaji|mbio)\b')),
        );
      }
    });

    test('running events and unknown types read the text as it was', () {
      final en = locale('en');
      for (final type in [...runningEventTypes, 'padel', '', null]) {
        expect(
          eventText(en, 'events.handover.action', type, door: true),
          'Change runner',
        );
      }
    });

    test('door first, then session or group, then any added type', () {
      final en = locale('en');
      String text(String key, String type, {bool door = false}) =>
          eventText(en, key, type, door: door);
      expect(
        text('events.ticket.kit.title', 'meetup', door: true),
        'Check-in',
      );
      expect(text('events.ticket.kit.title', 'hiking'), 'Things to collect');
      expect(
        text('events.detail.categories', 'group_workout'),
        'Sessions & prices',
      );
      expect(text('events.detail.categories', 'jog_walk'), 'Groups & prices');
      expect(
        text('events.detail.categories', 'cycling'),
        'Categories & prices',
      );
      expect(text('events.handover.action', 'cycling'), 'Change participant');
      expect(text('events.detail.about', 'meetup'), 'About');
    });
  });

  group('card', () {
    testWidgets('an added type says what it is; a race is unchanged', (
      tester,
    ) async {
      await pumpFF(
        tester,
        EventCard(
          event: EventSummary.fromJson(_class('e1', type: 'meetup')),
          onTap: () {},
        ),
        width: 360,
      );
      expect(find.byKey(const Key('event-card-type')), findsOneWidget);
      expect(find.byIcon(Icons.groups_outlined), findsOneWidget);
      expect(find.byIcon(Icons.directions_run), findsNothing);

      await pumpFF(
        tester,
        EventCard(
          event: EventSummary.fromJson(summary('e2', heroThumbUrl: null)),
          onTap: () {},
        ),
        width: 360,
      );
      expect(find.byKey(const Key('event-card-type')), findsNothing);
      expect(find.byIcon(Icons.directions_run), findsOneWidget);
    });

    testWidgets('a type this app does not know reads "Event"', (tester) async {
      await pumpFF(
        tester,
        EventCard(
          event: EventSummary.fromJson(_class('e1', type: 'padel_cup')),
          onTap: () {},
        ),
        width: 360,
      );
      expect(find.text('Event'), findsOneWidget);
      expect(find.textContaining('padel'), findsNothing);
    });
  });

  group('list', () {
    Future<void> pump(
      WidgetTester tester,
      RecordingApi api,
      EventsOptions options,
    ) => pumpPage(
      tester,
      api,
      EventsDiscoveryView(options: options),
      user: member,
      keepRequests: true,
    );

    apiTest('offered: asked for, and in the filters', (tester, api) async {
      api.on('GET /events', page([_class('e1')]));
      await pump(tester, api, _opts());
      expect(
        Uri.splitQueryString(api.only('GET', '/events').query)['moreTypes'],
        '1',
      );
      await tapVisible(tester, find.byKey(const Key('events-chip-filters')));
      await tester.pumpAndSettle();
      await tapVisible(
        tester,
        find.byKey(const Key('events-type-indoor_cycling')),
      );
      expect(find.byKey(const Key('events-type-road')), findsOneWidget);
      expect(find.byKey(const Key('events-type-hiking')), findsOneWidget);
    });

    apiTest('not offered: the call and the filters are as before', (
      tester,
      api,
    ) async {
      api.on('GET /events', page([summary('e1')]));
      await pump(tester, api, _opts(moreTypes: const []));
      expect(api.only('GET', '/events').query, 'limit=20');
      await tapVisible(tester, find.byKey(const Key('events-chip-filters')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('events-type-road')), findsOneWidget);
      expect(find.byKey(const Key('events-type-meetup')), findsNothing);
    });
  });

  apiTest('detail of a class: its kind for a fact, sessions, no dash', (
    tester,
    api,
  ) async {
    final base = detail('evt_1', heroImageUrl: null);
    api.on('GET /events/evt_1', {
      ...base,
      'type': 'indoor_cycling',
      'distancesM': <int>[],
      'routeUrl': null,
      'categories': [
        for (final c in base['categories'] as List)
          {...c as Map<String, dynamic>, 'name': '7 AM', 'distanceM': null},
      ],
    });
    await pumpPage(
      tester,
      api,
      MemberEventDetailPage(
        eventId: 'evt_1',
        options: _opts(),
        now: DateTime.utc(2027, 3, 10, 12),
      ),
      user: member,
      size: const Size(375, 4000),
      keepRequests: true,
    );
    expect(find.byKey(const Key('event-fact-type')), findsOneWidget);
    expect(find.byKey(const Key('event-fact-distances')), findsNothing);
    expect(find.text('Sessions & prices'), findsOneWidget);
    expect(find.text('Venue'), findsOneWidget);
    expect(find.text('Venue & route'), findsNothing);
    expect(find.text('Categories & prices'), findsNothing);
  });

  group('ticket', () {
    Future<void> pump(
      WidgetTester tester,
      RecordingApi api,
      Map<String, dynamic> ticket, {
      String lang = 'en',
    }) async {
      api.on('GET /me/event-registrations/reg_1/ticket', ticket);
      await pumpPage(
        tester,
        api,
        MemberEventTicketPage(
          registrationId: 'reg_1',
          options: optsS3(payment: 'provider', ticketsQr: true),
        ),
        user: member,
        lang: lang,
        size: const Size(375, 2400),
        extraRoutes: s3Routes,
        keepRequests: true,
      );
    }

    Map<String, dynamic> ticket(
      String state, {
      bool door = true,
      bool scanning = true,
      String type = 'group_workout',
    }) => {
      ...ticketPayload(
        scanning: scanning,
        kit: scanning
            ? {
                'state': state,
                if (state == 'collected')
                  'collectedAt': '2027-03-14T03:40:00Z',
              }
            : null,
      ),
      'event': _class('evt_1', type: type),
      'doorCheckIn': door,
    };

    apiTest('checked in at the door: no kit, no bib', (tester, api) async {
      await pump(tester, api, ticket('ready'));
      expect(find.text('Show this code when you arrive.'), findsOneWidget);
      expect(find.text('Not checked in yet'), findsOneWidget);
      expect(find.byKey(const Key('ticket-bib-none')), findsNothing);
      expect(find.textContaining('kit'), findsNothing);
    });

    apiTest('after the scan, in Swahili', (tester, api) async {
      await pump(tester, api, ticket('collected'), lang: 'sw');
      expect(find.text('Umefanya check-in'), findsOneWidget);
      expect(find.textContaining('Ulifanya check-in'), findsOneWidget);
      expect(find.textContaining('mbio'), findsNothing);
    });

    apiTest('an added type with things to collect keeps the kit steps', (
      tester,
      api,
    ) async {
      await pump(tester, api, ticket('ready', door: false, type: 'hiking'));
      expect(find.text('Things to collect'), findsOneWidget);
      expect(find.text('Ready to collect'), findsOneWidget);
      expect(find.text('Not checked in yet'), findsNothing);
    });

    apiTest('scanning off: nothing about a kit', (tester, api) async {
      await pump(tester, api, ticket('ready', door: false, scanning: false));
      expect(
        find.text('Keep this code. You will show it at the event.'),
        findsOneWidget,
      );
      expect(find.textContaining('Kit'), findsNothing);
    });
  });

  group('results and runs', () {
    final now = DateTime.now().toUtc();

    Future<void> pump(WidgetTester tester, RecordingApi api, String type) =>
        pumpPage(
          tester,
          api,
          EventResultEntry(
            registrationId: 'reg_1',
            event: EventSummary.fromJson({
              ...summary('evt_1', type: type),
              'startsAt': now
                  .subtract(const Duration(hours: 1))
                  .toIso8601String(),
              'endsAt': now.add(const Duration(hours: 4)).toIso8601String(),
            }),
            options: optsS6(),
            confirmed: true,
            isParticipant: true,
          ),
          user: member,
          extraRoutes: s6Routes,
        );

    apiTest('a class has neither', (tester, api) async {
      await pump(tester, api, 'group_workout');
      expect(find.byKey(const Key('result-entry')), findsNothing);
    });

    apiTest('a ride has a result but takes no run', (tester, api) async {
      await pump(tester, api, 'cycling');
      expect(find.byKey(const Key('entry-result')), findsOneWidget);
      expect(find.byKey(const Key('entry-add-run')), findsNothing);
    });

    apiTest('a race keeps both', (tester, api) async {
      await pump(tester, api, 'road');
      expect(find.byKey(const Key('entry-result')), findsOneWidget);
      expect(find.byKey(const Key('entry-add-run')), findsOneWidget);
    });
  });
}
