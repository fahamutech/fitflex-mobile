# Swahili drafts for native review (28 Dec 2026)

**These are drafts. They have not been reviewed by a native Swahili speaker.** They were machine-drafted on 28 Dec 2026, on the owner's decision of that day, to replace the 586 strings that were showing a visible `[SW-PENDING]` marker followed by English in the Swahili app. Financial and legal lines also need Tanzanian counsel; the billing explanations (`pcc.terms.*`) are themselves drafts in English.

Every line below is tagged `TODO(sw-review)` in `lib/shared/i18n.dart` (`grep -n "TODO(sw-review)" lib/shared/i18n.dart`); users never see the tag. `{n}`, `{date}`, `{amount}` and similar are filled in by the app and must stay exactly as written. Numbers, prices, USSD codes and brand names (FitFlex, AzamPay, CRDB, NMB, SIM Banking) are unchanged from the English.

How to review: correct the "Swahili draft" column in place, or write the key and the corrected line in a message. Part A is the priority: money, billing, tax and refusal wording, where a wrong word can mislead someone about a payment.

Added later the same day (section A13): the 106 strings that showed a second marker, `[SW pending review]`, followed by English. These are the 105 gym-pass strings (`gymPass.*`) and `ownerScan.passUntil`. They are drafted and tagged the same way, which makes 692 drafts in Parts A and B as first counted. No string in the app's own Swahili now shows a pending marker.

Added after that, and counted separately: B4 (13 `report.*` keys), B5 (20 `acquisition.*` keys), B6 (3 iPhone-only keys) and A14 (2 iOS permission prompts, which live in `ios/Runner/sw.lproj/InfoPlist.strings`, not in `i18n.dart`). **The workbook now holds 728 app strings (572 in Part A, 156 in Part B) and 2 iOS permission prompts: 730 drafts.**

Second pass, 28 Dec 2026: a non-native audit of these drafts changed 12 lines (`pcc.pay.reversed`, `pcc.pay.reversed.d`, `pcc.pv.cancel`, `error.reason.renewalAlreadyScheduled`, `error.reason.upgradePlanNotActive`, `programmes.state.missed`, `programmes.replaceBody`, `programmes.startInPast`, `programmes.sum.checkins`, `programmes.doneCheckinAt`, `events.handover.notSent`, `acquisition.body`) and the two iOS location prompts. The rows below show the new wording. They are still drafts.

## Terms used (taken from Swahili already in the app)

| English | Swahili used | Source |
|---|---|---|
| gym / trainer / PIN / QR / SMS / TIN / VRN / VAT | unchanged | existing app copy |
| pass | pasi | existing |
| plan (training plan and billing plan) | mpango | existing |
| check in / checked in | ingia gym / umeingia | existing (`checkin.title`, `checkin.done`) |
| workout | mazoezi | existing |
| set / rest / streak | seti / mapumziko / mfululizo | existing |
| mobile money | mtandao wa simu | existing (`momo.title`) |
| payment request / prompt | ombi la malipo | existing (`momo.send`) |
| approve (on the phone) | kubali | existing (`momo.intro`) |
| invoice | ankara | existing |
| refund | marejesho | existing |
| credit note | hati ya marejesho | existing |
| due / overdue | mwisho wa kulipa / imechelewa | existing (vendor) |
| balance (still owed) | kiasi kinachodaiwa | existing (`vendor.doc.balanceDue`) |
| enquiry | ulizo (maulizo) | existing (`enquiry.kindEnquiry`) |
| being checked / under review | inakaguliwa | existing |
| reference | namba ya kumbukumbu | existing |
| place (event) | tiketi | existing (`events.claim.title`) |
| kit | vifaa vya mbio | existing |
| runner | mkimbiaji | existing |
| leaderboard / badge | msimamo / beji | existing |
| staff member / owner | mfanyakazi / mmiliki | existing |
| support | msaada wa FitFlex | existing |
| feature | kipengele | existing |
| membership | uanachama | existing (`member.membership`) |
| valid until | inatumika hadi | existing (`benefits.validUntil`) |
| price / terms | bei / masharti | existing |
| transaction ID | namba ya muamala | existing (`manualPay.idLabel`) |
| invite / invitation | alika / mwaliko | existing (`friendInvite.*`) |
| pause | sitisha | existing (`goal.pause`) |
| active / expired / cancelled (status) | hai / imeisha muda / imeghairiwa | existing (`status.active`, `invite.status.*`) |
| tap | gusa | existing |

## Points to decide (new terms with no precedent in the app)

- **Programme** is *programu*; **plan** stays *mpango*. Rewards already uses *mpango* for "programme", but here both words appear in one sentence ("You're on {plan}. Starting {programme} ends it."), so they need different words. Is *programu* right, or should it be something else?
- **Add-on** is *nyongeza*. **Grace period** is *muda wa ziada* (not *nyongeza*, to keep the two apart).
- **Billing** is *bili* ("Plans & billing" = *Mipango na bili*; billing details = *taarifa za bili*; billing owner = *mmiliki wa bili*). Alternative: *malipo ya huduma*.
- **Account credit** is *salio la akaunti*; "not cash" is *si pesa taslimu*; "cannot be withdrawn" is *haliwezi kutolewa*.
- **Credited** (invoice status and amount row) is *Imerejeshwa kwa hati ya marejesho* / *Kilichorejeshwa*. This assumes "credited" means a credit note was raised against the invoice. **DO NOT SHIP WITHOUT FINANCE CONFIRMATION**: `pcc.bill.inv.credited` and `pcc.bill.credited` are left as first drafted until finance confirms what "credited" means here. If it means something else (for example, paid from account credit), both lines are wrong.
- **Applied** (a payment applied to an invoice or account) uses *-ingiza* (*imeingizwa kwenye ankara*). Alternative: *-tumika*, as in `momo.heldBody`.
- **Renewal / renews** (billing plan) uses *-huisha* (*kuhuishwa kunakofuata*, *haitahuishwa*). Member-side copy uses *kulipia tena* / *kuendeleza*. `error.reason.renewalAlreadyScheduled` now avoids the word: *Tayari una mpango unaofuata unaosubiri* ("you already have a next plan waiting"). See "Cross-product terms" below.
- **Free trial** is *jaribio la bure*. **TEST** (data, tax, documents) is *MAJARIBIO*, kept in capitals. **SANDBOX** is left as AzamPay writes it.
- **Fiscal receipt** is *risiti ya kodi*. Would *risiti ya EFD* be clearer to a Tanzanian business owner, and is it accurate?
- **Tax configuration** is *mpangilio wa kodi*. **Legal name / trading name** are *jina la kisheria / jina la biashara*.
- **Dispute** (usage) is *pinga* (verb) / *pingamizi* (noun). Events already uses *swali* for a results query.
- **"FitFlex Free" / "the Free plan"**: the plan name is left as *Free* (*mpango wa Free*) so it matches the plan name the server sends. Elsewhere the app translates "Free" as *Bure*.
- **"I have paid" / "I have already paid"** are both *Nimeshalipa*, so the quoted button name matches the button.
- **Mobile money wallet** (the M-Pesa / Mixx / Airtel choice) is *mtandao wa simu unaolipia*, not *pochi*.
- **One-time code** (bank OTP) is *msimbo wa mara moja*.
- **USSD menu names** in the CRDB and NMB steps ("7 Other services", "Link AzamPay Account", "8 More", "Register Sarafu", "Select Account No") are left exactly as in English. If the banks show these menus in Swahili, the steps need the Swahili menu names.
- **Clip** (exercise video) is *video*; **video player** is *kicheza video*.
- **Any** (filter value) is *Yoyote* for all four filters; Swahili agreement differs by noun (*lolote*, *chochote*, *popote*).
- **Done / Missed** for a programme day are *Imekamilika / Haikufanyika* ("was not done"; changed from *Imekosekana*, which reads as "is missing").
- `events.handover.notSent` ends "Use Resend link." in English. The button that sends the link again is `events.invite.resend`, which reads "Send invitation again" / *Tuma mwaliko tena*, so the draft now ends *Gusa Tuma mwaliko tena.* The English line still names a button ("Resend link") that does not exist under that name; it was left as it is.
- **Reversed** (payment state) is *Yamebatilishwa* ("cancelled / made void"), changed from *Yamerudishwa* ("returned"), because a reversal is not a refund to the payer.
- **"No longer active"** for a pass is *si hai tena*, using the status word *hai* (`status.active`).
- **"Nothing is refunded"** in `pcc.pv.cancel` is now *Hakuna pesa itakayorejeshwa*, the same words as the gym-pass lines `gymPass.removeBody` and `gymPass.leaveBody` in A13.
- `programmes.doneCheckinAt` is *umeingia gym saa {time}*: `{time}` is a clock time (hours and minutes, for example 14:30), so *saa* fits.
- `pcc.bill.open` stays *Fungua*: it is the label of the button that opens an invoice, not an invoice status.
- `pcc.mock.label` "MOCKED for testing" is *JIBU LA KUIGIZA kwa majaribio*.

Cross-product terms to settle before native review (the app, the portal and the website should use one word each; these were left unchanged here):

- **Mobile money**: *mtandao wa simu* in the app (`momo.title`); the website is reported to use *pesa ya simu*.
- **Trainer**: *trainer* / *ma-trainer* in the app; the portal and website are reported to use *mkufunzi / wakufunzi*.
- **Renew / renewal**: *-huisha* in Plans & billing (`pcc.*`), *kulipia tena* / *kuendeleza* in member copy.
- **App**: *app* in the app's own copy (*ndani ya app*); *programu* is used here for a training programme, so it cannot also mean "app".
- **Check in / check-in**: *ingia gym* / *kuingia gym* in member copy; *Mahudhurio* on the owner side (`tour.checkin`).
- **Any** (`programmes.filter.any`): *Yoyote* for all four filters, left unchanged; see the agreement note above.

The website and portal wording above is as reported by the audit; it was not re-checked from this repo.

Gym passes (section A13):

- **Gym pass** is *pasi ya gym*, and **FitFlex Pass** keeps its product name, as elsewhere in the app. The section title "Gym Membership Plans" is *Mipango ya Uanachama wa Gym*, while the items in it are called *pasi*. Is the mix of *mpango* and *pasi* clear to a member?
- **Individual / Couples / Group** are *Binafsi (mtu 1) / Wawili (watu 2) / Kikundi (hadi watu {n})*. Alternatives for couples: *Wenzi*, *Watu wawili*.
- **Durations** put the number after the noun: *Siku {n}*, *Wiki {n}*, *Mwezi {n}* (one) and *Miezi {n}* (more than one). Day and week have the same Swahili for one and many.
- **"This pass covers you" / "Passes I'm covered by"** use *-jumuisha* (*Pasi hii inakujumuisha wewe*, *Pasi zinazonijumuisha*). Alternative: *Pasi nilizoongezwa*.
- **The buyer** is *mnunuzi (wa pasi)*; "the person who bought the pass" is *aliyenunua pasi*.
- **Place** (a seat on a shared pass) is *nafasi*. Events uses *tiketi* for "place", which does not fit here.
- **Active** for a person on a pass is *Hai*, following `member.status_active`. For a person, would *Anaruhusiwa* or *Anatumia* read better? **Suspended / Removed** for a person are *Amesimamishwa / Ameondolewa*.
- **Pause entry / Let back in** are *Sitisha kuingia / Ruhusu kuingia tena*.
- **Leave this pass** is *Jitoe kwenye pasi hii*. **"This is permanent"** is *Hatua hii ni ya kudumu*.
- **"Nothing is refunded"** is *Hakuna pesa itakayorejeshwa*. This is refund wording and should be checked with the terms.
- **"People you add are told, not asked to approve"** is *wanajulishwa tu, hawaombwi kukubali*.
- **"Check the contacts" / "a valid contact"** are written out as *namba au barua pepe*, because *anwani* or *mawasiliano* alone is unclear.
- **"tap Buy again"** (`gymPass.error.priceChanged*`) names the button as it is written in Swahili: *uguse Nunua pasi tena*.
- **Wait times** (`gymPass.wait.*`) are lower case (*sekunde {n}*, *dakika {n}*) because the app puts them inside "Jaribu tena baada ya {time}."
- `gymPass.payLater` names the page *Pasi zangu za gym*, the same as its title `gymPass.mineTitle`.

Six values are the same in both languages on purpose: `programmes.more` (+{n}), `programmes.type.gym` (Gym), `pcc.ent.origin.none` (—), `pcc.cat.perPeriod` and `pcc.ao.price` ({price} {period}), `pcc.help.fitflex` (FitFlex).

## Part A. Priority for native review: financial and legal wording (572 keys, plus the 2 iOS permission prompts in A14)

### A1. Mobile money, bank, payment page, renewals and payment refusals (`momo.*`, `error.reason.*`, `renewal.*`, `shop.payNothingOpen`) — 47 keys

