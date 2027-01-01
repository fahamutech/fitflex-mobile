# Listed gyms in the member app

Gyms that are in the FitFlex gym directory but are not FitFlex partners, shown to members for information only.

## The switches

`--dart-define=GYM_DIRECTORY_MEMBER=true` turns the screens on (`lib/shared/gym_directory/gym_directory_flag.dart`). Off by default. The testers' build turns it on through the repository variable `TESTERS_GYM_DIRECTORY_MEMBER`; the Play release has it on unless `PLAY_GYM_DIRECTORY_MEMBER` is `false`. The web deploy and the iPhone build never read it.

The server has its own switch, `GYM_DIRECTORY_PUBLIC` (`docs/public-gym-directory.md` in fitflex-functions). With it off the app shows nothing, whatever this build says.

`--dart-define=GYM_DEMAND_MEMBER=true` adds asking for a gym and reporting a mistake (repository variables `TESTERS_GYM_DEMAND_MEMBER` for testers and `PLAY_GYM_DEMAND_MEMBER` for Play, which is off unless set to `true`; the server's switch is `GYM_DEMAND`, `docs/gym-demand.md` in fitflex-functions). It needs the first switch too. While the server says no, the page looks as it did before.

## What a member sees

- **Gyms tab:** a section under the partner gyms, "Other gyms", with the badge "Not on FitFlex yet" on every card. Nearest first when location is on, otherwise by name. The search and the amenity filter work on it; a tier, price, verified or saved filter is about partner gyms and hides it.
- **Gym page:** photos, area, address, a notice that passes, plans and bookings don't work there, directions, call, share, description, opening hours, amenities and contacts. "Closed for now" shows when the gym is closed for a while.
- **With requests on:** "Ask for this gym" with what they would use and an unticked "Tell me when it opens on FitFlex"; afterwards they can change it or take it back. "Something here is wrong" sends a report. The card has as few words as possible and says nothing about who sees a request (owner's decision, 29 December 2026): FitFlex staff see the names, the gym only how many asked (never while fewer than 5 have). So no text may say that a request is anonymous or only counted. A report never shows its sender.
- A gym taken down since the list was loaded says "This gym is no longer listed." A merged record opens the gym that was kept.

## Why it is separate

A listed gym is a `ListedGym`, not a `Gym`, and has its own page and address (`/member/gyms/listed/<id>`). Every screen that sells, books or checks in takes a `Gym`, so none can be given a listed one.

## Not in this version

Home, a map, saving a listed gym, and owners claiming their gym (that is in the portal). The Swahili lines are drafts (`TODO(sw-review)`).
