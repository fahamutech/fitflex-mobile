// What each kind of event needs, for the app (fitflex-functions
// docs/events-more-types.md; server twin: src/shared/events-types.mjs).
//
// The first five types are running events and behave exactly as before. The
// others exist only while the server says so (`moreTypes` on
// `GET /events/options`), so the app needs no build flag of its own.
import '../i18n.dart';

/// Running events: the types every server and every app version knows.
const runningEventTypes = ['road', 'trail', 'fun', 'charity', 'virtual'];

/// The added types this app knows, in the order they are offered.
const moreEventTypes = [
  'meetup',
  'indoor_cycling',
  'group_workout',
  'jog_walk',
  'cycling',
  'hiking',
];

/// Whether an event of this type has a distance.
enum EventDistance { required, optional, none }

class EventTypeProfile {
  const EventTypeProfile({
    this.distance = EventDistance.required,
    this.results = true,
    this.runLink = true,
    this.words,
  });

  final EventDistance distance;

  /// The organizer may publish results afterwards.
  final bool results;

  /// A FitFlex run can be added to the registration (running events only).
  final bool runLink;

  /// What a category is called: `session` (class, meet-up), `group`
  /// (jogging, hiking), or null for the wording races use.
  final String? words;
}

const _session = EventTypeProfile(
  distance: EventDistance.none,
  results: false,
  runLink: false,
  words: 'session',
);
const _group = EventTypeProfile(
  distance: EventDistance.optional,
  results: false,
  runLink: false,
  words: 'group',
);

/// The profile of [type]. A running, unknown or missing type reads as a
/// running event, as on the server.
EventTypeProfile eventTypeProfile(String? type) => switch (type) {
  'meetup' || 'indoor_cycling' || 'group_workout' => _session,
  'jog_walk' || 'hiking' => _group,
  'cycling' => const EventTypeProfile(runLink: false),
  _ => const EventTypeProfile(),
};

/// One of the added types (not a running event).
bool isMoreEventType(String? type) => moreEventTypes.contains(type);

/// The added types a server answer offers; a type this app does not know is
/// left out.
List<String> moreEventTypesFrom(Object? json) => [
  if (json is List)
    for (final t in moreEventTypes)
      if (json.contains(t)) t,
];

/// The line for [key] in the words of this kind of event. For an added type
/// it tries `key.door` (only with [door]: scanning the ticket means "this
/// person is here"), then `key.session` or `key.group`, then `key.person`
/// (any added type), and falls back to [key]. Running events always read
/// [key] itself.
String eventText(
  FFLocale locale,
  String key,
  String? type, {
  bool door = false,
}) {
  if (!isMoreEventType(type)) return locale.t(key);
  final words = eventTypeProfile(type).words;
  for (final own in [if (door) 'door', ?words, 'person']) {
    final text = locale.t('$key.$own');
    if (text != '$key.$own') return text;
  }
  return locale.t(key);
}
