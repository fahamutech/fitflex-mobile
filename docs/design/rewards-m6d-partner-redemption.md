# FitFlex Rewards M6d — partner redemption in the app (design note)

Status: built behind `LOYALTY_PARTNER_REDEMPTION` (off), on top of `LOYALTY_REWARDS`. Founder decisions D-R01..D-R66 apply, and D-R62..D-R66 most directly. Swahili is complete but still pending native review (`docs/i18n` register in the parent repo).

## 1. Who sees it (M6D.1)

| Person | Sees Rewards for a gym |
|---|---|
| Owner (`gym_operator`) of that gym | yes |
| Staff (`gym_staff`) with `loyalty_redeem` at that gym | yes |
| Staff with `loyalty_manage` only | no |
| Staff without Rewards permissions | no |
| Partner of another gym | no (that gym never appears in their list) |

The app shows the entries only to people the table allows. The server still decides every request: a 403 `not_allowed` mid-flow, for example after a permission is removed, ends the flow with "You can no longer give rewards at this gym". The app never grants, changes or reads anyone else's permissions.

## 2. Screen map

```
Partner Home ─ "Rewards" quick action (when allowed)
  └─ Rewards hub /owner/rewards                      gym picker (selected gym always shown)
       ├─ Redeem a reward /owner/rewards/:gymId/redeem
       │    scan ─┬─ camera (QR)          validating → validation ─┬─ Confirm → confirming → success
       │          └─ 6-digit entry                               ├─ Reward unavailable → reason → recorded
       │                                                          └─ Cancel → back to scan
       │                                   confirming ─(no answer)→ pending → retry with the same key → success
       ├─ Recent redemptions /owner/rewards/:gymId/history       (filter: all / effective / corrected, load more)
       │    └─ Report mistaken confirmation /owner/rewards/:gymId/history/:reference/correction
       ├─ Correction requests  → cases list, only cases this gym asked for
       └─ Reward cases /owner/rewards/:gymId/cases
            └─ Case /owner/rewards/:gymId/cases/:caseId      timeline, information request, outcome, appeal
```

## 3. Redemption lifecycle (M6D.2–M6D.5)

1. **Scan or type.**
   - A QR is processed only when it is a reward token (`ffr1.`). Anything else (a membership QR, an event ticket, any other QR) is refused on the device and never sent (D-R65). A scan never fulfils anything.
   - The camera stops at the first accepted frame. Repeated frames are ignored while a request is open.
   - Six digits can be typed instead. The field accepts digits only, reads them one by one, and is cleared after sending.
   - Neither tokens nor codes are stored, logged or kept after the screen closes.
2. **Validate** (`POST …/redemptions/validate`). Nothing is used up (D-R51). The screen shows:
   - reward name, image and description, the issuing gym, validity and conditions;
   - the member's first name and last initial;
   - the time left on the validation (120 s from the server).

   No phone number, email, price, memberships, visits or health data is returned or shown.
3. **Confirm.**
   - D-R63 copy: "Confirm only when the reward is available and ready to hand over."
   - One idempotency key is made per validation. A retry reuses it, and the button is disabled while sending. The server checks everything again.
   - **Success** shows "Redemption successful. Please hand over the reward to the member." with the reward, FFR reference, date and time, and gym.
   - Actions after success: Done, Redeem another, View details, and Report a mistaken confirmation while the window is open.
4. **No answer** (network or 5xx):
   - The screen shows **Confirmation pending** and never says to hand the reward over.
   - Retrying sends the same validation and key. The server answers the original result (`idempotent: true`), so member and partner see the same reference and there is never a second redemption.
5. **Reward unavailable** (D-R62):
   - Staff pick a reason (out of stock, damaged, service unavailable, staff unavailable, other) and can add a note, which is required for "other".
   - The validation ends. Nothing is used, the member keeps the reward, and no stock is used.
   - The server records one incident per validation, and a repeat within 24 h is not counted twice.
   - Staff are told to explain to the member that the reward stays valid. No replacement, cash or compensation is offered.
