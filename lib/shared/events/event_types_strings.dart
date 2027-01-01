// Texts for events beyond running races (event_types.dart): meet-up, indoor
// cycling, group workout, jogging and walks, outdoor cycling, hiking.
//
// A key that ends in `.session`, `.group`, `.door` or `.person` replaces the
// key before it for that kind of event (`eventText`). Running events never
// read them.
// TODO(sw-review): the Swahili is a draft for the owner to read.

const Map<String, String> kEventTypesStringsEn = {
  'events.type.meetup': 'Meet-up',
  'events.type.indoor_cycling': 'Indoor cycling (spinning)',
  'events.type.group_workout': 'Group workout',
  'events.type.jog_walk': 'Jogging or walk',
  'events.type.cycling': 'Outdoor cycling',
  'events.type.hiking': 'Hiking',
  'events.type.other': 'Event',
  'events.detail.type': 'Event type',
  'events.empty.body.more': 'Upcoming fitness events will appear here.',
  'events.detail.venue.session': 'Venue',
  'events.detail.categories.session': 'Sessions & prices',
  'events.detail.categories.group': 'Groups & prices',
  'events.detail.kit.person': 'Things to collect',
  'events.register.mode.others.hint.person':
      'You\'re paying, but not taking part',
  'events.waitlist.ended.registered_elsewhere.person':
      'You already have a ticket for this event.',
  'events.waitlist.error.already_registered.person':
      'You already have a ticket for this event.',
  'events.handover.action.person': 'Change participant',
  'events.handover.title.person': 'Change who takes part',
  'events.handover.intro.person':
      'Give {name}\'s place to someone else. Enter the new person\'s details.',
  'events.handover.left.person':
      'You can change the person {n} more time(s) for this place ({max} in total).',
  'events.handover.effects.person':
      'When you save, the old link and ticket QR stop working, and the new person gets a new link by SMS. You can change the person until registration closes, and not after the ticket has been used.',
  'events.handover.submit.person': 'Save new person',
  'events.handover.confirm.title.person': 'Change the participant?',
  'events.handover.confirm.go.person': 'Change participant',
  'events.handover.done.person': 'Participant changed. The new link was sent.',
  'events.handover.notSent.person':
      'Participant changed, but the new link couldn\'t be sent. Use Resend link.',
  'events.ticket.scan.soon.person':
      'Keep this code. You will show it at the event.',
  'events.ticket.scan.live.door': 'Show this code when you arrive.',
  'events.ticket.scan.live.person':
      'Show this code where you collect your things.',
  'events.ticket.kit.title.door': 'Check-in',
  'events.ticket.kit.title.person': 'Things to collect',
  'events.ticket.kit.not_ready.door': 'Not checked in yet',
  'events.ticket.kit.not_ready.person': 'Not ready to collect yet',
  'events.ticket.kit.ready.door': 'Not checked in yet',
  'events.ticket.kit.ready.person': 'Ready to collect',
  'events.ticket.kit.collected.door': 'You\'re checked in',
  'events.ticket.kit.collected.person': 'Collected',
  'events.ticket.kit.collectedAt.door': 'Checked in {date} at {point}',
  'events.ticket.kit.collectedOn.door': 'Checked in {date}',
  'events.ticket.kit.exception.door':
      'Please ask the organizer about your check-in.',
  'events.ticket.kit.exception.person':
      'Please ask the organizer about what you should collect.',
  'events.ticket.kit.where.door': 'Where to check in',
  'events.ticket.kit.staleHint.door':
      'Check-in may have changed. Connect to refresh.',
  'events.ticket.kit.staleHint.person':
      'This may have changed. Connect to refresh.',
};

const Map<String, String> kEventTypesStringsSw = {
  'events.type.meetup': 'Meet-up',
  'events.type.indoor_cycling': 'Indoor cycling (spinning)',
  'events.type.group_workout': 'Mazoezi ya pamoja',
  'events.type.jog_walk': 'Jogging au kutembea',
  'events.type.cycling': 'Cycling ya nje',
  'events.type.hiking': 'Hiking',
  'events.type.other': 'Tukio',
  'events.detail.type': 'Aina ya tukio',
  'events.empty.body.more': 'Matukio yajayo ya mazoezi yataonekana hapa.',
  'events.detail.venue.session': 'Mahali',
  'events.detail.categories.session': 'Sessions na bei',
  'events.detail.categories.group': 'Makundi na bei',
  'events.detail.kit.person': 'Vitu vya kuchukua',
  'events.register.mode.others.hint.person': 'Unalipa, lakini hushiriki',
  'events.waitlist.ended.registered_elsewhere.person':
      'Tayari una tiketi ya tukio hili.',
  'events.waitlist.error.already_registered.person':
      'Tayari una tiketi ya tukio hili.',
  'events.handover.action.person': 'Badilisha mshiriki',
  'events.handover.title.person': 'Badilisha anayeshiriki',
  'events.handover.intro.person':
      'Mpe mtu mwingine tiketi ya {name}. Weka taarifa za mtu mpya.',
  'events.handover.left.person':
      'Unaweza kubadilisha mtu mara {n} zaidi kwa tiketi hii (jumla mara {max}).',
  'events.handover.effects.person':
      'Ukihifadhi, link ya zamani na QR ya tiketi vitaacha kufanya kazi, na mtu mpya atapata link mpya kwa SMS. Unaweza kubadilisha mtu hadi usajili ufungwe, na si baada ya tiketi kutumika.',
  'events.handover.submit.person': 'Hifadhi mtu mpya',
  'events.handover.confirm.title.person': 'Badilisha mshiriki?',
  'events.handover.confirm.go.person': 'Badilisha mshiriki',
  'events.handover.done.person': 'Mshiriki amebadilishwa. Link mpya imetumwa.',
  'events.handover.notSent.person':
      'Mshiriki amebadilishwa, lakini link mpya haikutumwa. Gusa Tuma mwaliko tena.',
  'events.ticket.scan.soon.person':
      'Hifadhi code hii. Utaionyesha kwenye tukio.',
  'events.ticket.scan.live.door': 'Onyesha code hii ukifika.',
  'events.ticket.scan.live.person':
      'Onyesha code hii mahali pa kuchukua vitu vyako.',
  'events.ticket.kit.title.door': 'Check-in',
  'events.ticket.kit.title.person': 'Vitu vya kuchukua',
  'events.ticket.kit.not_ready.door': 'Bado hujafanya check-in',
  'events.ticket.kit.not_ready.person': 'Bado haviko tayari kuchukuliwa',
  'events.ticket.kit.ready.door': 'Bado hujafanya check-in',
  'events.ticket.kit.ready.person': 'Viko tayari kuchukuliwa',
  'events.ticket.kit.collected.door': 'Umefanya check-in',
  'events.ticket.kit.collected.person': 'Umeshachukua',
  'events.ticket.kit.collectedAt.door': 'Ulifanya check-in {date}, {point}',
  'events.ticket.kit.collectedOn.door': 'Ulifanya check-in {date}',
  'events.ticket.kit.exception.door': 'Muulize mwandaaji kuhusu check-in yako.',
  'events.ticket.kit.exception.person':
      'Muulize mwandaaji kuhusu vitu vya kuchukua.',
  'events.ticket.kit.where.door': 'Mahali pa check-in',
  'events.ticket.kit.staleHint.door':
      'Huenda check-in imebadilika. Washa intaneti kuona ya sasa.',
  'events.ticket.kit.staleHint.person':
      'Huenda hii imebadilika. Washa intaneti kuona ya sasa.',
};
