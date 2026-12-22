# Rewards (M5): Swahili drafts for native review

Drafts by Claude, using the owner's suggested terms. **Not reviewed by a native speaker.** Every line is tagged `TODO(sw-review)` in `lib/shared/i18n.dart`; members never see the tag. `{n}`, `{date}` and similar are filled in by the app.

**Second pass (2026-12-20).** All lines were re-read for natural Tanzanian wording and consistency. Changes made:
- Agreement: active cards are *zinazoendelea*; remaining visits use *Imebaki / Zimebaki*.
- "Expired" is *umeisha muda* throughout; *Uanachama umeisha* alone read as "membership is finished".
- QR: *kuonyesha QR code yako / kuskani QR code ya gym*, the verbs used elsewhere in the app.
- Clearer leaving, privacy, waiting and review lines.
- Ten new lines (Home invitation, Activity link, report waiting time, request answers, show more).

This is still a careful second-language review, not a native one.

Points to decide:
- "ziara" (visit) and "kuingia" (check-in) are both used. Is one clearer?
- "Gym" and "QR code" are left as they are, as elsewhere in the app.
- "Zawadi Zangu" is both the page title and a section name. OK?
- The terms, consent and privacy lines also need counsel's approval.

| Key | English | Swahili draft |
|---|---|---|
| `rewards.title` | My Rewards | Zawadi Zangu |
| `rewards.tile` | Stamp cards and rewards from your gyms | Kadi za mihuri na zawadi kutoka kwenye gym zako |
| `rewards.unavailable.title` | Rewards aren't available right now | Zawadi hazipatikani kwa sasa |
| `rewards.unavailable.body` | Please try again later. Your stamps and rewards are safe. | Tafadhali jaribu tena baadaye. Mihuri na zawadi zako ziko salama. |
| `rewards.empty.title` | No rewards yet | Bado hakuna zawadi |
| `rewards.empty.body` | When a gym where you're a member offers a reward, it shows here. | Gym ambayo wewe ni mwanachama ikitoa zawadi, itaonekana hapa. |
| `rewards.summary.active.one` | 1 active stamp card | Kadi 1 ya mihuri inayoendelea |
| `rewards.summary.active.many` | {n} active stamp cards | Kadi {n} za mihuri zinazoendelea |
| `rewards.summary.completed.one` | 1 completed card | Kadi 1 imekamilika |
| `rewards.summary.completed.many` | {n} completed cards | Kadi {n} zimekamilika |
| `rewards.summary.ready.one` | 1 reward ready | Zawadi 1 iko tayari |
| `rewards.summary.ready.many` | {n} rewards ready | Zawadi {n} ziko tayari |
| `rewards.summary.expiring.one` | 1 reward with less than a week left | Zawadi 1 imebakiwa na chini ya wiki moja |
| `rewards.summary.expiring.many` | {n} rewards with less than a week left | Zawadi {n} zimebakiwa na chini ya wiki moja |
| `rewards.section.ready` | My rewards | Zawadi zangu |
| `rewards.section.active` | My stamp cards | Kadi zangu za mihuri |
| `rewards.section.completed` | Completed cards | Kadi zilizokamilika |
| `rewards.section.discover` | Available rewards | Zawadi zinazopatikana |
| `rewards.section.gym` | Rewards at this gym | Zawadi katika gym hii |
| `rewards.history` | Reward history | Historia ya zawadi |
| `rewards.history.hint` | Cards that have ended and rewards you've had | Kadi zilizoisha na zawadi ulizopata |
| `rewards.history.empty` | Nothing here yet | Bado hakuna kitu hapa |
| `rewards.history.emptyBody` | Cards that end, and rewards you use, are kept here. | Kadi zilizoisha, na zawadi ulizotumia, huhifadhiwa hapa. |
| `rewards.missing` | Missing stamp | Muhuri unaokosekana |
| `rewards.missing.hint` | Check what each of your visits did | Angalia kila ziara yako ilihesabiwaje |
| `rewards.help.hint` | Ask FitFlex about your rewards | Uliza FitFlex kuhusu zawadi zako |
| `rewards.home.title` | My rewards | Zawadi zangu |
| `rewards.home.seeAll` | See all | Ona zote |
| `rewards.progress` | {n} of {total} qualifying visits completed | Ziara {n} kati ya {total} zinazohesabiwa zimekamilika |
| `rewards.remaining.one` | 1 more qualifying visit to complete your card. | Imebaki ziara 1 inayohesabiwa ili kukamilisha kadi yako. |
| `rewards.remaining.many` | {n} more qualifying visits to complete your card. | Zimebaki ziara {n} zinazohesabiwa ili kukamilisha kadi yako. |
| `rewards.lastVisit` | Last qualifying visit: {date} | Ziara ya mwisho iliyohesabiwa: {date} |
| `rewards.noVisits` | No qualifying visits yet | Bado hakuna ziara iliyohesabiwa |
| `rewards.endsOn` | Runs until {date} | Inaendelea hadi {date} |
| `rewards.joinedOn` | Joined {date} | Ulijiunga {date} |
| `rewards.view` | View progress | Angalia maendeleo |
| `rewards.state.collecting` | Collecting stamps | Unakusanya mihuri |
| `rewards.state.membershipExpired` | Membership expired | Uanachama umeisha muda |
| `rewards.state.paused` | Paused | Imesitishwa kwa muda |
| `rewards.state.closing` | Closing | Inafungwa |
| `rewards.state.completed` | Card completed | Kadi imekamilika |
| `rewards.state.ready` | Reward ready | Zawadi iko tayari |
| `rewards.state.underReview` | Being checked | Inakaguliwa |
| `rewards.state.redeemed` | Used | Imeshatumika |
| `rewards.state.rewardExpired` | Reward expired | Muda wa zawadi umeisha |
| `rewards.state.rewardCancelled` | Reward cancelled | Zawadi imefutwa |
| `rewards.state.campaignEnded` | Ended | Imeisha |
| `rewards.state.campaignCancelled` | Campaign cancelled | Kampeni imefutwa |
| `rewards.state.left` | You left | Ulijiondoa |
| `rewards.state.removed` | Removed by FitFlex | Umeondolewa na FitFlex |
| `rewards.note.membershipExpired` | Your stamps are kept. Renew your membership at this gym to keep collecting. | Mihuri yako imehifadhiwa. Huisha uanachama wako katika gym hii ili uendelee kukusanya. |
| `rewards.note.paused` | This programme is paused. Your stamps are kept, but visits during the pause don't count. | Mpango huu umesitishwa kwa muda. Mihuri yako imehifadhiwa, lakini ziara za kipindi hiki hazihesabiwi. |
| `rewards.note.closing` | This programme has ended. We're checking the last visits. | Mpango huu umeisha. Tunakagua ziara za mwisho. |
| `rewards.note.completed` | Well done! Your reward is being prepared. We'll show it here when it's ready. | Hongera! Zawadi yako inaandaliwa. Tutaionyesha hapa ikiwa tayari. |
| `rewards.note.ready` | Your reward is ready. You'll be able to use it from this page soon. | Zawadi yako iko tayari. Hivi karibuni utaweza kuitumia kupitia ukurasa huu. |
| `rewards.note.readyUntil` | Your reward is ready until {date}. You'll be able to use it from this page soon. | Zawadi yako iko tayari hadi {date}. Hivi karibuni utaweza kuitumia kupitia ukurasa huu. |
| `rewards.note.underReview` | We're checking this reward. The time left to use it is protected while we do. | Tunaikagua zawadi hii. Muda uliobaki wa kuitumia unalindwa wakati wa ukaguzi. |
| `rewards.note.removed` | You can't take part in this programme. Contact FitFlex if you have questions. | Huwezi kushiriki katika mpango huu. Wasiliana na FitFlex ukiwa na maswali. |
| `rewards.eligibility.eligible` | You can join | Unaweza kujiunga |
| `rewards.eligibility.already_enrolled` | You're taking part | Unashiriki |
| `rewards.eligibility.already_rewarded` | You've already completed this one | Tayari umekamilisha mpango huu |
| `rewards.eligibility.campaign_full` | All places are taken | Nafasi zote zimejaa |
| `rewards.eligibility.campaign_paused` | Paused by the gym | Gym imesitisha kwa muda |
| `rewards.eligibility.campaign_expired` | This programme has ended | Mpango huu umeisha |
| `rewards.eligibility.membership_required` | For members of this gym | Kwa wanachama wa gym hii |
| `rewards.eligibility.membership_expired` | Your membership at this gym has expired | Uanachama wako katika gym hii umeisha muda |
| `rewards.eligibility.category_excluded` | Not available with your membership type | Haipatikani kwa aina ya uanachama wako |
| `rewards.eligibility.unavailable` | Not available right now | Haipatikani kwa sasa |
| `rewards.campaign.title` | Reward | Zawadi |
| `rewards.campaign.from` | From {gym} | Kutoka {gym} |
| `rewards.campaign.visits` | {n} qualifying visits | Ziara {n} zinazohesabiwa |
| `rewards.campaign.how` | How it works | Jinsi inavyofanya kazi |
| `rewards.rule.visits` | Complete {n} qualifying visits at {gym} by {date}. | Kamilisha ziara {n} zinazohesabiwa katika {gym} hadi {date}. |
| `rewards.rule.scan` | Check in with your QR code, or scan the gym's. Visits added by hand don't count. | Ingia kwa kuonyesha QR code yako au kwa kuskani QR code ya gym. Ziara zilizoandikwa kwa mkono hazihesabiwi. |
| `rewards.rule.direct` | Visits with your membership at this gym count. Visits with a FitFlex Pass, a sponsor or a trainer don't. | Ziara kwa uanachama wako wa gym hii zinahesabiwa. Ziara kwa FitFlex Pass, mdhamini au mkufunzi hazihesabiwi. |
| `rewards.rule.daily` | At most {n} stamp a day. Take rest days: there's no need to come every day. | Muhuri {n} tu kwa siku. Pumzika pia: si lazima uje kila siku. |
| `rewards.rule.after` | Only visits after you join count. | Ziara za baada ya kujiunga tu ndizo zinazohesabiwa. |
| `rewards.rule.validity` | Once your reward is ready, you have {n} days to use it. | Zawadi ikiwa tayari, una siku {n} za kuitumia. |
| `rewards.rule.once` | One reward per member. | Zawadi moja kwa kila mwanachama. |
| `rewards.terms` | Terms and conditions | Vigezo na masharti |
| `rewards.privacy.title` | How your information is used | Jinsi taarifa zako zinavyotumika |
| `rewards.privacy.body` | FitFlex uses your check-ins at this gym to count your stamps. We keep a record of when you joined and the terms you accepted. The gym provides the reward. | FitFlex hutumia rekodi zako za kuingia katika gym hii kuhesabu mihuri yako. Tunahifadhi kumbukumbu ya ulipojiunga na masharti uliyokubali. Gym ndiyo hutoa zawadi. |
| `rewards.accept` | I have read and accept the terms and conditions | Nimesoma na ninakubali vigezo na masharti |
| `rewards.join` | Join programme | Jiunge na mpango |
| `rewards.joined` | You've joined. Your next qualifying visit earns your first stamp. | Umejiunga. Ziara yako ijayo inayohesabiwa itakupa muhuri wako wa kwanza. |
| `rewards.termsChanged` | The terms changed while you were reading. Please read the new terms and accept them to join. | Masharti yamebadilika ulipokuwa unasoma. Tafadhali soma masharti mapya na uyakubali ili kujiunga. |
| `rewards.seeGym` | See membership options | Angalia aina za uanachama |
| `rewards.viewCard` | View my card | Angalia kadi yangu |
| `rewards.card.title` | Stamp card | Kadi ya mihuri |
| `rewards.stamps.title` | Stamp history | Historia ya mihuri |
| `rewards.stamps.empty` | Your stamps will show here after your first qualifying visit. | Mihuri yako itaonekana hapa baada ya ziara ya kwanza inayohesabiwa. |
| `rewards.stamp.earn` | Stamp earned | Umepata muhuri |
| `rewards.stamp.reverse` | Stamp taken back | Muhuri umeondolewa |
| `rewards.stamp.restore` | Stamp given back | Muhuri umerudishwa |
| `rewards.stamp.adjust` | Stamp corrected | Muhuri umesahihishwa |
| `rewards.stamp.reverse.why` | This visit is being checked or was cancelled. | Ziara hii inakaguliwa au ilifutwa. |
| `rewards.stamp.restore.why` | The visit was checked and counts. | Ziara ilikaguliwa na inahesabiwa. |
| `rewards.stamp.visitOn` | Visit on {date} | Ziara ya {date} |
| `rewards.leave` | Leave programme | Jiondoe kwenye mpango |
| `rewards.leave.title` | Leave this programme? | Ujiondoe kwenye mpango huu? |
| `rewards.leave.progress` | You have {n} of {total} stamps. They stay in your history, but they won't count if you join again. | Una mihuri {n} kati ya {total}. Itabaki kwenye historia yako, lakini haitahesabiwa ukijiunga tena. |
| `rewards.leave.place` | Your place, and the reward kept for you, is given up. | Utaachilia nafasi yako na zawadi uliyowekewa. |
| `rewards.leave.rejoin` | You can join again only if there are places left. You'd accept the terms again and start from 0. | Unaweza kujiunga tena ikiwa tu bado kuna nafasi. Utakubali masharti upya na kuanza kutoka 0. |
| `rewards.leave.kept` | Rewards you've already earned stay yours. | Zawadi ulizokwisha kupata zinabaki kuwa zako. |
| `rewards.leave.confirm` | Leave | Jiondoe |
| `rewards.leave.stay` | Stay | Baki |
| `rewards.left` | You've left the programme. | Umejiondoa kwenye mpango. |
| `rewards.checkin.earned` | You earned a stamp | Umepata muhuri |
| `rewards.checkin.completed` | You completed your card! | Umekamilisha kadi yako! |
| `rewards.checkin.pending` | Your visit is confirmed. Your rewards progress will update shortly. | Ziara yako imethibitishwa. Maendeleo ya zawadi zako yatasasishwa baada ya muda mfupi. |
| `rewards.visits.intro` | Your latest check-ins (up to 50, from the last 90 days) at gyms where you have a stamp card. | Kuingia kwako kwa hivi karibuni (hadi 50, ndani ya siku 90 zilizopita) katika gym ambazo una kadi ya mihuri. |
| `rewards.visits.empty` | No visits to show | Hakuna ziara za kuonyesha |
| `rewards.visits.emptyBody` | Check-ins at gyms where you have a stamp card show here. | Kuingia kwenye gym ambazo una kadi ya mihuri kutaonekana hapa. |
| `rewards.visit.stamped` | Stamp earned | Umepata muhuri |
| `rewards.visit.reversed` | Stamp taken back | Muhuri umeondolewa |
| `rewards.visit.under_review` | Being checked | Inakaguliwa |
| `rewards.visit.pending` | Not processed yet | Bado haijashughulikiwa |
| `rewards.visit.not_counted` | Doesn't count | Haihesabiwi |
| `rewards.visitReason.day_already_counted` | You already have a stamp for this day. | Tayari una muhuri wa siku hii. |
| `rewards.visitReason.card_complete` | Your card was already complete. | Kadi yako ilikuwa imekamilika tayari. |
| `rewards.visitReason.not_joined_at_visit` | You weren't taking part on this day. | Hukuwa unashiriki siku hii. |
| `rewards.visitReason.campaign_not_running` | The programme wasn't running on this day. | Mpango haukuwa unaendelea siku hii. |
| `rewards.visitReason.programme_not_running` | Rewards wasn't available on this day. | Mpango wa Zawadi haukuwa ukifanya kazi siku hii. |
| `rewards.visitReason.visit_type` | This kind of visit doesn't count towards stamps. | Aina hii ya ziara haihesabiwi kwa mihuri. |
| `rewards.visitReason.visit_not_valid` | This check-in was cancelled or is being checked. | Kuingia huku kulifutwa au kunakaguliwa. |
| `rewards.visitReason.other` | This visit doesn't count towards this programme. | Ziara hii haihesabiwi katika mpango huu. |
| `rewards.report` | Ask FitFlex to check | Omba FitFlex wakague |
| `rewards.report.sent` | Thanks. We'll check this visit. | Asante. Tutakagua ziara hii. |
| `rewards.report.reference` | Reference: {ref} | Namba ya kumbukumbu: {ref} |
| `rewards.error.generic` | Something went wrong. Please try again. | Kuna hitilafu. Tafadhali jaribu tena. |
| `rewards.error.terms_changed` | The terms changed. Please read them again. | Masharti yamebadilika. Tafadhali yasome tena. |
| `rewards.error.card_completed` | Your card is complete, so your reward is kept for you. You can't leave now. | Kadi yako imekamilika, hivyo zawadi yako imehifadhiwa. Huwezi kujiondoa sasa. |
| `rewards.error.not_enrolled` | You're not taking part in this programme. | Hushiriki katika mpango huu. |
| `rewards.error.campaign_not_found` | This programme is no longer available. | Mpango huu haupatikani tena. |
| `rewards.error.card_not_found` | We couldn't find this card. | Hatukuipata kadi hii. |
| `rewards.error.already_stamped` | This visit already has its stamp. | Ziara hii tayari ina muhuri wake. |
| `rewards.error.visit_not_eligible` | This visit doesn't count towards stamps. | Ziara hii haihesabiwi kwa mihuri. |
| `rewards.error.visit_still_processing` | This visit is still being processed. Please check again in an hour. | Ziara hii bado inashughulikiwa. Tafadhali angalia tena baada ya saa moja. |
| `rewards.error.rate_limited` | That was a lot of tries. Please wait a minute. | Umejaribu mara nyingi sana. Tafadhali subiri dakika moja. |
| `rewards.state.notCounting` | Not available right now | Haipatikani kwa sasa |
| `rewards.note.notCounting` | New visits may not count at the moment. Your stamps are kept. | Ziara mpya huenda zisihesabiwe kwa sasa. Mihuri yako imehifadhiwa. |
| `rewards.updateApp` | The terms for joining have been updated. Please update your FitFlex app to join. | Masharti ya kujiunga yamesasishwa. Tafadhali sasisha app yako ya FitFlex ili kujiunga. |
| `rewards.home.offer` | Your visits to {gym} qualify you to join its rewards programme. Join and earn rewards on future qualifying visits. | Ziara zako katika {gym} zinakuwezesha kujiunga na mpango wake wa zawadi. Jiunge upate zawadi kwa ziara zijazo zinazohesabiwa. |
| `rewards.activity.link` | See your stamp card at this gym | Angalia kadi yako ya mihuri ya gym hii |
| `rewards.more` | Show more | Onyesha zaidi |
| `rewards.report.wait` | Stamps usually appear within a few minutes. If it's still missing after an hour, you can ask us to check. | Kwa kawaida mihuri huonekana ndani ya dakika chache. Ikiwa bado haipo baada ya saa moja, unaweza kutuomba tukague. |
| `rewards.report.waitUntil` | Stamps usually appear within a few minutes. If it's still missing, you can ask us to check from {time}. | Kwa kawaida mihuri huonekana ndani ya dakika chache. Ikiwa bado haipo, unaweza kutuomba tukague kuanzia saa {time}. |
| `rewards.request.open` | You asked us to check this visit. We'll update it here. | Uliomba tukague ziara hii. Tutaweka jibu hapa. |
| `rewards.request.stamp_added` | We checked: your stamp has been added. | Tumekagua: muhuri wako umeongezwa. |
| `rewards.request.claim_upheld` | We checked and agree with you. We'll contact you about the next step. | Tumekagua na tunakubaliana nawe. Tutawasiliana nawe kuhusu hatua inayofuata. |
| `rewards.request.no_stamp` | We checked: this visit doesn't count towards a stamp. Contact us if you have questions. | Tumekagua: ziara hii haihesabiwi kwa muhuri. Wasiliana nasi ukiwa na maswali. |
| `rewards.request.closed` | We've finished checking this visit. Contact us if you have questions. | Tumemaliza kukagua ziara hii. Wasiliana nasi ukiwa na maswali. |
| `rewards.eligibility.visits_required` | Visit with your FitFlex Pass to join | Tembelea kwa FitFlex Pass yako ili ujiunge |
| `rewards.rule.both` | Visits with your membership at this gym or with a FitFlex Pass count. Visits with a sponsor or a trainer don't. | Ziara kwa uanachama wako wa gym hii au kwa FitFlex Pass zinahesabiwa. Ziara kwa mdhamini au mkufunzi hazihesabiwi. |
| `rewards.rule.pass` | Visits with a FitFlex Pass count. Visits with a sponsor or a trainer don't. | Ziara kwa FitFlex Pass zinahesabiwa. Ziara kwa mdhamini au mkufunzi hazihesabiwi. |
| `rewards.rule.passJoin.one` | FitFlex Pass members can join after 1 visit to {gym} in the last {days} days. | Wenye FitFlex Pass wanaweza kujiunga baada ya ziara 1 katika {gym} ndani ya siku {days} zilizopita. |
| `rewards.rule.passJoin.many` | FitFlex Pass members can join after {n} visits to {gym} in the last {days} days. | Wenye FitFlex Pass wanaweza kujiunga baada ya ziara {n} katika {gym} ndani ya siku {days} zilizopita. |
| `rewards.rule.welcome` | The first time you join, up to {n} of your recent qualifying visits during this programme count towards your card. Rejoining later starts at zero. | Ukijiunga mara ya kwanza, hadi ziara {n} zako za karibuni zinazohesabiwa katika kipindi cha mpango huu zitahesabiwa kwenye kadi yako. Ukijiunga tena baadaye unaanza upya kutoka sifuri. |
| `rewards.invite.title` | You can join this gym's rewards | Unaweza kujiunga na zawadi za gym hii |
| `rewards.invite.body` | Your visit qualifies you to join {gym}'s rewards programme ({reward}). Join and earn rewards on future qualifying visits. | Ziara yako inakuwezesha kujiunga na mpango wa zawadi wa {gym} ({reward}). Jiunge upate zawadi kwa ziara zijazo zinazohesabiwa. |
| `rewards.invite.action` | See the programme | Angalia mpango |