| Key | English | Swahili draft |
|---|---|---|
| `momo.wallet` | Mobile money wallet | Mtandao wa simu unaolipia |
| `error.reason.networkRequired` | Choose the mobile money wallet you are paying from, then try again. | Chagua mtandao wa simu unaolipia, kisha ujaribu tena. |
| `error.reason.renewalAlreadyScheduled` | You already have a renewal waiting. It starts when your current plan ends. | Tayari una mpango unaofuata unaosubiri. Utaanza mpango wako wa sasa utakapoisha. |
| `renewal.nextPass` | Your next pass ({tier}) starts on {date} | Pasi yako inayofuata ({tier}) itaanza {date} |
| `renewal.nextGymPlan` | Your next plan at {gym} starts on {date} | Mpango wako unaofuata wa {gym} utaanza {date} |
| `renewal.nextGymPlanGeneric` | Your next gym plan starts on {date} | Mpango wako unaofuata wa gym utaanza {date} |
| `momo.endedTitle` | The payment request has ended | Ombi la malipo limeisha |
| `momo.endedBody` | It was not approved on your phone, or it timed out. You can send the payment request again. If money has already left your account, do not pay again: contact FitFlex support. | Halikukubaliwa kwenye simu yako, au muda wake uliisha. Unaweza kutuma ombi la malipo tena. Ikiwa pesa tayari imetoka kwenye akaunti yako, usilipe tena: wasiliana na msaada wa FitFlex. |
| `momo.sendAgain` | Send the payment request again | Tuma ombi la malipo tena |
| `momo.held.noOpenAttempt` | Your payment arrived after this payment request had ended, so our team will check it. You do not need to pay again. | Malipo yako yalifika baada ya ombi hili la malipo kuisha, kwa hiyo timu yetu itayakagua. Huhitaji kulipa tena. |
| `error.reason.orderBuyerMismatch` | This order belongs to another account, so it cannot be paid from here. | Oda hii ni ya akaunti nyingine, kwa hiyo haiwezi kulipiwa kutoka hapa. |
| `error.reason.orderAmountMismatch` | The amount of this payment does not match the order, so no payment request was sent. Please contact FitFlex support. | Kiasi cha malipo haya hakilingani na oda, kwa hiyo hakuna ombi la malipo lililotumwa. Tafadhali wasiliana na msaada wa FitFlex. |
| `momo.method` | How to pay | Njia ya kulipa |
| `momo.method.mobile_money` | Mobile money | Mtandao wa simu |
| `momo.method.bank` | Bank account | Akaunti ya benki |
| `momo.method.page` | AzamPay page | Ukurasa wa AzamPay |
| `momo.checkNowPlain` | Check now | Angalia sasa |
| `momo.bank.intro` | Pay from your bank account with a one-time code from your bank. | Lipa kutoka akaunti yako ya benki kwa msimbo wa mara moja kutoka benki yako. |
| `momo.bank.bank` | Bank | Benki |
| `momo.bank.chooseBank` | Choose your bank. | Chagua benki yako. |
| `momo.bank.stepsTitle` | How to get the one-time code | Jinsi ya kupata msimbo wa mara moja |
| `momo.bank.steps.CRDB` | Dial *150*03#, enter your SIM Banking PIN, choose 7 Other services, then 5 AzamPay, then Link AzamPay Account. | Piga *150*03#, weka PIN yako ya SIM Banking, chagua 7 Other services, kisha 5 AzamPay, kisha Link AzamPay Account. |
| `momo.bank.steps.NMB` | Dial *150*66#, choose 8 More, then 5 Register Sarafu, then 1 Select Account No. | Piga *150*66#, chagua 8 More, kisha 5 Register Sarafu, kisha 1 Select Account No. |
| `momo.bank.account` | Bank account number | Namba ya akaunti ya benki |
| `momo.bank.phone` | Mobile number registered with the bank | Namba ya simu iliyosajiliwa benki |
| `momo.bank.otp` | One-time code from your bank | Msimbo wa mara moja kutoka benki yako |
| `momo.bank.otpHelp` | We send it to AzamPay once and do not keep it. | Tunautuma AzamPay mara moja tu na hatuuhifadhi. |
| `momo.bank.pay` | Pay {amount} from my bank account | Lipa {amount} kutoka akaunti yangu ya benki |
| `momo.bank.rejected` | The payment was not accepted. Check the account number, the mobile number and the one-time code. Get a new code from your bank, then try again. | Malipo hayakukubaliwa. Hakikisha namba ya akaunti, namba ya simu na msimbo wa mara moja. Pata msimbo mpya kutoka benki yako, kisha ujaribu tena. |
| `momo.bank.waitingTitle` | Waiting for your bank | Tunasubiri benki yako |
| `momo.bank.waitingBody` | We asked your bank for the payment of {amount}. This page updates by itself. | Tumeiomba benki yako malipo ya {amount}. Ukurasa huu hujisasisha wenyewe. |
| `momo.bank.endedBody` | Your bank did not confirm this payment in time. You can try again with a new one-time code. If money has already left your account, do not pay again: contact FitFlex support. | Benki yako haikuthibitisha malipo haya kwa wakati. Unaweza kujaribu tena kwa msimbo mpya wa mara moja. Ikiwa pesa tayari imetoka kwenye akaunti yako, usilipe tena: wasiliana na msaada wa FitFlex. |
| `momo.page.intro` | You pay on AzamPay's payment page in your browser, then come back to this app. | Utalipa kwenye ukurasa wa malipo wa AzamPay katika kivinjari chako, kisha urudi kwenye app hii. |
| `momo.page.open` | Open AzamPay's payment page | Fungua ukurasa wa malipo wa AzamPay |
| `momo.page.reopen` | Open the payment page again | Fungua ukurasa wa malipo tena |
| `momo.page.openFailed` | We couldn't open the payment page. Try again. | Hatukuweza kufungua ukurasa wa malipo. Jaribu tena. |
| `momo.page.waitingTitle` | Finish paying in your browser | Maliza kulipa kwenye kivinjari chako |
| `momo.page.waitingBody` | Pay {amount} on AzamPay's page, then come back here. Your payment shows here once AzamPay confirms it to us. | Lipa {amount} kwenye ukurasa wa AzamPay, kisha urudi hapa. Malipo yako yataonekana hapa AzamPay ikishatuthibitishia. |
| `momo.page.endedBody` | The payment page is no longer open and we did not get a payment. You can open it again. If money has already left your account, do not pay again: contact FitFlex support. | Ukurasa wa malipo hauko wazi tena na hatukupata malipo. Unaweza kuufungua tena. Ikiwa pesa tayari imetoka kwenye akaunti yako, usilipe tena: wasiliana na msaada wa FitFlex. |
| `error.reason.invalidBank` | That bank cannot be used here. Choose one of the banks shown. | Benki hiyo haiwezi kutumika hapa. Chagua mojawapo ya benki zilizoonyeshwa. |
| `error.reason.invalidAccountNumber` | Enter your bank account number (5 to 30 letters or digits). | Weka namba ya akaunti yako ya benki (herufi au tarakimu 5 hadi 30). |
| `error.reason.invalidOtp` | Enter the one-time code from your bank (4 to 12 letters or digits). | Weka msimbo wa mara moja kutoka benki yako (herufi au tarakimu 4 hadi 12). |
| `error.reason.amountOverBankLimit` | This amount is above the limit for paying from a bank account. Choose another way to pay. | Kiasi hiki kinazidi kikomo cha kulipa kutoka akaunti ya benki. Chagua njia nyingine ya kulipa. |
| `error.reason.bankAttemptsExhausted` | The bank refused this payment too many times. Choose another way to pay. | Benki imekataa malipo haya mara nyingi mno. Chagua njia nyingine ya kulipa. |
| `error.reason.upgradePlanNotActive` | The pass you were upgrading is no longer active. Buy a new pass instead. | Pasi uliyokuwa ukiiboresha si hai tena. Nunua pasi mpya badala yake. |
| `error.reason.pageUnavailable` | AzamPay's payment page is not available right now. Choose another way to pay. | Ukurasa wa malipo wa AzamPay haupatikani kwa sasa. Chagua njia nyingine ya kulipa. |
| `shop.payNothingOpen` | There is no payment waiting for this order. Check the payment to see where it stands. | Hakuna malipo yanayosubiri kwa oda hii. Angalia malipo ili uone yamefikia wapi. |

### A2. Plans & billing: invoices and paying (`pcc.bill.*`) — 64 keys

| Key | English | Swahili draft |
|---|---|---|
| `pcc.bill.invoices` | Invoices | Ankara |
| `pcc.bill.payments` | Payments | Malipo |
| `pcc.bill.number` | Invoice | Ankara |
| `pcc.bill.issued` | Issued | Imetolewa |
| `pcc.bill.due` | Due | Mwisho wa kulipa |
| `pcc.bill.total` | Total | Jumla |
| `pcc.bill.balance` | Balance | Kiasi kinachodaiwa |
| `pcc.bill.status` | Status | Hali |
| `pcc.bill.open` | Open | Fungua |
| `pcc.bill.pdf` | Download PDF (TEST) | Pakua PDF (MAJARIBIO) |
| `pcc.bill.inv.issued` | To pay | Ya kulipa |
| `pcc.bill.inv.partially_paid` | Partly paid | Imelipwa kwa sehemu |
| `pcc.bill.inv.paid` | Paid | Imelipwa |
| `pcc.bill.inv.void` | Cancelled | Imeghairiwa |
| `pcc.bill.inv.credited` | Credited | Imerejeshwa kwa hati ya marejesho<br>**DO NOT SHIP WITHOUT FINANCE CONFIRMATION** (reviewer note, not part of the string; see "Points to decide") |
| `pcc.bill.inv.uncollectible` | Closed | Imefungwa |
| `pcc.bill.overdue` | Overdue | Imechelewa |
| `pcc.bill.lines` | Lines | Vipengele vya ankara |
| `pcc.bill.subtotal` | Subtotal | Jumla ndogo |
| `pcc.bill.tax` | TEST tax | Kodi ya MAJARIBIO |
| `pcc.bill.paid` | Paid | Kimelipwa |
| `pcc.bill.credited` | Credited | Kilichorejeshwa<br>**DO NOT SHIP WITHOUT FINANCE CONFIRMATION** (reviewer note, not part of the string; see "Points to decide") |
| `pcc.bill.notFiscal` | TEST document. Not a fiscal receipt. | Hati ya MAJARIBIO. Si risiti ya kodi. |
| `pcc.bill.pay` | Pay | Lipa |
| `pcc.bill.payTitle` | Pay invoice {number} | Lipa ankara {number} |
| `pcc.bill.payAmount` | Amount to pay: {amount} (the whole balance) | Kiasi cha kulipa: {amount} (kiasi chote kinachodaiwa) |
| `pcc.bill.method.push` | Mobile money (prompt on your phone) | Mtandao wa simu (ombi kwenye simu yako) |
| `pcc.bill.method.manual` | I have already paid | Nimeshalipa |
| `pcc.bill.phone` | Mobile number | Namba ya simu |
| `pcc.bill.phoneHint` | The number that will get the payment prompt. We keep only the last three digits. | Namba itakayopokea ombi la malipo. Tunahifadhi tarakimu tatu za mwisho tu. |
| `pcc.bill.operator` | Network | Mtandao |
| `pcc.bill.send` | Send payment prompt | Tuma ombi la malipo |
| `pcc.bill.pushOff` | Mobile-money prompts are not available right now. Use "I have already paid". | Maombi ya malipo kwa mtandao wa simu hayapatikani kwa sasa. Tumia "Nimeshalipa". |
| `pcc.bill.sandbox` | AzamPay SANDBOX: no real money moves. | AzamPay SANDBOX: hakuna pesa halisi inayohamishwa. |
| `pcc.bill.manual.amount` | Amount you paid (TSh) | Kiasi ulicholipa (TSh) |
| `pcc.bill.manual.method` | How you paid | Ulivyolipa |
| `pcc.bill.manual.reference` | Payment reference | Namba ya kumbukumbu ya malipo |
| `pcc.bill.manual.paidOn` | Date paid | Tarehe ya kulipa |
| `pcc.bill.manual.send` | Send to FitFlex | Tuma kwa FitFlex |
| `pcc.bill.manual.note` | FitFlex checks it, then a second person approves it. Nothing changes until then. | FitFlex inakagua, kisha mtu wa pili anaidhinisha. Hakuna kinachobadilika hadi hapo. |
| `pcc.bill.manual.sent` | Sent. FitFlex will check your payment. | Imetumwa. FitFlex itakagua malipo yako. |
| `pcc.bill.manual.m.mobile_money` | Mobile money | Mtandao wa simu |
| `pcc.bill.manual.m.bank_transfer` | Bank transfer | Uhamisho wa benki |
| `pcc.bill.manual.m.cash_deposit` | Cash deposit | Kuweka taslimu benki |
| `pcc.bill.manual.m.cheque` | Cheque | Hundi |
| `pcc.bill.manual.m.other` | Other | Nyingine |
| `pcc.bill.held` | Until AzamPay confirms the amount in writing, every payment is checked by two FitFlex people before it counts. Your invoice shows as paid only after that. | Hadi AzamPay ithibitishe kiasi kwa maandishi, kila malipo hukaguliwa na watu wawili wa FitFlex kabla ya kuhesabiwa. Ankara yako itaonekana imelipwa baada ya hapo tu. |
| `pcc.bill.dontPayAgain` | Do not pay again while this is open. | Usilipe tena wakati hili bado liko wazi. |
| `pcc.bill.receipt` | Confirmation | Uthibitisho |
| `pcc.bill.receipt.applied` | Applied to invoice | Kimeingizwa kwenye ankara |
| `pcc.bill.receipt.credit` | Extra kept as account credit | Ziada imehifadhiwa kama salio la akaunti |
| `pcc.bill.date` | Date | Tarehe |
| `pcc.bill.amount` | Amount | Kiasi |
| `pcc.bill.method` | Method | Njia |
| `pcc.bill.refresh` | Check status | Angalia hali |
| `pcc.bill.nextCheck` | Checking again in {seconds}s | Tutaangalia tena baada ya sek {seconds} |
| `pcc.bill.stopped` | Automatic checks stopped to save data. Tap "Check status" to look again. | Ukaguzi wa kujirudia umesimamishwa ili kuokoa data. Gusa "Angalia hali" ili kuangalia tena. |
| `pcc.bill.creditTitle` | Account credit | Salio la akaunti |
| `pcc.bill.creditBody` | {amount}. Not cash: FitFlex applies it to future FitFlex invoices. It cannot be withdrawn. | {amount}. Si pesa taslimu: FitFlex hulitumia kwenye ankara zijazo za FitFlex. Haliwezi kutolewa. |
| `pcc.bill.filter` | Show invoices | Onyesha ankara |
| `pcc.bill.filter.all` | All | Zote |
| `pcc.bill.filter.open` | To pay | Za kulipa |
| `pcc.bill.filter.paid` | Paid | Zimelipwa |
| `pcc.bill.filter.void` | Cancelled | Zimeghairiwa |

