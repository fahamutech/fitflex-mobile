# Rewards (M5): member API contract

Checked against fitflex-functions RC c6a9e50 (M3 + M4) plus the M5 support PR (#466): by reading the code (contract-checker), and by running the app against that backend. All routes need a signed-in **member**, and `LOYALTY` + `LOYALTY_ENROLMENT` on the server; otherwise 404 `feature_disabled`.

| Route | Body | Answer the app uses |
|---|---|---|
| `GET /me/loyalty/campaigns` (`?gymId=`) | | `campaigns[]`: id, gymId, gymName, endsAt, consentVersion, eligibility, terms |
| `GET /me/loyalty/campaigns/:id` | | `{ campaign, cards[] }` |
| `POST /me/loyalty/campaigns/:id/enrol` | termsId, acceptTerms, consentVersion, idempotencyKey | 201 `{ enrolment }`; 200 + `idempotent` for a repeat |
| `GET /me/loyalty/campaigns/:id/withdrawal` | | `{ enrolmentId, effect }` |
| `POST /me/loyalty/campaigns/:id/withdraw` | acknowledged, enrolmentId | `{ enrolment, effect }` |
| `GET /me/loyalty/cards?all=true` | | `cards[]` (latest 100) |
| `GET /me/loyalty/cards/:id/stamps` | | `stamps[]`: type, businessDate, recordedAt |
| `GET /me/loyalty/visits?limit=50` (M5) | | `visits[]` of the last 90 days |
| `GET /me/loyalty/visits/:checkinId` (M5) | | `{ visit, card }` |
| `POST /me/loyalty/visits/:checkinId/report` (M5) | | 201 `{ reference, status }` |

Not used by the app: `GET …/eligibility` (the campaign already carries it).

| Codes | Values | Unknown value |
|---|---|---|
| Eligibility | visits_required (M5B), eligible, already_enrolled, already_rewarded, campaign_full, campaign_paused, campaign_expired, membership_required, membership_expired, category_excluded; campaign_unavailable, gym_unavailable, programme_unavailable, administrative_restriction | "Not available right now" (also used on purpose for the last four) |
| Campaign status | active, paused, closing, completed, cancelled | collecting |
| Enrolment status | active, left, removed, ended | collecting |
| Completion | `completed` true/false | |
| Reward status | reserved, released, issued, under_review, redeemed, expired, voided | from the card |
| Stamp type | earn, reverse, restore, adjust | "Stamp corrected" |
| Visit status | stamped, reversed, under_review, pending, not_counted | "Doesn't count" |
| Errors | 409 eligibility codes, terms_changed, card_completed, visit_not_eligible, visit_still_processing, already_stamped; 404 not_enrolled, campaign_not_found, card_not_found, visit_not_found; 422; 429 rate_limited; 503 loyalty_unavailable | "Something went wrong" |

- **Dates:** `endsAt` is the midnight (East Africa Time) after the last day. `businessDate` is a plain date.
- **Pagination:** none. Lists are capped (campaigns 50, cards 100, visits 50).
- **Consent:** the app sends only the version whose wording it shows (`rewardsConsentVersion`). Change the wording, that constant and the server's version together.
- **Flags:** the build flag `LOYALTY_REWARDS` only hides the feature. It can never override the server.

**M5B:** campaign terms add `passVisitsRequired`, `passWindowDays` and `welcomeCredits`. `GET /me/loyalty/visits/:checkinId` may return `invitation { campaignId, gymName, rewardName }`.
