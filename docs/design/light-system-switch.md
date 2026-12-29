# The light system behind a switch

The FitFlex Design System v1.0 (design: Godliving) as a second look for the
app, so it can be compared with today's look on the same build of the app.
The design notes and boards are in pull request #313; this branch puts that
work on the current `release-candidate`, behind a switch.

## The switch

`--dart-define=LIGHT_SYSTEM_UI=true` turns it on
(`lib/shared/light_system_flag.dart`). It is off by default in the code. The
testers' build turns it on through the repository variable
`TESTERS_LIGHT_SYSTEM_UI`. The Play release has it on unless
`PLAY_LIGHT_SYSTEM_UI` is `false`. The web deploy and the iPhone build never
read it, so they keep today's look. It is chosen when the app is built; there is no
switch inside the app. Both languages, both themes
and every other flag work as before.

## What it changes

- **Look:** lime `#D4EF68`, forest `#102D24`, a sage page in light and
  near-black in dark, Plus Jakarta Sans, pill buttons, cards with radius 20.
- **Member app:** Check in is the middle tab, and Profile moves to an avatar
  in the app bar (the member's photo, or their initial without one) with
  language and theme inside it. Home, Check in, Activity,
  Gyms, Trainers and Profile follow the boards.
- **Partners:** a lime Today card on the owner, trainer and seller home.
- **With the photo heroes on (`PHOTO_HERO_UI`, as in the testers' build):** the
  photo stays on top and the Home board (pass, this week, streak and visits,
  nearest gym) follows under it. The partner homes keep their photo hero in
  place of the Today card.

Rewards, events, programmes and the other newer pages have no boards of their
own. They follow the shared tokens and components.

## What it does not change

Data, routes, permissions and server calls. Load-error wording from #313 is
left out here because it is not part of the look.

## Known gaps

- New Swahili labels are marked `TODO(sw-review)`.
- Friends and groups are still inside Profile; the boards don't place them on
  Home.
- `labelSmall` is 11px; the design asks for 12px or more.
- On the trainer detail page, the page's own bottom bar sits close to the
  raised Check in button (noted in #313).
- The app icon and the splash logo are unchanged; only the splash colours
  follow the switch.

## Comparing the two

`test/design_compare_test.dart` takes the same screens in both looks. The
`Design comparison` workflow runs it, and runs every test with the switch on.

## After the decision

- **Keep the light system:** make it the default, then delete the switch and
  the old branches of the code.
- **Keep today's look:** delete `light_system_flag.dart`, follow the analyzer
  to each use, and remove `light_system_theme.dart`, `home_board.dart`,
  `activity_period_card.dart`, `ff_today_card.dart`, `ff_wordmark.dart`, the
  Plus Jakarta Sans fonts and `assets/brand/africa-dots.png`.
