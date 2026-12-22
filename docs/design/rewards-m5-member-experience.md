# FitFlex Rewards (M5): member screens

Build flag `LOYALTY_REWARDS` (off by default) **and** the server (`LOYALTY` + `LOYALTY_ENROLMENT`). With either off there is no tile, card, section or check-in message, and the routes do not exist (build flag) or say "not available right now" (server).

## Where Rewards appears

| Place | What | Why here |
|---|---|---|
| Profile → **My Rewards** tile | The permanent way in | Same place as gym passes, benefits and event registrations |
| Home → small card, last in the list | Only with an active, completed or ready card | Useful when there is progress; nothing is added for everyone else |
| Gym page → after the plans | That gym's running campaigns | Where a member decides about a gym |
| Scan confirmation | What this visit did for the card | The moment it matters |

Not added: a bottom-navigation tab, and the Activity tab (a gym visit is not a workout there, by design). Membership details are on Profile, next to the tile.

## Screen map

```
Profile tile / Home card ─┐
                          ▼
                    My Rewards  /member/rewards
                    ├─ summary (counts from the server's cards)
                    ├─ Rewards ready            → Card
                    ├─ My stamp cards           → Card  /member/rewards/cards/:id
                    │                              ├─ stamps, status, what counts
                    │                              ├─ stamp history
                    │                              ├─ terms
                    │                              └─ Leave (preview → confirm)
                    ├─ Completed, being prepared → Card
                    ├─ Available rewards        → Campaign  /member/rewards/campaigns/:id
                    │                              └─ terms → tick → Join → Card
                    ├─ History                   /member/rewards/history
                    ├─ Missing stamp             /member/rewards/visits
                    └─ Help (WhatsApp, as on Profile)
Gym page section ───────→ Campaign
Scan → checked in → reward line → Card
```

## Journeys

```
Join     view terms → tick "I accept" → Join ─┬─ ok ───────────→ card, 0 stamps
                                              ├─ terms changed → new terms shown, tick cleared
                                              ├─ full / expired / … → reason, no Join button
                                              └─ no network → same request key, safe to retry
Visit    scan ok (always shown first) → ask about this visit, up to 4 times
                                              ├─ stamped  → "You earned a stamp" + progress
                                              ├─ pending  → "Your visit is confirmed. Your rewards progress will update shortly."
                                              └─ not joined / failed → nothing; the check-in stands
Leave    Leave → preview (stamps, reservation, rejoining) → confirm → history
Missing  visits list → status per visit → "Ask FitFlex to check" → reference number
```

## Card states

| State | From | Wording idea |
|---|---|---|
| Collecting | active enrolment, campaign running | "8 of 10 qualifying visits completed" + "2 more…" |
| Membership expired | campaign eligibility `membership_expired` | progress is kept, renew to continue |
| Not available right now | eligibility `programme_unavailable`, `gym_unavailable`, `category_excluded` | stamps are kept; new visits may not count |
| Paused | campaign `paused` | visits during the pause don't count |
| Closing | campaign `closing` | ended, last visits being checked |
| Completed | completion, reward still `reserved` | "Your reward is being prepared". **Not** "ready" |
| Ready | reward `issued` | ready, with its last day. No redeem button or code until M6 |
| Under review | reward `under_review` | being checked; the time left is protected |
| Redeemed, expired, cancelled | reward status | shown in history |
| Left, removed, ended | enrolment status | shown in history; "removed by FitFlex" says no more |

## Rules

- Never say a stamp is earned before the server says so. Repeats show the same result, not a new celebration.
- Progress is text first ("8 of 10"), then stamps with a tick or a number, so it never relies on colour. Up to 12 stamps show as stamps; more show as a bar.
- No streaks, countdowns or "hurry". At most one qualifying visit a day counts, and the copy says rest days are fine.
- Dates are East Africa Time. A campaign that ends at midnight shows its last full day.
- Partner text in Swahili that is still a placeholder falls back to English; a placeholder is never shown.
- Touch targets 48 dp, headings as headings, results announced to screen readers. Works at 320 dp and 1.3× text.
- The app sends only the consent version whose wording it shows. If the server asks for a newer one, joining is off until the app is updated.