### A3. Plans & billing: payment states (`pcc.pay.*`) — 26 keys

| Key | English | Swahili draft |
|---|---|---|
| `pcc.pay.initiating` | Starting payment | Malipo yanaanza |
| `pcc.pay.initiating.d` | Sending the payment prompt. | Tunatuma ombi la malipo. |
| `pcc.pay.waiting_authorisation` | Waiting for you to approve | Tunasubiri ukubali |
| `pcc.pay.waiting_authorisation.d` | Approve the prompt on your phone with your PIN. | Kubali ombi kwenye simu yako kwa PIN yako. |
| `pcc.pay.pending_confirmation` | Waiting for confirmation | Tunasubiri uthibitisho |
| `pcc.pay.pending_confirmation.d` | Waiting for AzamPay to confirm. This can take a few minutes. | Tunasubiri AzamPay ithibitishe. Hii inaweza kuchukua dakika chache. |
| `pcc.pay.verification_pending` | Payment reported, checking | Malipo yameripotiwa, yanakaguliwa |
| `pcc.pay.verification_pending.d` | AzamPay reported a payment. FitFlex is checking it. | AzamPay imeripoti malipo. FitFlex inayakagua. |
| `pcc.pay.under_review` | Being checked by FitFlex | Yanakaguliwa na FitFlex |
| `pcc.pay.under_review.d` | Two FitFlex people check this payment before it counts. Do not pay again. | Watu wawili wa FitFlex hukagua malipo haya kabla ya kuhesabiwa. Usilipe tena. |
| `pcc.pay.outcome_unknown` | No answer yet | Bado hakuna jibu |
| `pcc.pay.outcome_unknown.d` | We do not know yet whether money moved. Do not pay again: FitFlex will confirm what happened. | Bado hatujui kama pesa ilihama. Usilipe tena: FitFlex itathibitisha kilichotokea. |
| `pcc.pay.failed` | Did not go through | Hayakukamilika |
| `pcc.pay.failed.d` | No money was taken. You can try again. | Hakuna pesa iliyokatwa. Unaweza kujaribu tena. |
| `pcc.pay.confirmed` | Payment confirmed | Malipo yamethibitishwa |
| `pcc.pay.confirmed.d` | FitFlex confirmed your payment and is applying it. | FitFlex imethibitisha malipo yako na inayaingiza. |
| `pcc.pay.partially_settled` | Partly paid | Imelipwa kwa sehemu |
| `pcc.pay.partially_settled.d` | Part of the invoice is paid; the rest is still due. | Sehemu ya ankara imelipwa; kilichobaki bado kinadaiwa. |
| `pcc.pay.paid_not_applied` | Paid, not yet applied | Imelipwa, bado haijaingizwa |
| `pcc.pay.paid_not_applied.d` | FitFlex has your money and will apply it to your account. | FitFlex ina pesa yako na itaiingiza kwenye akaunti yako. |
| `pcc.pay.fulfilled` | Paid and applied | Imelipwa na kuingizwa |
| `pcc.pay.fulfilled.d` | Applied to your invoice. Your plan or add-on is active once the invoice is paid. | Imeingizwa kwenye ankara yako. Mpango wako au nyongeza yako inakuwa hai ankara ikishalipwa. |
| `pcc.pay.reversed` | Reversed | Yamebatilishwa |
| `pcc.pay.reversed.d` | This payment was reversed. FitFlex will contact you if anything is owed. | Malipo haya yamebatilishwa. FitFlex itawasiliana nawe ikiwa kuna chochote kinachodaiwa. |
| `pcc.pay.credited` | Extra kept as credit | Ziada imehifadhiwa kama salio |
| `pcc.pay.credited.d` | You paid more than the balance. The extra is account credit (not cash). | Umelipa zaidi ya kiasi kinachodaiwa. Ziada ni salio la akaunti (si pesa taslimu). |

### A4. Plans & billing: how billing works (`pcc.terms.*`) — also needs counsel — 12 keys

| Key | English | Swahili draft |
|---|---|---|
| `pcc.terms.title` | How billing works | Jinsi bili inavyofanya kazi |
| `pcc.terms.draft` | These explanations are drafts pending review by Tanzanian counsel. You are not asked to accept anything here. | Maelezo haya ni rasimu zinazosubiri kukaguliwa na wakili wa Tanzania. Huombwi kukubali chochote hapa. |
| `pcc.terms.trial` | Free trial: {days} days, once per account. | Jaribio la bure: siku {days}, mara moja kwa kila akaunti. |
| `pcc.terms.due` | Invoices are due {days} days after they are issued. | Ankara zinapaswa kulipwa ndani ya siku {days} baada ya kutolewa. |
| `pcc.terms.grace` | If a payment is late you keep access for {days} more days. | Malipo yakichelewa, unaendelea kuwa na ufikiaji kwa siku {days} zaidi. |
| `pcc.terms.noProration` | No part-period charges or refunds. | Hakuna tozo wala marejesho ya sehemu ya kipindi. |
| `pcc.terms.downgrade` | A lower plan or a cancellation starts at the end of the paid period. | Mpango wa chini zaidi au kughairi huanza mwishoni mwa kipindi kilicholipiwa. |
| `pcc.terms.upgrade` | A higher plan starts once its payment is confirmed. | Mpango wa juu zaidi huanza malipo yake yakishathibitishwa. |
| `pcc.terms.credit` | Account credit is not cash. FitFlex applies it to future FitFlex invoices; it cannot be withdrawn. | Salio la akaunti si pesa taslimu. FitFlex hulitumia kwenye ankara zijazo za FitFlex; haliwezi kutolewa. |
| `pcc.terms.verify` | Payments are checked by FitFlex finance and approved by a second person. | Malipo hukaguliwa na idara ya fedha ya FitFlex na kuidhinishwa na mtu wa pili. |
| `pcc.terms.disputes` | Disagree with usage? Dispute it from the Usage tab. Anything else: send an enquiry. Only FitFlex changes financial records. | Hukubaliani na matumizi? Yapinge kwenye kichupo cha Matumizi. Jambo jingine lolote: tuma ulizo. FitFlex pekee ndiyo hubadilisha kumbukumbu za fedha. |
| `pcc.terms.documents` | Invoices here are TEST documents, not fiscal receipts. | Ankara zilizopo hapa ni hati za MAJARIBIO, si risiti za kodi. |

### A5. Plans & billing: billing and tax details (`pcc.setup.*`) — 23 keys

| Key | English | Swahili draft |
|---|---|---|
| `pcc.setup.title` | Billing details | Taarifa za bili |
| `pcc.setup.intro` | FitFlex finance needs your business details before it can bill you. This never changes what your account can do today. | Idara ya fedha ya FitFlex inahitaji taarifa za biashara yako kabla ya kukutoza bili. Hili halibadilishi kamwe kile ambacho akaunti yako inaweza kufanya leo. |
| `pcc.setup.state.not_started` | Not sent | Hazijatumwa |
| `pcc.setup.state.pending_review` | Being reviewed | Zinakaguliwa |
| `pcc.setup.state.correction_required` | Correction needed | Marekebisho yanahitajika |
| `pcc.setup.state.approved` | Approved | Zimeidhinishwa |
| `pcc.setup.legalName` | Legal name | Jina la kisheria |
| `pcc.setup.tradingName` | Trading name (optional) | Jina la biashara (si lazima) |
| `pcc.setup.tin` | TIN (9 digits, if registered) | TIN (tarakimu 9, ikiwa umesajiliwa) |
| `pcc.setup.vrn` | VRN (if VAT registered) | VRN (ikiwa umesajiliwa VAT) |
| `pcc.setup.address` | Address | Anwani |
| `pcc.setup.region` | Region | Mkoa |
| `pcc.setup.jurisdiction` | Tax configuration | Mpangilio wa kodi |
| `pcc.setup.notSure` | Not sure: let FitFlex decide | Sina uhakika: FitFlex iamue |
| `pcc.setup.jurisdictionHelp` | Only configurations FitFlex has approved are listed. FitFlex never decides this from your location. | Ni mipangilio iliyoidhinishwa na FitFlex pekee ndiyo imeorodheshwa. FitFlex haiamui hili kamwe kwa kutegemea mahali ulipo. |
| `pcc.setup.send` | Send for review | Tuma zikaguliwe |
| `pcc.setup.resend` | Send corrected details | Tuma taarifa zilizorekebishwa |
| `pcc.setup.sent` | Sent. FitFlex finance will review it. | Zimetumwa. Idara ya fedha ya FitFlex itazikagua. |
| `pcc.setup.correction` | FitFlex asked for a correction | FitFlex imeomba marekebisho |
| `pcc.setup.reference` | Reference | Namba ya kumbukumbu |
| `pcc.setup.taxConfigured` | A tax configuration applies to your account. | Mpangilio wa kodi unatumika kwenye akaunti yako. |
| `pcc.setup.taxNotConfigured` | No tax configuration applies yet. FitFlex finance sets it after review, with a second person approving. | Bado hakuna mpangilio wa kodi unaotumika. Idara ya fedha ya FitFlex huuweka baada ya ukaguzi, na mtu wa pili huidhinisha. |
| `pcc.setup.edit` | Change details | Badilisha taarifa |

### A6. Plans & billing: refusals (`pcc.err.*`, `pcc.auth.*`) — 43 keys

