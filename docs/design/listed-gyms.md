# Listed gyms in the member app

Gyms that are in the FitFlex gym directory but are not FitFlex partners, shown to members for information only.

## The switches

`--dart-define=GYM_DIRECTORY_MEMBER=true` turns the screens on (`lib/shared/gym_directory/gym_directory_flag.dart`). Off by default. Only the testers' build can turn it on, through the repository variable `TESTERS_GYM_DIRECTORY_MEMBER` (not set); the Play release and the web deploy never read it.

The server has its own switch, `GYM_DIRECTORY_PUBLIC` (`docs/public-gym-directory.md` in fitflex-functions). With it off the app shows nothing, whatever this build says.

## What a member sees

- **Gyms tab:** a section under the partner gyms, "Other gyms", with the badge "Not on FitFlex yet" on every card. Nearest first when location is on, otherwise by name. The search and the amenity filter work on it; a tier, price, verified or saved filter is about partner gyms and hides it.
- **Gym page:** photos, area, address, a notice that passes, plans and bookings don't work there, directions, call, share, description, opening hours, amenities and contacts. "Closed for now" shows when the gym is closed for a while.
- A gym taken down since the list was loaded says "This gym is no longer listed." A merged record opens the gym that was kept.

## Why it is separate

A listed gym is a `ListedGym`, not a `Gym`, and has its own page and address (`/member/gyms/listed/<id>`). Every screen that sells, books or checks in takes a `Gym`, so none can be given a listed one.

## Not in this version

Home, a map, saving a listed gym, reporting wrong details, "I want this gym on FitFlex", and owners claiming their gym. The Swahili lines are drafts (`TODO(sw-review)`).
