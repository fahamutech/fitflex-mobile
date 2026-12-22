import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/api_client.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_redemption.dart';
import '../../../shared/rewards/redemption.dart';
import '../../../shared/shop_checkout.dart' show newCheckoutKey;

/// M6D.7: ask FitFlex to correct one redemption of this gym (M6b). The
/// partner never reverses anything: FitFlex decides, and the member keeps
/// their own right to report a problem. What was typed stays on screen if
/// sending fails; a retry reuses the same key, so it is filed once.
class PartnerRewardCorrectionPage extends StatefulWidget {
  const PartnerRewardCorrectionPage({
    super.key,
    required this.gymId,
    required this.reference,
  });

  final String gymId;
  final String reference;

  @override
  State<PartnerRewardCorrectionPage> createState() =>
      _PartnerRewardCorrectionPageState();
}

class _PartnerRewardCorrectionPageState
    extends State<PartnerRewardCorrectionPage> {
  final _text = TextEditingController();
  String? _reason;
  bool _confirmed = false;
  bool _sending = false;
  String? _key;
  String? _sentWith;
  String? _fieldError;
  String? _sendError;
  bool _closed = false;
  RewardCase? _case;
  bool _linked = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _reason;
    final text = _text.text.trim();
    if (reason == null) {
      setState(() => _fieldError = context.tr('prewards.corr.reason'));
      return;
    }
    if (text.length < 3) {
      setState(() => _fieldError = context.tr('prewards.corr.explainShort'));
      return;
    }
    if (!_confirmed) {
      setState(() => _fieldError = context.tr('prewards.corr.confirmNeeded'));
      return;
    }
    // A changed request is a new request; the same one keeps its key.
    final fingerprint = '$reason|$text';
    if (_key == null || _sentWith != fingerprint) {
      _key = newCheckoutKey().replaceFirst('chk_', 'pcr_');
      _sentWith = fingerprint;
    }
    setState(() {
      _sending = true;
      _fieldError = null;
      _sendError = null;
    });
    try {
      final out = await AppScope.of(context).api.partnerCorrectionRequest(
        widget.gymId,
        widget.reference,
        reason: reason,
        explanation: text,
        idempotencyKey: _key!,
      );
      if (!mounted) return;
      setState(() {
        _case = RewardCase.fromJson(out['case']);
        _linked = out['linked'] == true;
        _sending = false;
      });
    } catch (e) {
      if (!mounted) return;
      final code = e is ApiException ? e.code : null;
      setState(() {
        _sending = false;
        if (code == 'correction_window_closed') {
          _closed = true;
        } else {
          _sendError = context.tr(
            code != null &&
                    const {
                      'duplicate_submission',
                      'already_corrected',
                      'already_decided',
                      'redemption_not_found',
                      'validation_failed',
                    }.contains(code)
                ? 'rewards.caseError.$code'
                : partnerErrorKey(e),
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('prewards.hub.mistake'))),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(FFTokens.spacingLg),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _content(context),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  List<Widget> _content(BuildContext context) {
    final c = _case;
    if (c != null) {
      return [
        Semantics(
          liveRegion: true,
          container: true,
          child: FFEmptyState(
            key: const Key('prewards-corr-sent'),
            icon: Icons.mark_email_read_outlined,
            title: context.tr('prewards.corr.sent.title'),
            body: [
              context.tr('prewards.corr.sent.body').replaceFirst('{id}', c.id),
              if (_linked) context.tr('prewards.corr.linked'),
              context.tr('prewards.case.noReverse'),
            ].join('\n\n'),
          ),
        ),
        const SizedBox(height: FFTokens.spacingMd),
        FFButton(
          key: const Key('prewards-corr-view'),
          label: context.tr('prewards.corr.viewCase'),
          fullWidth: true,
          onPressed: () => context.pushReplacement(
            AppRoutes.partnerRewardCase(widget.gymId, c.id),
          ),
        ),
      ];
    }
    if (_closed) {
      return [
        FFEmptyState(
          key: const Key('prewards-corr-closed'),
          icon: Icons.timer_off_outlined,
          title: context.tr('prewards.corr.closed'),
        ),
      ];
    }
    final theme = Theme.of(context);
    return [
      Text(widget.reference, style: theme.textTheme.titleMedium),
      const SizedBox(height: FFTokens.spacingSm),
      FFAlert(message: context.tr('prewards.corr.intro')),
      const SizedBox(height: FFTokens.spacingMd),
      Text(
        context.tr('prewards.corr.reason'),
        style: theme.textTheme.titleSmall,
      ),
      const SizedBox(height: FFTokens.spacingSm),
      for (final r in partnerCorrectionReasons) ...[
        FFChoiceTile(
          key: Key('prewards-corr-$r'),
          title: context.tr('prewards.corr.reason.$r'),
          selected: _reason == r,
          minHeight: 52,
          onSelected: () => setState(() => _reason = r),
        ),
        const SizedBox(height: FFTokens.spacingXs),
      ],
      const SizedBox(height: FFTokens.spacingSm),
      Semantics(
        container: true,
        child: FFTextField(
          key: const Key('prewards-corr-text'),
          controller: _text,
          label: context.tr('prewards.corr.explain'),
          maxLines: 5,
          minLines: 3,
          maxLength: 2000,
        ),
      ),
      CheckboxListTile(
        key: const Key('prewards-corr-confirm'),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _confirmed,
        title: Text(context.tr('prewards.corr.confirm')),
        onChanged: (v) => setState(() => _confirmed = v ?? false),
      ),
      if (_fieldError != null) ...[
        FFAlert(tone: FFAlertTone.warning, message: _fieldError!),
        const SizedBox(height: FFTokens.spacingSm),
      ],
      if (_sendError != null) ...[
        FFAlert(
          key: const Key('prewards-corr-error'),
          tone: FFAlertTone.error,
          message: _sendError!,
        ),
        const SizedBox(height: FFTokens.spacingSm),
      ],
      FFButton(
        key: const Key('prewards-corr-send'),
        label: context.tr('prewards.corr.send'),
        fullWidth: true,
        loading: _sending,
        onPressed: _sending ? null : _send,
      ),
    ];
  }
}