| Key | English | Swahili draft |
|---|---|---|
| `pcc.err.load` | We could not load this. Check your connection and try again. | Hatukuweza kupakia hii. Angalia intaneti yako kisha ujaribu tena. |
| `pcc.err.generic` | That did not work. Try again. | Imeshindikana. Jaribu tena. |
| `pcc.err.code` | Refused: {code} | Imekataliwa: {code} |
| `pcc.err.forbidden` | Only the account owner can do this. | Mmiliki wa akaunti pekee ndiye anayeweza kufanya hivi. |
| `pcc.err.self_service_disabled` | This change is not open to partners yet. Contact FitFlex to make it. | Mabadiliko haya bado hayajafunguliwa kwa washirika. Wasiliana na FitFlex ili yafanyike. |
| `pcc.err.payment_already_pending` | You already have a plan request waiting for payment. | Tayari una ombi la mpango linalosubiri malipo. |
| `pcc.err.trial_already_used` | Your account has already used its free trial. | Akaunti yako imeshatumia jaribio lake la bure. |
| `pcc.err.not_a_downgrade` | That plan is not lower than your current one. | Mpango huo si wa chini kuliko wako wa sasa. |
| `pcc.err.already_scheduled` | This is already booked. | Hili limeshapangwa. |
| `pcc.err.nothing_to_resume` | There is nothing to resume. | Hakuna cha kuendeleza. |
| `pcc.err.invoice_already_issued` | FitFlex has already issued the invoice, so the request cannot be withdrawn here. Send an enquiry instead. | FitFlex imeshatoa ankara, kwa hiyo ombi haliwezi kuondolewa hapa. Tuma ulizo badala yake. |
| `pcc.err.reason_required` | Please give a short reason (at least 5 characters). | Tafadhali toa sababu fupi (angalau herufi 5). |
| `pcc.err.too_many_open_enquiries` | You have {max} open questions. Wait for an answer before opening another. Payment and invoice problems can still be reported. | Una maswali {max} yaliyo wazi. Subiri jibu kabla ya kufungua jingine. Matatizo ya malipo na ankara bado yanaweza kuripotiwa. |
| `pcc.err.enquiry_closed` | This enquiry is closed. Open a new one if you need more help. | Ulizo hili limefungwa. Fungua jipya ukihitaji msaada zaidi. |
| `pcc.err.attempt_in_progress` | A payment for this invoice is already in progress. Wait for it to finish. | Malipo ya ankara hii tayari yanaendelea. Subiri yakamilike. |
| `pcc.err.previous_payment_unresolved` | We do not know yet whether your last payment went through. Do not pay again: FitFlex will confirm it. | Bado hatujui kama malipo yako ya mwisho yalikamilika. Usilipe tena: FitFlex itathibitisha. |
| `pcc.err.provider_payment_under_review` | A payment for this invoice is being checked by FitFlex. Do not pay again. | Malipo ya ankara hii yanakaguliwa na FitFlex. Usilipe tena. |
| `pcc.err.manual_payment_pending` | Your "I have paid" notice is being checked. Do not pay again. | Taarifa yako ya "Nimeshalipa" inakaguliwa. Usilipe tena. |
| `pcc.err.rate_limited` | Too many payment tries. Try again in {seconds} seconds. | Majaribio ya malipo ni mengi mno. Jaribu tena baada ya sekunde {seconds}. |
| `pcc.err.nothing_to_pay` | Nothing is owed on this invoice. | Hakuna kinachodaiwa kwenye ankara hii. |
| `pcc.err.amount_above_provider_limit` | This amount is above the mobile-money limit. Use "I have paid" instead. | Kiasi hiki kinazidi kikomo cha mtandao wa simu. Tumia "Nimeshalipa" badala yake. |
| `pcc.err.invalid_phone` | Check the mobile number. | Hakikisha namba ya simu. |
| `pcc.err.tax_configuration_missing` | FitFlex needs to finish setting up your billing account before a paid plan can start. Open an enquiry if you need help. | FitFlex inahitaji kumaliza kuandaa akaunti yako ya bili kabla mpango wa kulipia haujaanza. Fungua ulizo ukihitaji msaada. |
| `pcc.err.addon_already_included` | Your plan already includes this. | Mpango wako tayari unajumuisha hii. |
| `pcc.err.addon_already_unlimited` | You already have this without a limit. | Tayari una hii bila kikomo. |
| `pcc.err.addon_not_eligible` | This add-on is not available for your account. | Nyongeza hii haipatikani kwa akaunti yako. |
| `pcc.err.addon_dependency_missing` | This add-on needs another add-on first. | Nyongeza hii inahitaji nyongeza nyingine kwanza. |
| `pcc.err.addon_incompatible` | This add-on cannot be held together with one you already have. | Nyongeza hii haiwezi kuwa pamoja na nyongeza uliyo nayo tayari. |
| `pcc.err.addon_overlaps_pending` | You already have an order for this waiting for payment. | Tayari una oda ya hii inayosubiri malipo. |
| `pcc.err.addon_quantity_exceeded` | That quantity is more than allowed. | Idadi hiyo inazidi inayoruhusiwa. |
| `pcc.err.addon_not_for_sale` | This add-on is not on sale. | Nyongeza hii haiuzwi. |
| `pcc.err.subscription_required` | This add-on needs a paid plan first. | Nyongeza hii inahitaji mpango wa kulipia kwanza. |
| `pcc.err.price_not_set` | This has no price yet. | Hii bado haina bei. |
| `pcc.err.billed_to_another_owner` | Your gym is billed to another owner, so plans are chosen on that owner's account. | Bili ya gym yako inalipwa na mmiliki mwingine, kwa hiyo mipango huchaguliwa kwenye akaunti ya mmiliki huyo. |
| `pcc.err.self_service_rate_limited` | Too many plan requests today. Try again in {seconds} seconds. | Maombi ya mpango ni mengi mno leo. Jaribu tena baada ya sekunde {seconds}. |
| `pcc.err.awaiting_fitflex_reply` | FitFlex has not answered yet. You can add more once FitFlex replies. | FitFlex bado haijajibu. Unaweza kuongeza zaidi FitFlex ikishajibu. |
| `pcc.err.enquiry_message_limit` | This conversation is full. Please start a new question. | Mazungumzo haya yamejaa. Tafadhali anzisha swali jipya. |
| `pcc.err.billing_not_available` | Billing questions open once FitFlex sets up billing for your account. | Maswali ya bili yatafunguliwa FitFlex ikishaandaa bili ya akaunti yako. |
| `pcc.err.too_many_open_financial_enquiries` | You have {max} open payment questions. To report a new payment problem, open it from the invoice or payment it is about, or add to one of your open questions. | Una maswali {max} ya malipo yaliyo wazi. Ili kuripoti tatizo jipya la malipo, lifungue kutoka kwenye ankara au malipo linayohusu, au ongeza kwenye mojawapo ya maswali yako yaliyo wazi. |
| `pcc.err.duplicate_enquiry` | You already asked this in {reference}. Add to that conversation instead. | Tayari uliuliza hili kwenye {reference}. Ongeza kwenye mazungumzo hayo badala yake. |
| `pcc.err.billing_owner_not_designated` | FitFlex has not yet recorded who pays for this gym, so plans and add-ons cannot be bought here. Your gym keeps everything it has now. Ask FitFlex to set the billing owner. | FitFlex bado haijarekodi nani analipia gym hii, kwa hiyo mipango na nyongeza haziwezi kununuliwa hapa. Gym yako inabaki na kila kitu ilicho nacho sasa. Iombe FitFlex iweke mmiliki wa bili. |
| `pcc.err.setup_under_review` | Your billing details are being reviewed. You can change them if FitFlex asks for a correction. | Taarifa zako za bili zinakaguliwa. Unaweza kuzibadilisha FitFlex ikiomba marekebisho. |
| `pcc.auth.notDesignated` | FitFlex has not yet recorded who pays for this gym. Until it does, plans and add-ons cannot be bought here. Your gym keeps all its current access, plans and benefits. | FitFlex bado haijarekodi nani analipia gym hii. Hadi itakapofanya hivyo, mipango na nyongeza haziwezi kununuliwa hapa. Gym yako inabaki na ufikiaji, mipango na manufaa yake yote ya sasa. |

### A7. Plans & billing: overview (`pcc.ov.*`) — 27 keys

| Key | English | Swahili draft |
|---|---|---|
| `pcc.ov.plan` | Current plan | Mpango wa sasa |
| `pcc.ov.default` | FitFlex Free (operational plan) | FitFlex Free (mpango wa uendeshaji) |
| `pcc.ov.defaultNote` | Every feature that exists today stays open on the Free plan. | Kila kipengele kilichopo leo kinabaki wazi kwenye mpango wa Free. |
| `pcc.ov.payable` | To pay now | Cha kulipa sasa |
| `pcc.ov.payableSub` | {count} open invoices | Ankara {count} zilizo wazi |
| `pcc.ov.overdue` | {count} overdue | {count} zimechelewa |
| `pcc.ov.nextDue` | Next due {date} | Mwisho wa kulipa unaofuata: {date} |
| `pcc.ov.credit` | Account credit | Salio la akaunti |
| `pcc.ov.creditSub` | Not cash: it pays future FitFlex invoices only and cannot be withdrawn. | Si pesa taslimu: linalipia ankara zijazo za FitFlex tu na haliwezi kutolewa. |
| `pcc.ov.review` | Being checked | Inakaguliwa |
| `pcc.ov.reviewSub` | {count} payments being checked by FitFlex | Malipo {count} yanakaguliwa na FitFlex |
| `pcc.ov.unknown` | {count} payments with no answer yet. Do not pay again: FitFlex will confirm what happened. | Malipo {count} bado hayana jibu. Usilipe tena: FitFlex itathibitisha kilichotokea. |
| `pcc.ov.unapplied` | Paid, not yet applied | Imelipwa, bado haijaingizwa |
| `pcc.ov.unappliedSub` | FitFlex received the money and will apply it. | FitFlex imepokea pesa na itaiingiza. |
| `pcc.ov.renewal` | Next renewal | Kuhuishwa kunakofuata |
| `pcc.ov.noRenewal` | No renewal booked | Hakuna kuhuishwa kulikopangwa |
| `pcc.ov.included` | {count} included | {count} vimejumuishwa |
| `pcc.ov.limited` | {count} with limits | {count} vina kikomo |
| `pcc.ov.unlimited` | {count} unlimited | {count} bila kikomo |
| `pcc.ov.planned` | {count} coming later | {count} vinakuja baadaye |
| `pcc.ov.protected` | Some of your benefits are protected by an agreement with FitFlex. | Baadhi ya manufaa yako yanalindwa na makubaliano na FitFlex. |
| `pcc.ov.notices` | Latest updates | Taarifa za hivi karibuni |
| `pcc.ov.seePlan` | See what your plan includes | Angalia mpango wako unajumuisha nini |
| `pcc.ov.pending` | Plan request: waiting for payment | Ombi la mpango: linasubiri malipo |
| `pcc.ov.awaitingIssue` | FitFlex is preparing your invoice. You can still withdraw the request. | FitFlex inaandaa ankara yako. Bado unaweza kuondoa ombi. |
| `pcc.ov.issued` | Your invoice is ready to pay. The new plan starts once the payment is confirmed. | Ankara yako iko tayari kulipwa. Mpango mpya utaanza malipo yakishathibitishwa. |
| `pcc.ov.staffOnly` | You see what the plan includes. Prices, invoices and payments are for the account owner. | Unaona kile ambacho mpango unajumuisha. Bei, ankara na malipo ni kwa mmiliki wa akaunti. |

### A8. Plans & billing: plan status, catalogue and preview (`pcc.sub.*`, `pcc.period.*`, `pcc.ent.*`, `pcc.cat.*`, `pcc.pv.*`, `pcc.done.*`, `pcc.act.*`) — 92 keys