6. **Cancel.** The validation ends and nothing is used. The member's code works until its own end.
7. **Expired validation.** After 120 s the actions are replaced by "Validate again"; a fresh scan or code is needed.
8. **Gym (D-R64).** The selected gym is always shown at the top. Changing gym while a validation is open cancels that validation on the server and returns to scan. Rewards are always validated and confirmed under the gym on screen.

Refusals each get their own message:
- camera denied or unavailable (use the code instead)
- not a reward code
- membership QR
- wrong code (wrong gym answers the same, D-R32)
- code expired or replaced
- already redeemed (with reference)
- reward under review
- redemption paused
- reward expired
- too many tries
- temporary interruption
- no connection
- session ended
- permission removed

## 4. History, corrections and cases (M6D.6–M6D.8)

**History**
- One gym only: reward, reference, member (first name and initial), time, effective or corrected, and whether a correction can still be asked.
- Paged with "Load more" (`?before`) and filtered by status.
- It stays readable while redemption is switched off: the server serves it under `LOYALTY` alone.

**Correction requests**
- Use the existing M6b endpoint, inside the server's window (15 min by default).
- The form asks for a reason, an explanation, and a tick confirming the facts. The screen then shows the case reference.
- The partner never reverses anything. The text says "FitFlex decides; nothing changes until FitFlex approves", and the member keeps their own right to report a problem.

**Cases**
- The list and detail show status, a timeline (opened, information requested or given, decided), FitFlex's question with a reply box, the outcome and FitFlex's message to the partner, and the appeal (once, within 7 days, decided by someone else).
- Escalation shows as "being reviewed" (the server's partner status).
- Members' own submissions and FitFlex's internal notes are never sent to the partner.

## 5. Flags and independence (M6D.10)

- `LOYALTY_PARTNER_REDEMPTION` (build-time, off) together with `LOYALTY_REWARDS` shows the hub. The server is authoritative.
- Redemption (`LOYALTY_REDEEM`), history (`LOYALTY`) and cases (`LOYALTY_REDEMPTION_CORRECTIONS`) are separate server switches. Each screen handles its own 404 `feature_disabled` and says only that part is unavailable, so a redemption outage leaves history and cases working.

## 6. Accessibility and language (M6D.9)

- English and Tanzanian Swahili everywhere, with no placeholders.
- Light and dark themes come from design tokens only.
- Layouts are checked at 320 px wide and 200 % text. Long Swahili wraps and never truncates actions.
- Every icon-only control and the camera view have labels. The countdown is a polite live region, and the code field is announced digit by digit.

## 7. Data kept for M8 (D-R66)

The app adds no measurement of its own. The server already records validation and confirmation times, every attempt outcome (validated, redeemed, cancelled, unavailable, refused with its reason), fulfilment exceptions and cases. That covers time to confirm, success rate, abandoned validations, unavailability, failed reasons, corrections and partner disputes. There is no dashboard in M6d.

## 8. Needs a real device

- Camera scanning on iOS and Android, with real QR glare and distance.
- Camera permission prompts.
- Background and resume during a confirm.

Browser UAT uses a fake camera feed.

## M6d closure (22 Dec 2026): founder decisions D-R67 to D-R71

- **Member notice (D-R62, D-R68):** the reward page shows a warning card for 24 hours after the gym could not hand the reward over. It says who, when and why (structured reason only, never the staff note), that the reward is safe, the protected date, and what to do next. "Tell FitFlex it's still not sorted" can be used once per open incident (`POST /me/loyalty/rewards/:rewardId/fulfilment-report`). After 24 hours the card goes, but the incident stays under "When the gym couldn't hand it over", marked sorted or not sorted.
- **Protected expiry (D-R67):** "Valid until" shows the server's protected date. A line underneath gives the original end date when it moved. If FitFlex is reviewing the reward, the card says it won't expire while FitFlex checks.
- **Time (D-R70):** every transactional Rewards time is 24-hour East Africa Time in both languages: "22 Dec 2026, 00:28 EAT" / "22 Des 2026, 00:28 EAT" (`rewardStamp`, `rewardClock`). Other app times are unchanged.
- **Success (D-R71):** the success heading is gone. A success icon with a screen-reader label sits above the one instruction, "Redemption successful. Please hand over the reward to the member.", inside a live region.
