# FitFlex Rewards (M6c): using a reward, and problems with a use

Build flag `LOYALTY_REDEMPTION` (off by default). It needs `LOYALTY_REWARDS` too. On the server, codes need `LOYALTY_REDEEM` and reward codes configured (M6a), and cases need `LOYALTY_REDEMPTION_CORRECTIONS` (M6b).

**With the build flag off**, the app behaves exactly as M5:
- no extra request is made
- a ready card opens its stamp card and says the reward is "coming soon"
- there is no cases tile
- the new routes do not exist

**With the build flag on but the server off**, the app gets the server's answer and shows "not available right now". It never shows a code it made itself.

## Rules the screens follow

| Rule | How |
|---|---|
| No way to use a reward unless the server allows it | "Show my reward code" appears only when `redemption.available` is true and the state is ready, near expiry or given back. |
| An expired Pass does not block an earned reward (D-R46) | The app does not look at the membership. It follows the server's `redemption.available`. |
| Codes come from the server only | `POST /me/loyalty/rewards/:id/code` returns a QR token and a 6-digit code. Nothing is generated on the phone. The check-in QR is never reused. |
| The countdown is the server's | It runs for the server's `ttlSeconds` from the moment the code arrives, so a wrong phone clock does not matter. The code ending is not the reward ending. |
| The code is never kept | It is not written to preferences, analytics or logs. `RewardCredential.toString()` hides it, and the debug REST log already redacts `token` and `code`. The code is cleared when the page closes, when the app goes to the background, on sign-out and on an account change. |
| Success only from the server | While the code is shown the app asks the server every 3 s. "Reward confirmed" appears only when the reward's status is `redeemed` with a reference. The app never infers success from the QR being shown, a staff validation, the countdown ending, the page closing, a timeout or a lost connection. Polling stops when the code ends. |
| No double requests | Taps are ignored while a code is being made. Background → code hidden and polling stopped. Resume → one check, then the code is shown again. |
| One report per redemption, member's text kept | A failed send keeps the reason and the text. A retry with the same text reuses the same idempotency key. A duplicate gets "already reported" with a link to My reward cases. |
| No uploads | Text only. The member can quote a receipt number. |

## Screen map

```
My Rewards (M5) ─ ready card ──▶ Your reward  /member/rewards/items/:id
     │                            ├─ picture, name, gym, state badge + note
     │                            ├─ earned, use by (EAT), extra time note, gym, can I use it now?
     │                            ├─ [Show my reward code]  (only when the server allows)
     │                            ├─ When it was used: each use, "Stands" / "Corrected"
     │                            │      └─ [Report a problem]  (only on the use that stands)
     │                            ├─ Terms
     │                            └─ My reward cases
     │
     │                     Your reward code  …/items/:id/code
     │                            ├─ QR + "Or tell them this number" + countdown
     │                            ├─ Waiting for the gym to confirm…  (no connection → note, code kept)
     │                            ├─ Code ended → [Get a new code] / [Check again]
     │                            ├─ Reward confirmed: reference, reward, gym, time (EAT),
     │                            │      collect from staff, [See this reward], [Report a problem]
     │                            └─ Refused: under review / ended / paused / not available / too many tries / offline
     │
     ├─ My reward cases  /member/rewards/cases
     │       └─ Case  /member/rewards/cases/:id
     │              ├─ case number, status, what happens next, late note
     │              ├─ FitFlex needs more from you → [Your reply] [Send reply]
     │              ├─ Decision + FitFlex's message; [See the reward] when given back
     │              ├─ Appeal (standard cases, within 7 days, once) or why not
     │              ├─ Timeline (opened, info requested, info sent, decided)
     │              └─ What you sent
     │
     └─ Report a problem  …/items/:id/problem/:reference
             ├─ reward, gym, reference, used on
             ├─ within 30 days, or "after 30 days: looked at as an exception"
             ├─ reason (6, from the server's list) + what happened (3–2000)
             └─ Sent: case number, [Open the case]
```

## States (M6C.1)

| State | From the server | Badge | Code button |
|---|---|---|---|
| Ready | `issued`, available | Ready | yes |
| Ends soon | ready and ending within 7 days | Ends soon | yes |
| Given back | ready, with an earlier use marked corrected | Given back to you | yes |
| Not available right now | `paused`, or issued but not available | Not available right now | no |
| Being checked | `being_checked` / `reward_held` | Being checked | no |
| Used | `redeemed` | Used | no |
| Ended | `expired` | Ended | no |
| Cancelled | `voided` | Cancelled | no |

"Being prepared" is the M5 state of a completed card that is not yet issued. It stays on the card screen.

## API used (no backend change in M6c)

| Call | Used for |
|---|---|
| `GET /me/loyalty/rewards`, `GET /me/loyalty/rewards/:id` | details, state, history, linking a card to its reward (campaign + issue time) |
| `GET /me/loyalty/campaigns/:id` | terms (best effort) |
| `POST /me/loyalty/rewards/:id/code` | the code (409/429/503 mapped to member wording) |
| `POST /me/loyalty/redemptions/:reference/dispute` | report a problem |
| `GET /me/loyalty/redemption-cases`, `GET /me/loyalty/redemption-cases/:id` | my cases and one case (the timeline is built from its dated fields) |
| `POST …/redemption-cases/:id/information` | reply to an information request |
| `POST …/redemption-cases/:id/appeal` | standard appeal |

## Accessibility (M6C.5)

- The 6 digits are read one by one ("Reward number 7 9 0 4 9 9").
- The QR has its own label.
- The countdown is a live region that announces every 30 s, not every second.
- Status badges always carry words, never colour alone.
- Tested at 320 px width and at 2× text in Swahili, with no overflow.
- Light and dark themes come from the design system tokens. No new colours.

## Not in M6c

- Partner mobile redemption (M6d) and partner portal redemption (M6e).
- Push or SMS notices (M9).
- Uploads.
- Payments or settlement.
- Corporate, trainer or marketplace rewards.