| Key | English | Swahili draft |
|---|---|---|
| `pcc.sub.status.trialing` | Free trial | Jaribio la bure |
| `pcc.sub.status.payment_pending` | Waiting for payment | Inasubiri malipo |
| `pcc.sub.status.active` | Active | Hai |
| `pcc.sub.status.past_due` | Payment overdue | Malipo yamechelewa |
| `pcc.sub.status.grace` | Grace period | Muda wa ziada |
| `pcc.sub.status.cancelled` | Cancelled | Imeghairiwa |
| `pcc.sub.status.expired` | Ended | Imeisha |
| `pcc.sub.period` | {start} to {end} | {start} hadi {end} |
| `pcc.sub.trialEnds` | Trial ends {date} | Jaribio linaisha {date} |
| `pcc.sub.graceEnds` | Grace ends {date} | Muda wa ziada unaisha {date} |
| `pcc.sub.cancelBooked` | Ends on {date}; you then return to the Free plan. | Unaisha {date}; kisha utarudi kwenye mpango wa Free. |
| `pcc.sub.changeBooked` | Changes to {plan} on {date}. | Utabadilika kuwa {plan} tarehe {date}. |
| `pcc.period.monthly` | Monthly | Kila mwezi |
| `pcc.period.quarterly` | Every 3 months | Kila miezi 3 |
| `pcc.period.annual` | Yearly | Kila mwaka |
| `pcc.period.semiannual` | Every 6 months | Kila miezi 6 |
| `pcc.ent.title` | What your plan includes | Mpango wako unajumuisha nini |
| `pcc.ent.feature` | Feature | Kipengele |
| `pcc.ent.status` | Status | Hali |
| `pcc.ent.from` | From | Chanzo |
| `pcc.ent.status.included` | Included | Kimejumuishwa |
| `pcc.ent.status.limited` | Limit: {value} | Kikomo: {value} |
| `pcc.ent.status.unlimited` | Unlimited | Bila kikomo |
| `pcc.ent.status.not_included` | Not included | Hakijajumuishwa |
| `pcc.ent.status.planned` | Coming later (not for sale) | Kinakuja baadaye (hakiuzwi) |
| `pcc.ent.origin.plan` | Plan | Mpango |
| `pcc.ent.origin.add_on` | Add-on | Nyongeza |
| `pcc.ent.origin.arrangement` | Agreement with FitFlex | Makubaliano na FitFlex |
| `pcc.ent.origin.adjusted` | Set by FitFlex | Kimewekwa na FitFlex |
| `pcc.ent.origin.default` | Standard | Kawaida |
| `pcc.ent.origin.none` | — | — |
| `pcc.ent.protectedUntil` | Protected until {date} | Kinalindwa hadi {date} |
| `pcc.ent.protected` | Protected | Kinalindwa |
| `pcc.ent.note` | FitFlex does not block any feature based on this list while billing is in test. | FitFlex haizuii kipengele chochote kwa kutegemea orodha hii wakati bili iko kwenye majaribio. |
| `pcc.cat.title` | Plans | Mipango |
| `pcc.cat.current` | Your plan | Mpango wako |
| `pcc.cat.perPeriod` | {price} {period} | {price} {period} |
| `pcc.cat.withTax` | incl. TEST tax {tax}: {total} | pamoja na kodi ya MAJARIBIO {tax}: {total} |
| `pcc.cat.trial` | {days}-day free trial available | Jaribio la bure la siku {days} linapatikana |
| `pcc.cat.notPriced` | No price set yet | Bado hakuna bei iliyowekwa |
| `pcc.cat.notOffered` | Not offered | Hautolewi |
| `pcc.cat.requestPending` | You have a plan request in progress | Una ombi la mpango linaloendelea |
| `pcc.cat.action.subscribe` | Choose this plan | Chagua mpango huu |
| `pcc.cat.action.schedule_downgrade` | Move to this plan at renewal | Hamia mpango huu wakati wa kuhuisha |
| `pcc.cat.action.cancel_to_default` | Return to Free at renewal | Rudi kwenye Free wakati wa kuhuisha |
| `pcc.cat.action.trial` | Start free trial | Anza jaribio la bure |
| `pcc.cat.rules` | No part-period charges or refunds. A higher plan starts once its payment is confirmed. A lower plan or a cancellation starts at the end of your paid period. | Hakuna tozo wala marejesho ya sehemu ya kipindi. Mpango wa juu zaidi huanza malipo yake yakishathibitishwa. Mpango wa chini zaidi au kughairi huanza mwishoni mwa kipindi ulicholipia. |
| `pcc.cat.staffNote` | Plans are chosen by the account owner. | Mipango huchaguliwa na mmiliki wa akaunti. |
| `pcc.cat.selfServiceOff` | Changing plans here is not switched on yet. FitFlex can make the change for you: send an enquiry. | Kubadilisha mipango hapa bado hakujawashwa. FitFlex inaweza kukufanyia mabadiliko: tuma ulizo. |
| `pcc.cat.features` | Includes | Unajumuisha |
| `pcc.cat.period` | Billing period | Kipindi cha bili |
| `pcc.pv.title` | Check before you confirm | Kagua kabla ya kuthibitisha |
| `pcc.pv.from` | From | Kutoka |
| `pcc.pv.to` | To | Kwenda |
| `pcc.pv.changes` | What changes | Kinachobadilika |
| `pcc.pv.noChanges` | Nothing you use today changes. | Hakuna unachotumia leo kinachobadilika. |
| `pcc.pv.kept` | kept by your {origin} | kinabaki kupitia {origin} |
| `pcc.pv.overlap` | These add-ons would no longer be needed. You keep them until {date}; they do not renew. | Nyongeza hizi hazingehitajika tena. Utabaki nazo hadi {date}; hazitahuishwa. |
| `pcc.pv.price` | Price | Bei |
| `pcc.pv.discount` | Discount | Punguzo |
| `pcc.pv.tax` | TEST tax | Kodi ya MAJARIBIO |
| `pcc.pv.total` | Total | Jumla |
| `pcc.pv.credit` | Account credit FitFlex may apply | Salio la akaunti ambalo FitFlex inaweza kulitumia |
| `pcc.pv.estimate` | Estimated to pay | Makadirio ya kulipa |
| `pcc.pv.estimateNote` | An estimate. Nothing has been charged, invoiced or reserved. | Ni makadirio. Hakuna kilichotozwa, kilichotolewa ankara wala kilichotengwa. |
| `pcc.pv.effective.now` | Takes effect now. | Yanaanza kutumika sasa. |
| `pcc.pv.effective.period_end` | Takes effect on {date}, the end of your paid period. | Yanaanza kutumika {date}, mwisho wa kipindi ulicholipia. |
| `pcc.pv.effective.after_verified_payment` | Starts once FitFlex confirms your payment. FitFlex issues the invoice first. | Yanaanza FitFlex ikishathibitisha malipo yako. FitFlex hutoa ankara kwanza. |
| `pcc.pv.effective.not_possible` | This cannot be booked right now. | Hili haliwezi kupangwa kwa sasa. |
| `pcc.pv.nextRenewal` | From then on: {price} {period}. | Kuanzia hapo: {price} {period}. |
| `pcc.pv.trial` | {days} days free, ending {date}. Nothing is charged. | Siku {days} bure, zinaisha {date}. Hakuna kinachotozwa. |
| `pcc.pv.trialUsed` | Your account has already used its trial. | Akaunti yako imeshatumia jaribio lake. |
| `pcc.pv.cancel` | You keep everything you paid for until the end of the period, then return to the Free plan. Nothing is refunded. | Utabaki na kila kitu ulicholipia hadi mwisho wa kipindi, kisha utarudi kwenye mpango wa Free. Hakuna pesa itakayorejeshwa. |
| `pcc.pv.reason` | Reason | Sababu |
| `pcc.pv.reasonHint` | A few words for FitFlex (at least 5 characters). | Maneno machache kwa FitFlex (angalau herufi 5). |
| `pcc.pv.withdraw` | Withdraw your plan request. Nothing has been charged. | Ondoa ombi lako la mpango. Hakuna kilichotozwa. |
| `pcc.pv.withdrawNotAllowed` | FitFlex has already issued the invoice. Send an enquiry to change it. | FitFlex imeshatoa ankara. Tuma ulizo ili kuibadilisha. |
| `pcc.pv.reviewNeeded` | You already have a request in progress. | Tayari una ombi linaloendelea. |
| `pcc.done.subscribe` | Request sent. FitFlex will issue your invoice; the plan starts once the payment is confirmed. | Ombi limetumwa. FitFlex itatoa ankara yako; mpango utaanza malipo yakishathibitishwa. |
| `pcc.done.trial` | Your free trial has started. | Jaribio lako la bure limeanza. |
| `pcc.done.schedule_change` | Booked for the end of your paid period. | Yamepangwa kwa mwisho wa kipindi ulicholipia. |
| `pcc.done.clear_scheduled_change` | The booked change was removed. | Mabadiliko yaliyopangwa yameondolewa. |
| `pcc.done.cancel` | Cancellation booked for the end of your paid period. | Kughairi kumepangwa kwa mwisho wa kipindi ulicholipia. |
| `pcc.done.resume` | Your plan will continue. | Mpango wako utaendelea. |
| `pcc.done.withdraw` | Your request was withdrawn. | Ombi lako limeondolewa. |
| `pcc.act.cancel` | Cancel plan | Ghairi mpango |
| `pcc.act.resume` | Keep my plan | Endelea na mpango wangu |
| `pcc.act.clear` | Remove booked change | Ondoa mabadiliko yaliyopangwa |
| `pcc.act.withdraw` | Withdraw request | Ondoa ombi |
| `pcc.pv.accountSetup` | FitFlex needs to finish setting up your billing account before a paid plan can start. Nothing has been charged. | FitFlex inahitaji kumaliza kuandaa akaunti yako ya bili kabla mpango wa kulipia haujaanza. Hakuna kilichotozwa. |
| `pcc.cat.billedElsewhere` | Your gym is billed to another owner, so plans are chosen on that owner's account. You can still see your own invoices and ask FitFlex. | Bili ya gym yako inalipwa na mmiliki mwingine, kwa hiyo mipango huchaguliwa kwenye akaunti ya mmiliki huyo. Bado unaweza kuona ankara zako mwenyewe na kuuliza FitFlex. |
| `pcc.cat.notDesignated` | Plans cannot be chosen until FitFlex records this gym's billing owner. You can still see your own invoices and ask FitFlex. | Mipango haiwezi kuchaguliwa hadi FitFlex irekodi mmiliki wa bili wa gym hii. Bado unaweza kuona ankara zako mwenyewe na kuuliza FitFlex. |

### A9. Plans & billing: add-ons (`pcc.ao.*`) — 31 keys

| Key | English | Swahili draft |
|---|---|---|
| `pcc.ao.mine` | Your add-ons | Nyongeza zako |
| `pcc.ao.available` | Available add-ons | Nyongeza zinazopatikana |
| `pcc.ao.qty` | Quantity {qty} | Idadi {qty} |
| `pcc.ao.until` | Until {date} | Hadi {date} |
| `pcc.ao.status.active` | Active | Hai |
| `pcc.ao.status.payment_pending` | Waiting for payment | Inasubiri malipo |
| `pcc.ao.status.scheduled` | Starts later | Itaanza baadaye |
| `pcc.ao.status.grace` | Grace period | Muda wa ziada |
| `pcc.ao.status.cancelled` | Cancelled | Imeghairiwa |
| `pcc.ao.status.expired` | Ended | Imeisha |
| `pcc.ao.endsAtPeriodEnd` | Ends at the end of the period | Inaisha mwishoni mwa kipindi |
| `pcc.ao.redundant` | Your plan now includes this; it will not renew. | Mpango wako sasa unajumuisha hii; haitahuishwa. |
| `pcc.ao.fulfil.pending` | Service: to be delivered | Huduma: itatolewa |
| `pcc.ao.fulfil.in_progress` | Service: being delivered | Huduma: inatolewa |
| `pcc.ao.fulfil.delivered` | Service: delivered | Huduma: imetolewa |
| `pcc.ao.cancel` | Stop at period end | Simamisha mwishoni mwa kipindi |
| `pcc.ao.resume` | Keep it | Endelea nayo |
| `pcc.ao.notForSale` | Not for sale yet | Bado haiuzwi |
| `pcc.ao.notEligible` | Not available for your account | Haipatikani kwa akaunti yako |
| `pcc.ao.orderOff` | Buying add-ons here is not switched on yet. Contact FitFlex through an enquiry. | Kununua nyongeza hapa bado hakujawashwa. Wasiliana na FitFlex kwa kutuma ulizo. |
| `pcc.ao.price` | {price} {period} | {price} {period} |
| `pcc.ao.oneTime` | one-time | mara moja tu |
| `pcc.ao.choose` | Add to my account | Ongeza kwenye akaunti yangu |
| `pcc.ao.previewTitle` | Check before you order | Kagua kabla ya kuagiza |
| `pcc.ao.qtyLabel` | Quantity | Idadi |
| `pcc.ao.order` | Order | Agiza |
| `pcc.ao.ordered` | Ordered. FitFlex will issue the invoice; the add-on starts once the payment is confirmed. | Imeagizwa. FitFlex itatoa ankara; nyongeza itaanza malipo yakishathibitishwa. |
| `pcc.ao.orderNote` | Nothing starts and nothing is charged until FitFlex issues the invoice and confirms your payment. | Hakuna kinachoanza wala kinachotozwa hadi FitFlex itoe ankara na kuthibitisha malipo yako. |
| `pcc.ao.redundantWarn` | An add-on you already hold would no longer be needed. You keep it until its period ends; it does not renew. | Nyongeza uliyo nayo tayari haingehitajika tena. Utabaki nayo hadi kipindi chake kiishe; haitahuishwa. |
| `pcc.ao.qtyAdd` | Add one | Ongeza moja |
| `pcc.ao.qtyRemove` | Remove one | Punguza moja |

### A10. Plans & billing: usage (`pcc.use.*`) — 29 keys

| Key | English | Swahili draft |
|---|---|---|
| `pcc.use.title` | Usage this period | Matumizi ya kipindi hiki |
| `pcc.use.meter` | What | Nini |
| `pcc.use.included` | Included | Imejumuishwa |
| `pcc.use.used` | Used | Imetumika |
| `pcc.use.left` | Left | Imebaki |
| `pcc.use.unlimited` | Unlimited | Bila kikomo |
| `pcc.use.unlimitedFree` | Unlimited on the Free plan | Bila kikomo kwenye mpango wa Free |
| `pcc.use.operational` | Operational (never charged) | Ya uendeshaji (hayatozwi kamwe) |
| `pcc.use.billable` | Chargeable | Yanayotozwa |
| `pcc.use.packs` | Prepaid packs | Vifurushi vilivyolipiwa kabla |
| `pcc.use.packLeft` | {left} left | Vimebaki {left} |
| `pcc.use.expires` | Expires {date} | Kinaisha muda {date} |
| `pcc.use.budget` | Authorised extra budget | Bajeti ya ziada iliyoidhinishwa |
| `pcc.use.budgetLeft` | {left} of {cap} left | Imebaki {left} kati ya {cap} |
| `pcc.use.rate` | Extra usage: {price} each | Matumizi ya ziada: {price} kwa kila moja |
| `pcc.use.periods` | Periods | Vipindi |
| `pcc.use.disputes` | Disputed usage | Matumizi yaliyopingwa |
| `pcc.use.alerts` | Alerts | Tahadhari |
| `pcc.use.essential` | Security and essential account messages are never counted as chargeable usage. | Ujumbe wa usalama na ujumbe muhimu wa akaunti hauhesabiwi kamwe kama matumizi yanayotozwa. |
| `pcc.use.none` | No metered features on your plan. | Hakuna vipengele vinavyopimwa kwenye mpango wako. |
| `pcc.use.dispute` | Dispute | Pinga |
| `pcc.use.disputeSent` | Dispute sent. FitFlex will review it. | Pingamizi limetumwa. FitFlex italikagua. |
| `pcc.use.period.open` | Open | Wazi |
| `pcc.use.period.review` | Being checked | Kinakaguliwa |
| `pcc.use.period.closed` | Closed | Kimefungwa |
| `pcc.use.dispute.open` | Open | Wazi |
| `pcc.use.dispute.under_review` | Being checked | Linakaguliwa |
| `pcc.use.dispute.accepted` | Accepted | Limekubaliwa |
| `pcc.use.dispute.rejected` | Not accepted | Halikukubaliwa |

### A11. Plans & billing: enquiries and updates (`pcc.help.*`, `pcc.notice.*`) — 48 keys

