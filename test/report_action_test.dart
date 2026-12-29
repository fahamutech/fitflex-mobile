// The "Report" control on reviews and enquiry conversations (R8-C, App Store
// guideline 1.2): off unless the build has UGC_REPORTS; when on, it asks
// first, sends POST /social/reports with the review's or conversation's id,
// and says what happened (new, already reported, too many, refused).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitflexmobile/screens/trainer/trainer_enquiries_page.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/models.dart';
import 'package:fitflexmobile/shared/ugc_reports_flag.dart';
import 'package:fitflexmobile/shared/widgets/report_action.dart';
import 'package:fitflexmobile/shared/widgets/reviews_section.dart';

import 'support/recording_api.dart';

const _reports = 'POST /social/reports';
const _newReport = RawResponse(201, '{"report":{"id":"rep1","status":"open"}}');

Widget _review({ReportTarget target = ReportTarget.gymReview}) =>
    Center(child: ReportAction(target: target, targetId: 'r1'));

/// Answers the question and waits for the request and the message.
Future<void> _answer(WidgetTester tester, {bool confirm = true}) async {
  await tester.tap(
    find.byKey(Key(confirm ? 'report-confirm' : 'report-cancel')),
  );
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pumpAndSettle();
}

/// Opens the menu, picks Report and answers the question.
Future<void> _report(WidgetTester tester, {bool confirm = true}) async {
  await tester.tap(find.byType(ReportAction));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('report-action-item')));
  await tester.pumpAndSettle();
  await _answer(tester, confirm: confirm);
}

void _seedGymReviews(RecordingApi api, {Map<String, dynamic>? mine}) {
  api.on('GET /gyms/gym1/rating', {
    'averageRating': 4,
    'reviewCount': 2,
    'distribution': {'5': 1, '3': 1},
  });
  api.on('GET /gyms/gym1/reviews', [
    {'id': 'r1', 'rating': 5, 'text': 'Clean', 'memberName': 'Aisha M.'},
    {'id': 'r2', 'rating': 3, 'text': 'Busy', 'memberName': 'Juma K.'},
  ]);
  api.on('GET /me/gyms/gym1/can-review', {
    'eligible': true,
    'hasExistingReview': mine != null,
    'existingReviewId': mine?['id'],
  });
  if (mine != null) api.on('GET /me/gyms/gym1/review', mine);
}

const _gymReviews = SingleChildScrollView(
  child: ReviewsSection(subject: ReviewSubject.gym, subjectId: 'gym1'),
);

Finder _control(String type, String id) =>
    find.byKey(Key('report-action-$type-$id'));

Map<String, dynamic> _engagement() => {
  'id': 'tng_1',
  'type': 'enquiry',
  'status': 'read',
  'unread': false,
  'lastMessageFrom': 'member',
  'member': {'id': 'usr_m', 'displayName': 'Neema'},
  'messages': [
    {'from': 'member', 'text': 'Hello', 'at': '2026-09-28T08:00:00Z'},
  ],
};

