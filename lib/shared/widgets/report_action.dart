import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../api_client.dart';
import '../api_error_message.dart';
import '../components/components.dart';
import '../i18n.dart';
import '../ugc_reports_flag.dart';

/// What can be reported with [ReportAction]. [wire] is the `targetType` of
/// `POST /social/reports`; the id that goes with it is the review's id, the
/// member ↔ trainer conversation's id or the shop enquiry's id.
enum ReportTarget {
  gymReview('gym_review'),
  trainerReview('trainer_review'),
  productReview('product_review'),
  trainerEnquiry('trainer_enquiry'),
  shopEnquiry('shop_enquiry');

  const ReportTarget(this.wire);

  final String wire;

  /// A private conversation: reporting it lets FitFlex staff read it, and the
  /// person is told so before they confirm.
  bool get isConversation => this == trainerEnquiry || this == shopEnquiry;
}

/// What to tell someone whose report was not taken. Never the raw error.
String reportErrorMessage(FFLocale locale, Object error) {
  if (error is ApiException) {
    // The refusals with a reason of their own come first: a 429 is either
    // "slow down" or "too many still waiting", and they read differently.
    return switch ((error.status, error.code)) {
      (400, 'own_content') => locale.t('report.ownContent'),
      (429, 'too_many_open_reports') => locale.t('report.tooManyOpen'),
      (403, 'reporter_account_required') => locale.t('report.accountRequired'),
      (429, _) => locale.t('report.tooMany'),
      (404, _) => locale.t('report.gone'),
      _ => locale.t('report.failed'),
    };
  }
  if (isNetworkError(error)) return locale.t('error.network');
  return locale.t('report.failed');
}

/// The "more" button on a review or a conversation with one entry, Report:
/// it asks first, sends the report and says what happened (a snackbar; on a
/// sheet, a small dialog over it). Nothing is drawn while [ugcReportsEnabled]
/// is off or there is no [targetId] to report.
class ReportAction extends StatelessWidget {
  const ReportAction({super.key, required this.target, required this.targetId});

  final ReportTarget target;
  final String targetId;

  /// The button is this wide and tall (at least 44pt on every platform).
  static const double tapTarget = 48;

  String get _actionKey => target.isConversation
      ? 'report.conversation.action'
      : 'report.review.action';

  Future<void> _report(BuildContext context) async {
    final locale = FFLocaleScope.of(context);
    final messenger = FFSnack.of(context);
    final api = AppScope.of(context).api;
    // On a sheet (product details, a store) a snackbar would come up behind
    // the sheet, so the answer is shown over it instead.
    final navigator = ModalRoute.of(context) is PopupRoute
        ? Navigator.of(context)
        : null;
    void say(String message, void Function(String message) snack) {
      if (navigator == null) return snack(message);
      if (!navigator.mounted) return;
      showDialog<void>(
        context: navigator.context,
        builder: (ctx) => AlertDialog(
          key: const Key('report-result'),
          content: Text(message),
          actions: [
            FFButton(
              key: const Key('report-result-close'),
              label: locale.t('common.close'),
              variant: FFButtonVariant.ghost,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      );
    }

    final confirmed = await showFFConfirmDialog(
      context,
      title: locale.t(
        target.isConversation
            ? 'report.conversation.confirmTitle'
            : 'report.review.confirmTitle',
      ),
      message: locale.t(
        target.isConversation
            ? 'report.conversation.confirmBody'
            : 'report.confirmBody',
      ),
      confirmLabel: locale.t('community.report'),
      confirmKey: const Key('report-confirm'),
      cancelKey: const Key('report-cancel'),
    );
    if (!confirmed) return;
    try {
      final isNew = await api.reportContent(target.wire, targetId);
      if (isNew) {
        say(locale.t('community.reportedToast'), messenger.success);
      } else {
        say(locale.t('report.already'), messenger.info);
      }
    } catch (e) {
      say(reportErrorMessage(locale, e), messenger.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ugcReportsEnabled || targetId.isEmpty) return const SizedBox.shrink();
    final label = context.tr(_actionKey);
    return SizedBox(
      width: tapTarget,
      height: tapTarget,
      child: PopupMenuButton<String>(
        key: Key('report-action-${target.wire}-$targetId'),
        tooltip: label,
        padding: EdgeInsets.zero,
        icon: const Icon(Icons.more_vert),
        onSelected: (_) => _report(context),
        itemBuilder: (_) => [
          PopupMenuItem(
            key: const Key('report-action-item'),
            value: 'report',
            child: Text(label),
          ),
        ],
      ),
    );
  }
}