| Key | English | Swahili draft |
|---|---|---|
| `pcc.help.enquiries` | Your enquiries | Maulizo yako |
| `pcc.help.new` | Ask FitFlex | Uliza FitFlex |
| `pcc.help.category` | Topic | Mada |
| `pcc.help.message` | Message | Ujumbe |
| `pcc.help.messageHint` | Tell us what happened (10 to 2000 characters). Do not include PINs or passwords. | Tuambie kilichotokea (herufi 10 hadi 2000). Usiweke PIN wala nenosiri. |
| `pcc.help.about` | About | Kuhusu |
| `pcc.help.send` | Send | Tuma |
| `pcc.help.sent` | Sent. Your reference is {ref}. | Imetumwa. Namba yako ya kumbukumbu ni {ref}. |
| `pcc.help.reply` | Reply | Jibu |
| `pcc.help.you` | You | Wewe |
| `pcc.help.fitflex` | FitFlex | FitFlex |
| `pcc.help.noEnquiries` | No enquiries yet. | Bado hakuna maulizo. |
| `pcc.help.noEffect` | An enquiry does not change any invoice or payment. FitFlex will answer here. | Ulizo halibadilishi ankara wala malipo yoyote. FitFlex itajibu hapa. |
| `pcc.help.cat.unrecognised_payment` | A payment I do not recognise | Malipo nisiyoyatambua |
| `pcc.help.cat.payment_not_confirmed` | My payment is not confirmed | Malipo yangu hayajathibitishwa |
| `pcc.help.cat.invoice_discrepancy` | Something on an invoice looks wrong | Kuna kitu kwenye ankara kinaonekana si sahihi |
| `pcc.help.cat.usage_dispute` | Usage I disagree with | Matumizi nisiyokubaliana nayo |
| `pcc.help.cat.missing_benefit` | Something I paid for is missing | Kitu nilicholipia hakipo |
| `pcc.help.cat.account_credit` | My account credit | Salio la akaunti yangu |
| `pcc.help.cat.subscription_change` | Changing my plan | Kubadilisha mpango wangu |
| `pcc.help.cat.cancellation` | Cancelling | Kughairi |
| `pcc.help.status.open` | Waiting for FitFlex | Linasubiri FitFlex |
| `pcc.help.status.answered` | Answered | Limejibiwa |
| `pcc.help.status.closed` | Closed | Limefungwa |
| `pcc.help.related.invoice` | Invoice | Ankara |
| `pcc.help.related.payment_attempt` | Payment | Malipo |
| `pcc.help.related.payment_notice` | Payment notice | Taarifa ya malipo |
| `pcc.help.related.addon` | Add-on | Nyongeza |
| `pcc.help.related.subscription` | Plan | Mpango |
| `pcc.help.related.usage_event` | Usage | Matumizi |
| `pcc.notice.title` | Updates | Taarifa |
| `pcc.notice.deliveryOff` | Shown here only. Nothing is sent by SMS, e-mail or push yet. | Zinaonyeshwa hapa tu. Bado hakuna kinachotumwa kwa SMS, barua pepe wala arifa kwenye simu. |
| `pcc.notice.invoice_issued` | A new invoice is ready. | Ankara mpya iko tayari. |
| `pcc.notice.payment_due` | An invoice is due soon. | Mwisho wa kulipa ankara unakaribia. |
| `pcc.notice.payment_notice_received` | We received your "I have paid" notice. | Tumepokea taarifa yako ya "Nimeshalipa". |
| `pcc.notice.payment_verified` | Your payment was confirmed. | Malipo yako yamethibitishwa. |
| `pcc.notice.payment_rejected` | We could not confirm a payment notice. | Hatukuweza kuthibitisha taarifa ya malipo. |
| `pcc.notice.renewal_approaching` | Your plan renews soon. | Mpango wako utahuishwa hivi karibuni. |
| `pcc.notice.trial_ending` | Your free trial ends soon. | Jaribio lako la bure linaisha hivi karibuni. |
| `pcc.notice.grace_ending` | Your grace period ends soon. | Muda wako wa ziada unaisha hivi karibuni. |
| `pcc.notice.subscription_changed` | Your plan changed. | Mpango wako umebadilika. |
| `pcc.notice.subscription_expired` | Your plan ended; you are on the Free plan. | Mpango wako umeisha; uko kwenye mpango wa Free. |
| `pcc.notice.provider_payment_received` | We received your mobile-money payment. | Tumepokea malipo yako ya mtandao wa simu. |
| `pcc.notice.provider_payment_held` | We are checking a payment. | Tunakagua malipo. |
| `pcc.notice.provider_payment_failed` | A payment did not go through. Nothing was taken. | Malipo hayakukamilika. Hakuna kilichokatwa. |
| `pcc.notice.provider_payment_credit` | Extra money was kept as account credit. | Pesa ya ziada imehifadhiwa kama salio la akaunti. |
| `pcc.notice.usage_budget_warning` | You are close to your usage budget. | Unakaribia kufikia bajeti yako ya matumizi. |
| `pcc.notice.usage_pack_warning` | A usage pack is running low or expiring. | Kifurushi cha matumizi kinakaribia kuisha au kuisha muda. |

### A12. Plans & billing: page chrome, tabs and labels — 24 keys

| Key | English | Swahili draft |
|---|---|---|
| `pcc.nav` | Plans & billing | Mipango na bili |
| `pcc.title` | Plans & billing | Mipango na bili |
| `pcc.subtitle` | Your plan, what it includes, add-ons, invoices, payments and usage. TEST data only: nothing here charges anyone. | Mpango wako, unachojumuisha, nyongeza, ankara, malipo na matumizi. Data ya MAJARIBIO tu: hakuna chochote hapa kinachomtoza mtu yeyote. |
| `pcc.subtitle.staff` | What your workplace's FitFlex plan includes. Only the account owner sees prices, invoices and payments. | Kile ambacho mpango wa FitFlex wa mahali pako pa kazi unajumuisha. Mmiliki wa akaunti pekee ndiye anayeona bei, ankara na malipo. |
| `pcc.off.title` | Plans & billing is not available yet | Mipango na bili bado haipatikani |
| `pcc.off.body` | This area is switched off for now. Nothing about your access has changed. | Sehemu hii imezimwa kwa sasa. Hakuna kilichobadilika kuhusu ufikiaji wako. |
| `pcc.testBanner` | TEST data. Nothing here is a real charge, invoice or fiscal receipt, and FitFlex does not limit any feature based on it. | Data ya MAJARIBIO. Hakuna chochote hapa ambacho ni tozo halisi, ankara halisi au risiti halisi ya kodi, na FitFlex haizuii kipengele chochote kwa kutegemea data hii. |
| `pcc.retry` | Try again | Jaribu tena |
| `pcc.refresh` | Refresh | Onyesha upya |
| `pcc.close` | Close | Funga |
| `pcc.cancel` | Cancel | Ghairi |
| `pcc.back` | Back | Rudi |
| `pcc.confirm` | Confirm | Thibitisha |
| `pcc.none` | Nothing here yet. | Bado hakuna kitu hapa. |
| `pcc.tab.overview` | Overview | Muhtasari |
| `pcc.tab.plan` | Plan | Mpango |
| `pcc.tab.addons` | Add-ons | Nyongeza |
| `pcc.tab.billing` | Billing | Bili |
| `pcc.tab.usage` | Usage | Matumizi |
| `pcc.tab.help` | Help & terms | Msaada na masharti |
| `pcc.tabs` | Plans & billing sections | Sehemu za Mipango na bili |
| `pcc.entryHint` | Your plan, invoices, payments and usage (TEST) | Mpango wako, ankara, malipo na matumizi (MAJARIBIO) |
| `pcc.entryHintStaff` | What your workplace's plan includes | Kile ambacho mpango wa mahali pako pa kazi unajumuisha |
| `pcc.mock.label` | MOCKED for testing: not a real AzamPay answer | JIBU LA KUIGIZA kwa majaribio: si jibu halisi la AzamPay |

### A13. Gym passes: prices, buying, people on a pass, refusals (`gymPass.*`, `ownerScan.passUntil`) — 106 keys

Added after the first pass on 28 Dec 2026. Pass, price, payment and refund wording here is a priority for native review.

| Key | English | Swahili draft |
|---|---|---|
| `ownerScan.passUntil` | Valid until {date} | Inatumika hadi {date} |
| `gymPass.sectionTitle` | Gym Membership Plans | Mipango ya Uanachama wa Gym |
| `gymPass.sectionNote` | Passes set by this gym. They are separate from FitFlex Pass and the daily, weekly and monthly plans. | Pasi zilizowekwa na gym hii. Ni tofauti na FitFlex Pass na mipango ya siku, wiki na mwezi. |
| `gymPass.category.individual` | Individual (1 person) | Binafsi (mtu 1) |
| `gymPass.category.couples` | Couples (2 people) | Wawili (watu 2) |
| `gymPass.category.group` | Group (up to {n} people) | Kikundi (hadi watu {n}) |
| `gymPass.duration.day` | {n} day | Siku {n} |
| `gymPass.duration.days` | {n} days | Siku {n} |
| `gymPass.duration.week` | {n} week | Wiki {n} |
| `gymPass.duration.weeks` | {n} weeks | Wiki {n} |
| `gymPass.duration.month` | {n} month | Mwezi {n} |
| `gymPass.duration.months` | {n} months | Miezi {n} |
| `gymPass.genericLabel` | Gym pass | Pasi ya gym |
| `gymPass.buyTitle` | Buy a gym pass | Nunua pasi ya gym |
| `gymPass.buyAction` | Buy pass | Nunua pasi |
| `gymPass.price` | Price | Bei |
| `gymPass.priceNote` | The gym set this price. You pay once for everyone on the pass. | Bei hii imewekwa na gym. Unalipa mara moja kwa ajili ya watu wote walio kwenye pasi. |
| `gymPass.coversYou` | This pass covers you. | Pasi hii inakujumuisha wewe. |
| `gymPass.othersHint` | Who else is on this pass? Enter a phone number or email for each person (up to {max} besides you). | Nani mwingine yumo kwenye pasi hii? Weka namba ya simu au barua pepe ya kila mtu (hadi watu {max} mbali na wewe). |
| `gymPass.notifyNote` | People you add are told, not asked to approve. Anyone without a FitFlex account gets an invite link and joins the pass when they sign up and verify that contact. | Watu unaowaongeza wanajulishwa tu, hawaombwi kukubali. Asiye na akaunti ya FitFlex atapata kiungo cha mwaliko, na atajiunga na pasi akishajisajili na kuthibitisha namba au barua pepe hiyo. |
| `gymPass.personLabel` | Person {n} | Mtu {n} |
| `gymPass.personHint` | Phone number or email | Namba ya simu au barua pepe |
| `gymPass.personLabelAdd` | Phone number or email | Namba ya simu au barua pepe |
| `gymPass.removeField` | Remove this person | Mwondoe mtu huyu |
| `gymPass.addAnother` | Add another person | Ongeza mtu mwingine |
| `gymPass.terms` | Terms | Masharti |
| `gymPass.acceptTerms` | I accept these terms | Nakubali masharti haya |
| `gymPass.buyFailed` | Could not start this purchase. Try again. | Imeshindikana kuanza ununuzi huu. Jaribu tena. |
| `gymPass.bought` | Pass requested. It starts once the payment is approved. | Ombi la pasi limetumwa. Itaanza malipo yakikubaliwa. |
| `gymPass.error.termsNeeded` | Accept the terms to continue. | Kubali masharti ili uendelee. |
| `gymPass.error.invalidBeneficiaries` | One of the people you entered can't be added to this pass. Check the contacts or choose someone else. | Mmoja wa watu uliowaweka hawezi kuongezwa kwenye pasi hii. Hakikisha namba au barua pepe, au chagua mtu mwingine. |
| `gymPass.error.cannotAddPerson` | This person can't be added to this pass. | Mtu huyu hawezi kuongezwa kwenye pasi hii. |
| `gymPass.error.rateLimited` | Too many attempts. Try again later. | Umejaribu mara nyingi mno. Jaribu tena baadaye. |
| `gymPass.error.rateLimitedSeconds` | Too many attempts. Try again in {time}. | Umejaribu mara nyingi mno. Jaribu tena baada ya {time}. |
| `gymPass.error.tooSoon` | An invite was sent a moment ago. Try again later. | Mwaliko umetumwa muda mfupi uliopita. Jaribu tena baadaye. |
| `gymPass.error.removedByOwner` | The gym removed this person from this pass, so you can't add them again. | Gym imemwondoa mtu huyu kwenye pasi hii, kwa hiyo huwezi kumwongeza tena. |
| `gymPass.error.suspendedByOther` | Only the gym can let this person back in. | Ni gym pekee inayoweza kumruhusu mtu huyu kuingia tena. |
| `gymPass.error.replacementLimit` | You can't replace any more people on this pass. | Huwezi kubadilisha watu wengine zaidi kwenye pasi hii. |
| `gymPass.error.limitExceeded` | This pass has no free place. | Pasi hii haina nafasi iliyo wazi. |
| `gymPass.error.contactProblem` | Check the phone number or email. Each person needs a different, valid contact. | Hakikisha namba ya simu au barua pepe. Kila mtu anahitaji namba au barua pepe sahihi na tofauti. |
| `gymPass.error.headcount` | This pass needs a different number of people. | Pasi hii inahitaji idadi tofauti ya watu. |
| `gymPass.error.planUnavailable` | This pass isn't available any more. | Pasi hii haipatikani tena. |
| `gymPass.error.termsChanged` | The terms changed. Close this and open the pass again. | Masharti yamebadilika. Funga hapa kisha ufungue pasi tena. |
| `gymPass.error.paymentPending` | You already have a payment waiting for this gym. Finish or cancel it first. | Tayari una malipo yanayosubiri kwa gym hii. Yamalize au yaghairi kwanza. |
| `gymPass.error.passNotActive` | This pass isn't running yet. | Pasi hii bado haijaanza kutumika. |
| `gymPass.error.invalidTransition` | That can't be done right now. | Hilo haliwezi kufanyika kwa sasa. |
| `gymPass.error.cannotRemoveBuyer` | The person who bought the pass can't be removed. | Aliyenunua pasi hawezi kuondolewa. |
| `gymPass.error.unavailable` | Gym passes aren't available right now. | Pasi za gym hazipatikani kwa sasa. |
| `gymPass.wait.seconds` | {n} seconds | sekunde {n} |
| `gymPass.wait.minutes` | {n} minutes | dakika {n} |
| `gymPass.mineTitle` | My gym passes | Pasi zangu za gym |
| `gymPass.mineTile` | Passes you bought or share | Pasi ulizonunua au unazoshiriki |
| `gymPass.mineEmpty` | No gym passes yet | Bado huna pasi za gym |
| `gymPass.mineEmptyBody` | When you buy a pass, or someone adds you to one, it shows here. | Ukinunua pasi, au mtu akikuongeza kwenye pasi yake, itaonekana hapa. |
| `gymPass.unavailable` | Gym passes aren't available right now. | Pasi za gym hazipatikani kwa sasa. |
| `gymPass.bought.title` | Passes I bought | Pasi nilizonunua |
| `gymPass.covered.title` | Passes I'm covered by | Pasi zinazonijumuisha |
| `gymPass.status.pending_payment` | Waiting for payment | Inasubiri malipo |
| `gymPass.status.active` | Active | Hai |
| `gymPass.status.expired` | Expired | Imeisha muda |
| `gymPass.status.cancelled` | Cancelled | Imeghairiwa |
| `gymPass.person.awaiting_payment` | Waiting for payment | Inasubiri malipo |
| `gymPass.person.invited` | Invited | Amealikwa |
| `gymPass.person.pending_registration` | Invited | Amealikwa |
| `gymPass.person.active` | Active | Hai |
| `gymPass.person.suspended` | Suspended | Amesimamishwa |
| `gymPass.person.removed` | Removed | Ameondolewa |
| `gymPass.person.you` | You | Wewe |
| `gymPass.person.buyer` | Bought the pass | Mnunuzi wa pasi |
| `gymPass.person.slot` | Person {n} | Mtu {n} |
| `gymPass.person.added` | Person added. They are being told. | Mtu ameongezwa. Anajulishwa. |
| `gymPass.awaitingPayment` | Starts once the payment is approved. | Itaanza malipo yakikubaliwa. |
| `gymPass.sharedExpiry` | Everyone on this pass: valid until {date} | Wote walio kwenye pasi hii: inatumika hadi {date} |
| `gymPass.slots` | {used} of {limit} places used | Nafasi {used} kati ya {limit} zimetumika |
| `gymPass.addPerson` | Add a person | Ongeza mtu |
| `gymPass.addPersonConfirm` | Add | Ongeza |
| `gymPass.personMenu` | Person options | Chaguo za mtu huyu |
| `gymPass.action.suspend` | Pause entry | Sitisha kuingia |
| `gymPass.action.resume` | Let back in | Ruhusu kuingia tena |
| `gymPass.action.remove` | Remove from pass | Ondoa kwenye pasi |
| `gymPass.action.invite` | Share invite link | Shiriki kiungo cha mwaliko |
| `gymPass.invite.none` | No invite link to share for this person right now. | Hakuna kiungo cha mwaliko cha kushiriki kwa mtu huyu kwa sasa. |
| `gymPass.removeTitle` | Remove this person? | Umwondoe mtu huyu? |
| `gymPass.removeBody` | They lose access to this pass. Nothing is refunded and the pass keeps running. You can add someone else in their place. | Atapoteza ruhusa ya kutumia pasi hii. Hakuna pesa itakayorejeshwa na pasi itaendelea kutumika. Unaweza kumwongeza mtu mwingine mahali pake. |
| `gymPass.removeConfirm` | Remove | Ondoa |
| `gymPass.cancelTitle` | Cancel this purchase? | Ughairi ununuzi huu? |
| `gymPass.cancelBody` | The pass has not been paid for yet. Its payment request is cancelled with it. | Pasi bado haijalipiwa. Ombi lake la malipo litaghairiwa pamoja nayo. |
| `gymPass.cancelConfirm` | Cancel purchase | Ghairi ununuzi |
| `gymPass.cancelAction` | Cancel purchase | Ghairi ununuzi |
| `gymPass.leaveAction` | Leave this pass | Jitoe kwenye pasi hii |
| `gymPass.leaveTitle` | Leave this pass? | Ujitoe kwenye pasi hii? |
| `gymPass.leaveBody` | This is permanent. You lose access, nothing is refunded, and neither the buyer nor the gym can add you again to this pass or to any other pass this buyer buys. | Hatua hii ni ya kudumu. Utapoteza ruhusa ya kuitumia, hakuna pesa itakayorejeshwa, na mnunuzi wala gym hawataweza kukuongeza tena kwenye pasi hii au kwenye pasi nyingine yoyote atakayonunua mnunuzi huyu. |
| `gymPass.leaveConfirm` | Leave pass | Jitoe kwenye pasi |
| `gymPass.showQr` | Show my QR | Onyesha QR yangu |
| `gymPass.error.referenceDuplicate` | This transaction ID was already used. Check it and try again. | Namba hii ya muamala ilishatumika. Ihakikishe kisha ujaribu tena. |
| `gymPass.error.alreadyBeneficiary` | This person is already on this pass. | Mtu huyu tayari yumo kwenye pasi hii. |
| `gymPass.error.tooManyAttempts` | Too many attempts. Wait a while and try again. | Umejaribu mara nyingi mno. Subiri kidogo kisha ujaribu tena. |
| `gymPass.error.cannotModifyBuyer` | The person who bought the pass can't be changed. | Aliyenunua pasi hawezi kubadilishwa. |
| `gymPass.error.notAllowed` | You can't do this. | Huwezi kufanya hivi. |
| `gymPass.status.unknown` | Unknown | Haijulikani |
| `gymPass.person.unknown` | Unknown | Haijulikani |
| `gymPass.payLater` | Your pass was requested, but the payment did not finish. Finish the payment from My gym passes. | Ombi la pasi yako limetumwa, lakini malipo hayakukamilika. Kamilisha malipo kutoka Pasi zangu za gym. |
| `gymPass.closeSheet` | Close | Funga |
| `gymPass.error.priceChanged` | The price changed to {amount}. Check it and tap Buy again to confirm. | Bei imebadilika kuwa {amount}. Ihakikishe kisha uguse Nunua pasi tena ili kuthibitisha. |
| `gymPass.error.priceChangedGeneric` | The price changed. Check the new price and tap Buy again to confirm. | Bei imebadilika. Hakikisha bei mpya kisha uguse Nunua pasi tena ili kuthibitisha. |
| `gymPass.invite.sentByMessage` | The invitation was sent by message. | Mwaliko umetumwa kwa ujumbe. |