void main() {
  tearDown(() => debugUgcReportsOverride = null);

  group('UGC_REPORTS off (the default build)', () {
    test('the define is off unless the build sets it', () {
      expect(kUgcReports, isFalse);
      expect(ugcReportsEnabled, isFalse);
    });

    apiTest('the control draws nothing', (tester, api) async {
      await pumpPage(tester, api, _review());
      expect(find.byType(PopupMenuButton<String>), findsNothing);
      expect(tester.getSize(find.byType(ReportAction)), Size.zero);
    });

    apiTest('gym reviews have no Report control', (tester, api) async {
      _seedGymReviews(api);
      await pumpPage(tester, api, _gymReviews);
      expect(find.text('Clean'), findsOneWidget);
      expect(find.byType(ReportAction), findsNothing);
    });

    apiTest('a trainer conversation has no Report control', (
      tester,
      api,
    ) async {
      await pumpPage(
        tester,
        api,
        TrainerEnquiryPage(engagement: _engagement()),
        user: const {'id': 't1', 'userType': 'trainer'},
      );
      expect(find.text('Hello'), findsOneWidget);
      expect(find.byType(ReportAction), findsNothing);
    });
  });

  group('UGC_REPORTS on', () {
    setUp(() => debugUgcReportsOverride = true);

    apiTest('a new report (201) is sent with the id and thanked', (
      tester,
      api,
    ) async {
      api.on(_reports, _newReport);
      final host = await pumpPage(tester, api, _review());
      // A real tap target with a name for screen readers.
      final size = tester.getSize(find.byType(PopupMenuButton<String>));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
      expect(find.byTooltip('Report this review'), findsOneWidget);

      await tester.tap(find.byType(ReportAction));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-action-item')));
      await tester.pumpAndSettle();
      expect(find.text('Report this review?'), findsOneWidget);
      expect(find.text('Our team will review this report.'), findsOneWidget);
      expect(api.sent('POST', '/social/reports'), isFalse);
      await _answer(tester);

      expect(api.only('POST', '/social/reports').body, {
        'targetType': 'gym_review',
        'targetId': 'r1',
      });
      expect(
        host.snack(host.tr('community.reportedToast')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    apiTest('a repeat (200) says it was already reported', (
      tester,
      api,
    ) async {
      api.on(_reports, {
        'report': {'id': 'rep1', 'status': 'open'},
      });
      final host = await pumpPage(tester, api, _review());
      await _report(tester);
      expect(api.only('POST', '/social/reports').body, isNotNull);
      expect(host.snack('You have already reported this.'), findsOneWidget);
      expect(host.snack(host.tr('community.reportedToast')), findsNothing);
    });

    apiTest('cancelling sends nothing', (tester, api) async {
      api.on(_reports, _newReport);
      await pumpPage(tester, api, _review());
      await _report(tester, confirm: false);
      expect(api.sent('POST', '/social/reports'), isFalse);
      expect(find.byType(SnackBar), findsNothing);
    });

    for (final (status, code, key) in const [
      (429, 'rate_limited', 'report.tooMany'),
      // Too many still waiting is not "slow down": it has its own words.
      (429, 'too_many_open_reports', 'report.tooManyOpen'),
      (400, 'own_content', 'report.ownContent'),
      (403, 'reporter_account_required', 'report.accountRequired'),
      (404, 'not_found', 'report.gone'),
      // The server's own flag is off: the new types are unknown to it.
      (400, 'invalid_report', 'report.failed'),
      (403, 'forbidden', 'report.failed'),
      (500, 'failed', 'report.failed'),
    ]) {
      apiTest('a $status $code answer is explained, never thrown', (
        tester,
        api,
      ) async {
        api.fail(_reports, status, {'error': code, 'retryAfterSeconds': 30});
        final host = await pumpPage(tester, api, _review());
        await _report(tester);
        expect(api.sent('POST', '/social/reports'), isTrue);
        expect(host.snack(host.tr(key)), findsOneWidget);
        expect(find.textContaining(code), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    apiTest('the same in Swahili', (tester, api) async {
      api.on(_reports, {
        'report': {'id': 'rep1', 'status': 'open'},
      });
      final host = await pumpPage(tester, api, _review(), lang: 'sw');
      expect(find.byTooltip('Ripoti maoni haya'), findsOneWidget);
      await tester.tap(find.byType(ReportAction));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-action-item')));
      await tester.pumpAndSettle();
      expect(find.text('Ripoti maoni haya?'), findsOneWidget);
      expect(find.text('Timu yetu itakagua ripoti hii.'), findsOneWidget);
      await _answer(tester);
      expect(host.snack('Umesharipoti hili.'), findsOneWidget);
    });

    apiTest('a review with no id has no control', (tester, api) async {
      await pumpPage(
        tester,
        api,
        const Center(
          child: ReportAction(target: ReportTarget.gymReview, targetId: ''),
        ),
      );
      expect(find.byType(PopupMenuButton<String>), findsNothing);
    });

    apiTest('a member can report other reviews but not their own', (
      tester,
      api,
    ) async {
      _seedGymReviews(api, mine: {'id': 'r1', 'rating': 5, 'text': 'Clean'});
      api.on(_reports, _newReport);
      await pumpPage(
        tester,
        api,
        _gymReviews,
        user: const {'id': 'm1', 'userType': 'member'},
      );
      expect(find.byKey(const Key('review-mine')), findsOneWidget);
      expect(find.byKey(const Key('review-r1')), findsOneWidget);
      expect(_control('gym_review', 'r1'), findsNothing);
      expect(_control('gym_review', 'r2'), findsOneWidget);

      await tester.ensureVisible(_control('gym_review', 'r2'));
      await tester.pumpAndSettle();
      await _report(tester);
      expect(api.only('POST', '/social/reports').body, {
        'targetType': 'gym_review',
        'targetId': 'r2',
      });
    });

    apiTest('every review is reportable by a member who wrote none', (
      tester,
      api,
    ) async {
      _seedGymReviews(api);
      await pumpPage(tester, api, _gymReviews);
      expect(_control('gym_review', 'r1'), findsOneWidget);
      expect(_control('gym_review', 'r2'), findsOneWidget);
    });

    apiTest('no control while it is not known which review is the reader\'s', (
      tester,
      api,
    ) async {
      _seedGymReviews(api);
      api.fail('GET /me/gyms/gym1/can-review', 500);
      await pumpPage(tester, api, _gymReviews);
      expect(find.text('Clean'), findsOneWidget);
      expect(find.byType(ReportAction), findsNothing);
    });

    apiTest('a trainer reports a conversation after being told staff can '
        'read it', (tester, api) async {
      api.on(_reports, _newReport);
      final host = await pumpPage(
        tester,
        api,
        TrainerEnquiryPage(engagement: _engagement()),
        user: const {'id': 't1', 'userType': 'trainer'},
      );
      expect(_control('trainer_enquiry', 'tng_1'), findsOneWidget);
      expect(find.byTooltip('Report this conversation'), findsOneWidget);

      await tester.tap(find.byType(ReportAction));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-action-item')));
      await tester.pumpAndSettle();
      expect(find.text('Report this conversation?'), findsOneWidget);
      expect(
        find.text(
          'FitFlex staff will be able to read this conversation to review it.',
        ),
        findsOneWidget,
      );
      await _answer(tester);
      expect(api.only('POST', '/social/reports').body, {
        'targetType': 'trainer_enquiry',
        'targetId': 'tng_1',
      });
      expect(
        host.snack(host.tr('community.reportedToast')),
        findsOneWidget,
      );
    });
  });

  test('the wire names are the backend\'s target types', () {
    expect(ReportTarget.values.map((t) => t.wire), [
      'gym_review',
      'trainer_review',
      'product_review',
      'trainer_enquiry',
      'shop_enquiry',
    ]);
    expect(
      ReportTarget.values.where((t) => t.isConversation),
      [ReportTarget.trainerEnquiry, ReportTarget.shopEnquiry],
    );
  });

  test('an error that is not from the server still gets plain words', () {
    final en = FFLocale();
    expect(
      reportErrorMessage(en, TimeoutException('slow')),
      en.t('error.network'),
    );
    expect(reportErrorMessage(en, StateError('x')), en.t('report.failed'));
    expect(
      reportErrorMessage(en, ApiException(429, {'error': 'rate_limited'})),
      en.t('report.tooMany'),
    );
  });

  test('each refusal with its own reason has its own words, in both '
      'languages', () {
    final sw = FFLocale()..set(const Locale('sw'));
    final en = FFLocale();
    String say(FFLocale l, int status, Object? body) =>
        reportErrorMessage(l, ApiException(status, body));

    expect(
      say(en, 400, {'error': 'own_content'}),
      "You can't report your own review.",
    );
    expect(
      say(sw, 400, {'error': 'own_content'}),
      'Huwezi kuripoti maoni yako mwenyewe.',
    );
    expect(
      say(en, 429, {'error': 'too_many_open_reports', 'limit': 20}),
      'You have several reports waiting for review. Please try again after '
      "we've looked at them.",
    );
    expect(
      say(sw, 429, {'error': 'too_many_open_reports', 'limit': 20}),
      FFLocale.textOf('sw', 'report.tooManyOpen'),
    );
    expect(
      say(en, 403, {'error': 'reporter_account_required'}),
      "Reports can't be sent from this account.",
    );
    expect(
      say(sw, 403, {'error': 'reporter_account_required'}),
      FFLocale.textOf('sw', 'report.accountRequired'),
    );
    // The two 429s are told apart; a 429 with no reason is "slow down".
    expect(
      say(en, 429, {'error': 'too_many_open_reports', 'limit': 20}),
      isNot(say(en, 429, {'error': 'rate_limited', 'retryAfterSeconds': 30})),
    );
    expect(say(en, 429, null), en.t('report.tooMany'));
    // A reason on another status is not trusted to mean the same thing.
    expect(say(en, 500, {'error': 'own_content'}), en.t('report.failed'));
    expect(say(en, 403, {'error': 'forbidden'}), en.t('report.failed'));
    expect(
      say(en, 403, {'error': 'vendor_staff_inactive'}),
      en.t('report.failed'),
    );
    // Drafts replace the English in Swahili; the limit is never quoted.
    for (final key in [
      'report.ownContent',
      'report.tooManyOpen',
      'report.accountRequired',
    ]) {
      expect(
        FFLocale.textOf('sw', key),
        isNot(FFLocale.textOf('en', key)),
        reason: key,
      );
    }
  });

  test('every report string is in both languages and promises no time', () {
    final en = FFLocale.keysOf('en').where((k) => k.startsWith('report.'));
    final sw = FFLocale.keysOf('sw').where((k) => k.startsWith('report.'));
    expect(en.toSet(), sw.toSet());
    expect(en, hasLength(13));
    // The owner has not decided a response time: none is stated.
    final time = RegExp(
      r'\d|hour|day|week|soon|saa|siku|wiki',
      caseSensitive: false,
    );
    for (final key in [
      'report.confirmBody',
      'report.conversation.confirmBody',
      'community.reportedToast',
      'report.ownContent',
      'report.tooManyOpen',
      'report.accountRequired',
    ]) {
      for (final lang in ['en', 'sw']) {
        expect(FFLocale.textOf(lang, key), isNot(matches(time)), reason: key);
      }
    }
    expect(
      FFLocale.textOf('sw', 'report.conversation.confirmBody'),
      'Wafanyakazi wa FitFlex wataweza kusoma mazungumzo haya ili kuyakagua.',
    );
  });
}