### A14. iOS permission prompts for location (`ios/Runner/sw.lproj/InfoPlist.strings`) — 2 prompts — PRIORITY

Added 28 Dec 2026. These are the texts iPhone shows when it asks for location, and App Store review reads them. They must say what the English says and nothing more. Before this pass the first one left out run recording and the second was still in English. They are not in `i18n.dart`, so they carry no `TODO(sw-review)` tag; the file has a "Draft, needs native review" comment above each. Not counted in the Part A total above.

"In the background" is written *wakati hutumii app* ("while you are not using the app"), next to *unapotumia app* ("while you are using the app"). The usual technical word is *chinichini*; a test in the app (`test/ios_store_readiness_test.dart`) refuses that word in this file because an older text used it to say nothing runs in the background. If the reviewer prefers *chinichini*, that test has to change with the text. "Distance and pace" is *umbali na mwendo*, as in the run screen.

| Key | English | Swahili draft |
|---|---|---|
| `NSLocationWhenInUseUsageDescription` | FitFlex uses your location to show gyms near you and directions to them, place your gym on the map, record the distance and pace of a run you start and, if you choose, find your approximate area for the shop and the pickup gyms closest to you. | FitFlex hutumia mahali ulipo kukuonyesha gym zilizo karibu nawe na njia za kufika huko, kuweka gym yako kwenye ramani, kurekodi umbali na mwendo wa mbio unazozianzisha na, ukichagua, kukadiria eneo lako kwa ajili ya duka na kupata gym za kuchukulia bidhaa zilizo karibu nawe. |
| `NSLocationAlwaysAndWhenInUseUsageDescription` | FitFlex uses your location while you are using the app, to show gyms near you and directions to them and to place your gym on the map. It uses it in the background only while recording a run you started, so the run keeps recording with your screen locked, and stops when you finish. | FitFlex hutumia mahali ulipo unapotumia app, kukuonyesha gym zilizo karibu nawe na njia za kufika huko na kuweka gym yako kwenye ramani. Hutumia mahali ulipo wakati hutumii app pale tu inaporekodi mbio ulizozianzisha, ili mbio ziendelee kurekodiwa skrini yako ikiwa imefungwa, na huacha unapomaliza. |

## Part B. Other modules (120 keys as first counted; 156 with B4, B5 and B6)

### B1. Programmes and workout rest timer / clips (`programmes.*`, `workout.*`) — 97 keys

| Key | English | Swahili draft |
|---|---|---|
| `programmes.seeSummary` | See your summary | Angalia muhtasari wako |
| `programmes.finished` | You finished {title}! | Umemaliza {title}! |
| `programmes.ended` | {title} has ended | {title} imeisha |
| `programmes.sum.days` | Days done | Siku zilizokamilika |
| `programmes.sum.workouts` | Workouts | Mazoezi |
| `programmes.sum.checkins` | Gym check-ins | Mara za kuingia gym |
| `programmes.sum.bestStreak` | Best streak | Mfululizo bora zaidi |
| `programmes.findNext` | Find your next programme | Tafuta programu yako inayofuata |
| `programmes.backToTraining` | Back to training | Rudi kwenye mazoezi |
| `programmes.dayOf` | Day {n} of {N} | Siku {n} kati ya {N} |
| `programmes.progress` | Programme progress | Maendeleo ya programu |
| `programmes.doneSoFar` | {n} of {total} training days done so far | Siku {n} kati ya {total} za mazoezi zimekamilika hadi sasa |
| `programmes.streak` | {n}-day streak | Mfululizo wa siku {n} |
| `programmes.todayTitle` | Today | Leo |
| `programmes.restDay` | Rest day | Siku ya mapumziko |
| `programmes.gymToday` | Gym day: check in at any FitFlex gym today. | Siku ya gym: ingia kwenye gym yoyote ya FitFlex leo. |
| `programmes.seeSuggested` | See suggested workout | Angalia mazoezi yaliyopendekezwa |
| `programmes.doneCheckin` | Done: checked in | Imekamilika: umeingia gym |
| `programmes.doneCheckinAt` | Done: checked in at {time} | Imekamilika: umeingia gym saa {time} |
| `programmes.source.workout` | Workout | Mazoezi |
| `programmes.source.checkin` | Check-in | Kuingia gym |
| `programmes.state.done` | Done | Imekamilika |
| `programmes.state.today` | Today | Leo |
| `programmes.state.upcoming` | Upcoming | Inakuja |
| `programmes.state.missed` | Missed | Haikufanyika |
| `programmes.state.rest` | Rest | Mapumziko |
| `programmes.stop` | Stop programme | Acha programu |
| `programmes.stopTitle` | Stop this programme? | Acha programu hii? |
| `programmes.stopBody` | Workouts you haven't started are removed. Ones you've finished stay in your history. | Mazoezi ambayo hujaanza yataondolewa. Yale uliyomaliza yatabaki kwenye historia yako. |
| `workout.rest` | Rest {time} | Mapumziko {time} |
| `workout.addRest` | +15 s | +sek 15 |
| `workout.addRestLabel` | Add 15 seconds of rest | Ongeza sekunde 15 za mapumziko |
| `workout.skipRest` | Skip | Ruka |
| `workout.skipRestLabel` | Skip the rest | Ruka mapumziko |
| `workout.nextSet` | Next set | Seti inayofuata |
| `workout.restLeft` | {n} seconds of rest left | Zimebaki sekunde {n} za mapumziko |
| `workout.watchClip` | Watch clip | Tazama video |
| `workout.clipTitle` | Opens in your video player | Itafunguka kwenye kicheza video chako |
| `workout.clipBody` | Clips use mobile data. Use Wi-Fi if you can. | Video hutumia data ya simu. Tumia Wi-Fi ukiweza. |
| `workout.clipDontShow` | Don't show again | Usionyeshe tena |
| `workout.clipOpen` | Open clip | Fungua video |
| `workout.clipFailed` | The clip couldn't be opened. | Video haikuweza kufunguliwa. |
| `workout.stillAlt` | Picture of {name} | Picha ya {name} |
| `programmes.title` | Programmes | Programu |
| `programmes.tileSubtitle` | Free day-by-day plans for home and gym | Mipango ya bure ya siku kwa siku, kwa nyumbani na gym |
| `programmes.browse` | Browse programmes | Tazama programu |
| `programmes.back` | Training | Mazoezi |
| `programmes.emptyTitle` | No programmes yet | Bado hakuna programu |
| `programmes.emptyBody` | New programmes are on the way. | Programu mpya zinakuja. |
| `programmes.noMatch` | No programmes match | Hakuna programu zinazolingana |
| `programmes.clearFilters` | Clear filters | Ondoa vichujio |
| `programmes.clear` | Clear | Ondoa |
| `programmes.filter.goal` | Goal | Lengo |
| `programmes.filter.level` | Level | Kiwango |
| `programmes.filter.length` | Length | Muda |
| `programmes.filter.where` | Where | Mahali |
| `programmes.filter.any` | Any | Yoyote |
| `programmes.length.28` | 28+ days | Siku 28+ |
| `programmes.days` | {n} days | Siku {n} |
| `programmes.free` | Free | Bure |
| `programmes.dayMix` | {gym} gym days, {home} home days, {rest} rest days | Siku {gym} za gym, {home} za nyumbani, {rest} za mapumziko |
| `programmes.more` | +{n} | +{n} |
| `programmes.onProgramme` | You're on {title} · Day {n} of {N} | Uko kwenye {title} · Siku {n} kati ya {N} |
| `programmes.stat.gym` | Gym days | Siku za gym |
| `programmes.stat.home` | Home days | Siku za nyumbani |
| `programmes.stat.rest` | Rest days | Siku za mapumziko |
| `programmes.needs` | What you'll need | Utakachohitaji |
| `programmes.noEquipment` | No equipment | Bila vifaa |
| `programmes.week` | Week {n} | Wiki {n} |
| `programmes.day` | Day {n} | Siku {n} |
| `programmes.type.gym` | Gym | Gym |
| `programmes.type.home` | Home | Nyumbani |
| `programmes.type.rest` | Rest | Mapumziko |
| `programmes.gymAnyGym` | Check in at any FitFlex gym | Ingia kwenye gym yoyote ya FitFlex |
| `programmes.minutes` | ~{n} min | ~Dak {n} |
| `programmes.start` | Start programme | Anza programu |
| `programmes.goToMine` | Go to my programme | Nenda kwenye programu yangu |
| `programmes.startWhen` | When do you want to start? | Unataka kuanza lini? |
| `programmes.today` | Today | Leo |
| `programmes.tomorrow` | Tomorrow | Kesho |
| `programmes.pickDate` | Pick a date | Chagua tarehe |
| `programmes.endsOn` | Ends on {date}. | Inaisha {date}. |
| `programmes.startButton` | Start | Anza |
| `programmes.replaceTitle` | Replace your current plan? | Badilisha mpango wako wa sasa? |
| `programmes.replaceBody` | You're on {plan}. Starting {programme} ends it. Workouts you've finished stay in your history. | Uko kwenye {plan}. Kuanza {programme} kutausitisha. Mazoezi uliyomaliza yatabaki kwenye historia yako. |
| `programmes.replaceTrainer` | This plan was made by {trainer}. | Mpango huu uliandaliwa na {trainer}. |
| `programmes.replace` | Replace plan | Badilisha mpango |
| `programmes.keep` | Keep my plan | Endelea na mpango wangu |
| `programmes.started` | Programme started | Programu imeanza |
| `programmes.unavailable` | This programme is no longer available | Programu hii haipatikani tena |
| `programmes.notAvailable` | Not available | Haipatikani |
| `programmes.notAvailableBody` | Programmes aren't available right now. | Programu hazipatikani kwa sasa. |
| `programmes.startInPast` | The start date can't be in the past. | Tarehe ya kuanza haiwezi kuwa siku iliyopita. |
| `programmes.startTooFar` | Pick a start date within the next 30 days. | Chagua tarehe ya kuanza ndani ya siku 30 zijazo. |
| `programmes.failed` | Something went wrong. Please try again. | Hitilafu imetokea. Tafadhali jaribu tena. |
| `programmes.loadFailed` | Programmes couldn't be loaded. | Imeshindikana kupakia programu. |
| `programmes.retry` | Try again | Jaribu tena |

### B2. Staff and trainer messages for owners (`staff.*`, `owner.*`) — 3 keys

| Key | English | Swahili draft |
|---|---|---|
| `staff.reinstated` | This person was added back on the FitFlex account they already had. They keep signing in with their own PIN, so the PIN you typed was not used. | Mtu huyu amerudishwa kwenye akaunti ya FitFlex aliyokuwa nayo tayari. Ataendelea kuingia kwa PIN yake mwenyewe, kwa hiyo PIN uliyoandika haikutumika. |
| `staff.errSharedWithOtherOwner` | This staff member also works at a gym owned by someone else. Their permissions and account status apply at both gyms, so you can't change them here. You can still change their name and which of your gyms they work at. | Mfanyakazi huyu pia anafanya kazi kwenye gym inayomilikiwa na mtu mwingine. Ruhusa zake na hali ya akaunti yake hutumika kwenye gym zote mbili, kwa hiyo huwezi kuzibadilisha hapa. Bado unaweza kubadilisha jina lake na gym zako anazofanyia kazi. |
| `owner.errTrainerNotAtYourGym` | This trainer no longer works at any of your gyms. | Trainer huyu hafanyi kazi tena kwenye gym yako yoyote. |

### B3. Events: change runner, link ticket, invalid link (`events.*`, `friendInvite.*`) — 20 keys

| Key | English | Swahili draft |
|---|---|---|
| `events.handover.action` | Change runner | Badilisha mkimbiaji |
| `events.handover.title` | Change who runs | Badilisha anayekimbia |
| `events.handover.intro` | Give {name}'s place to someone else. Enter the new runner's details. | Mpe mtu mwingine tiketi ya {name}. Weka taarifa za mkimbiaji mpya. |
| `events.handover.left` | You can change the runner {n} more time(s) for this place ({max} in total). | Unaweza kubadilisha mkimbiaji mara {n} zaidi kwa tiketi hii (jumla mara {max}). |
| `events.handover.effects` | When you save, the old link and ticket QR stop working, and the new runner gets a new link by SMS. You can change the runner until registration closes, and not after the kit has been collected. | Ukihifadhi, kiungo cha zamani na QR ya tiketi vitaacha kufanya kazi, na mkimbiaji mpya atapata kiungo kipya kwa SMS. Unaweza kubadilisha mkimbiaji hadi usajili ufungwe, na si baada ya vifaa vya mbio kuchukuliwa. |
| `events.handover.submit` | Save new runner | Hifadhi mkimbiaji mpya |
| `events.handover.confirm.title` | Change the runner? | Badilisha mkimbiaji? |
| `events.handover.confirm.body` | {old} will no longer be able to use this place. {new} gets a new link and ticket. | {old} hataweza tena kutumia tiketi hii. {new} atapata kiungo kipya na tiketi mpya. |
| `events.handover.confirm.go` | Change runner | Badilisha mkimbiaji |
| `events.handover.done` | Runner changed. The new link was sent. | Mkimbiaji amebadilishwa. Kiungo kipya kimetumwa. |
| `events.handover.notSent` | Runner changed, but the new link couldn't be sent. Use Resend link. | Mkimbiaji amebadilishwa, lakini kiungo kipya hakikuweza kutumwa. Gusa Tuma mwaliko tena. |
| `events.handover.consentNeeded` | Confirm you have their permission to register them. | Thibitisha kuwa una ruhusa yake ya kumsajili. |
| `events.handover.unavailable.title` | This place can't be changed | Tiketi hii haiwezi kubadilishwa |
| `events.handover.unavailable.body` | It may already be claimed, its kit collected, registration closed, or the change limit reached. | Huenda tayari imechukuliwa, vifaa vyake vya mbio vimechukuliwa, usajili umefungwa, au kikomo cha mabadiliko kimefikiwa. |
| `events.claim.linkTicket.title` | Your ticket | Tiketi yako |
| `events.claim.linkTicket.once` | Show this QR code at kit collection. It can be used once. | Onyesha QR hii wakati wa kuchukua vifaa vya mbio. Inaweza kutumika mara moja tu. |
| `events.claim.linkTicket.optional` | Claiming the place is optional. Claim it to keep your results, badges and leaderboard places. | Kuchukua tiketi si lazima. Ichukue ili uhifadhi matokeo yako, beji na nafasi zako kwenye msimamo. |
| `events.claim.phoneNotYet` | Phone codes can't be sent right now. Try again later, or ask {name} for help. | Misimbo ya simu haiwezi kutumwa kwa sasa. Jaribu tena baadaye, au mwombe {name} msaada. |
| `events.claim.invalidAsk` | Text messages sometimes change a link on the way. Ask {name} to send the invitation again. | Ujumbe mfupi (SMS) wakati mwingine hubadilisha kiungo njiani. Mwombe {name} atume mwaliko tena. |
| `friendInvite.invalidBody` | Text messages sometimes change a link on the way. Ask the person who invited you to send it again. | Ujumbe mfupi (SMS) wakati mwingine hubadilisha kiungo njiani. Mwombe aliyekualika akitume tena. |

### B4. Reporting a review or a conversation (`report.*`) — 13 keys

Added 28 Dec 2026 with the Report control on reviews and enquiry conversations (App Store guideline 1.2). Shown only in builds with `UGC_REPORTS` on. "Review" is *maoni*, as in the existing `reviews.*` copy. Not counted in the totals above. The last three were added the same day for the refusals the server gained (your own review; too many reports still waiting; an account that cannot file reports).

| Key | English | Swahili draft |
|---|---|---|
| `report.review.action` | Report this review | Ripoti maoni haya |
| `report.review.confirmTitle` | Report this review? | Ripoti maoni haya? |
| `report.conversation.action` | Report this conversation | Ripoti mazungumzo haya |
| `report.conversation.confirmTitle` | Report this conversation? | Ripoti mazungumzo haya? |
| `report.conversation.confirmBody` | FitFlex staff will be able to read this conversation to review it. | Wafanyakazi wa FitFlex wataweza kusoma mazungumzo haya ili kuyakagua. |
| `report.confirmBody` | Our team will review this report. | Timu yetu itakagua ripoti hii. |
| `report.already` | You have already reported this. | Umesharipoti hili. |
| `report.tooMany` | You have sent several reports in a short time. Try again shortly. | Umetuma ripoti kadhaa kwa muda mfupi. Jaribu tena baada ya muda mfupi. |
| `report.gone` | This is no longer available, so it can't be reported. | Hili halipatikani tena, kwa hiyo haliwezi kuripotiwa. |
| `report.failed` | We couldn't send your report. Try again later. | Hatukuweza kutuma ripoti yako. Jaribu tena baadaye. |
| `report.ownContent` | You can't report your own review. | Huwezi kuripoti maoni yako mwenyewe. |
| `report.tooManyOpen` | You have several reports waiting for review. Please try again after we've looked at them. | Una ripoti kadhaa zinazosubiri kukaguliwa. Tafadhali jaribu tena baada ya sisi kuzikagua. |
| `report.accountRequired` | Reports can't be sent from this account. | Ripoti haziwezi kutumwa kutoka kwenye akaunti hii. |

### B5. "How did you hear about FitFlex?" (`acquisition.*`) — 20 keys

Added 28 Dec 2026. The optional question asked once on the member home, only in builds with `ACQUISITION_SOURCE_PROMPT` on. `acquisition.saveFailed` is shown in the sheet when the answer could not be saved; the member can try again or skip. "Skip" is *ruka*, as on the sheet's own button (`acquisition.skip`). "Trainers" in the list is *ma-trainer*, the plural the app already uses. Instagram, Facebook, WhatsApp and TikTok are brand names, the same in both languages. Not counted in the first totals (see the note at the top).

| Key | English | Swahili draft |
|---|---|---|
| `acquisition.title` | How did you hear about FitFlex? | Ulisikiaje kuhusu FitFlex? |
| `acquisition.body` | Optional. It helps us know which gyms, trainers and campaigns bring people to FitFlex. | Si lazima. Inatusaidia kujua ni gym, ma-trainer na kampeni zipi zinazoleta watu FitFlex. |
| `acquisition.via.instagram` | Instagram | Instagram |
| `acquisition.via.facebook` | Facebook | Facebook |
| `acquisition.via.whatsapp` | WhatsApp | WhatsApp |
| `acquisition.via.tiktok` | TikTok | TikTok |
| `acquisition.via.friend` | A friend | Rafiki |
| `acquisition.via.gym` | My gym | Gym yangu |
| `acquisition.via.trainer` | My trainer | Trainer wangu |
| `acquisition.via.vendor` | A shop/vendor | Duka/muuzaji |
| `acquisition.via.employer` | My employer | Mwajiri wangu |
| `acquisition.via.hotel` | A hotel | Hoteli |
| `acquisition.via.event` | An event | Tukio |
| `acquisition.via.website` | FitFlex website | Tovuti ya FitFlex |
| `acquisition.via.other` | Other | Nyingine |
| `acquisition.code` | Invite code (optional) | Msimbo wa mwaliko (si lazima) |
| `acquisition.codeHint` | That doesn't look like an invite code, so it will be left out. You can still send your answer. | Huu hauonekani kuwa msimbo wa mwaliko, kwa hiyo hautatumwa. Bado unaweza kutuma jibu lako. |
| `acquisition.send` | Send | Tuma |
| `acquisition.skip` | Skip | Ruka |
| `acquisition.saveFailed` | We couldn't save your answer. Check your connection and try again, or skip. | Hatukuweza kuhifadhi jibu lako. Angalia mtandao wako kisha ujaribu tena, au ruka. |

### B6. iPhone-only wording about steps and devices (`*.ios`) — 3 keys

Added 28 Dec 2026. Shown on iPhone in place of the lines that mention Health Connect, because the iPhone app does not count steps yet. Not counted in the first totals (see the note at the top).

| Key | English | Swahili draft |
|---|---|---|
| `activity.getStarted.body.ios` | Log an activity or finish a workout in FitFlex and it counts toward your goals, streaks and challenges. Step counting from this phone is not available on iPhone yet. You can still record runs and log workouts. | Rekodi shughuli au maliza mazoezi ndani ya FitFlex na yatahesabiwa kwenye malengo, mfululizo na challenge zako. Kuhesabu hatua kwa simu hii bado hakupatikani kwenye iPhone. Bado unaweza kurekodi mbio na mazoezi yako. |
| `origin.deviceBody.ios` | Measured by a phone, watch or wearable. FitFlex only ever shows readings a connected device recorded. It never estimates or fills in device data. | Imepimwa na simu, saa au kifaa cha kuvaa. FitFlex huonyesha tu vipimo vilivyorekodiwa na kifaa kilichounganishwa. Haikadirii wala haijazi data ya kifaa. |
| `origin.noDevicesYet.ios` | Step counting from this phone is not available on iPhone yet. You can still record runs and log workouts. Nothing here is device data. | Kuhesabu hatua kwa simu hii bado hakupatikani kwenye iPhone. Bado unaweza kurekodi mbio na mazoezi yako. Hakuna data ya kifaa hapa. |
