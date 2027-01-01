// Paying FitFlex's own Lipa Namba by hand, until AzamPay is live (owner's
// decision, 2027-01-01; fitflex-functions docs/lipa-namba-payments.md).
//
// GET /payments/options carries
//   lipaNamba: { number, accountName, network|null, qr|null, proofs, products }
// only while the server has it switched on. The member pays the number from
// their own phone, then sends ONE proof for the payment request they already
// have: the confirmation SMS as it came, a receipt (photo or PDF), or the
// transaction ID. Nothing is active until staff find the money and approve.

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app_scope.dart';
import '../../../shared/api_client.dart';
import '../../../shared/api_error_message.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/formatters.dart';
import '../../../shared/i18n.dart';
import '../../../shared/models.dart';

/// What a member can send to show they paid.
abstract final class PaymentProofKind {
  static const sms = 'sms';
  static const receipt = 'receipt';
  static const transactionId = 'transaction_id';
}

/// The Lipa Namba to pay, as the server offers it.
class LipaNamba {
  const LipaNamba({
    required this.number,
    required this.accountName,
    required this.proofs,
    this.network,
    this.qr,
  });

  final String number;
  final String accountName;
  final String? network;

  /// The text of the merchant's QR, drawn again here.
  final String? qr;

  /// The kinds of proof taken, in the order they are offered: the message
  /// first, because a transaction ID is easy to mistype.
  final List<String> proofs;

  /// The `lipaNamba` block of [options] when [role] can pay a [productType]
  /// request with it; null otherwise (switched off, or another product).
  static LipaNamba? from(
    Map<String, dynamic>? options,
    String? productType, {
    String role = 'member',
  }) {
    final m = options?['lipaNamba'];
    if (role != 'member' || productType == null || m is! Map) return null;
    String? text(Object? v) {
      final t = v?.toString().trim() ?? '';
      return t.isEmpty ? null : t;
    }

    final products = m['products'];
    if (products is! List || !products.contains(productType)) return null;
    final number = text(m['number']);
    final name = text(m['accountName']);
    final offered = m['proofs'] is List ? m['proofs'] as List : const [];
    final proofs = [
      for (final k in const [
        PaymentProofKind.sms,
        PaymentProofKind.receipt,
        PaymentProofKind.transactionId,
      ])
        if (offered.contains(k)) k,
    ];
    if (number == null || name == null || proofs.isEmpty) return null;
    return LipaNamba(
      number: number,
      accountName: name,
      network: text(m['network']),
      qr: text(m['qr']),
      proofs: proofs,
    );
  }
}

/// A receipt the member picked.
class PickedReceipt {
  const PickedReceipt(this.bytes, this.name);
  final Uint8List bytes;
  final String name;
}

/// Picks a receipt: a picture from the gallery, or a PDF. Tests replace it.
@visibleForTesting
Future<PickedReceipt?> Function({required bool pdf}) pickPaymentReceipt =
    _pickFromDevice;

/// Puts the device's own picker back after a test.
@visibleForTesting
void resetPaymentReceiptPicker() => pickPaymentReceipt = _pickFromDevice;

Future<PickedReceipt?> _pickFromDevice({required bool pdf}) async {
  if (pdf) {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    return file == null
        ? null
        : PickedReceipt(await file.readAsBytes(), file.name);
  }
  // Small enough to send on a slow connection, still readable.
  final image = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 2400,
    maxHeight: 2400,
    imageQuality: 85,
  );
  return image == null
      ? null
      : PickedReceipt(await image.readAsBytes(), image.name);
}

/// Opens the Lipa Namba page for a payment request. Resolves true when a
/// proof was sent while it was open. [sent] is the request as the app knows
/// it, when a proof may already be there.
Future<bool> openLipaNambaPage(
  BuildContext context, {
  required LipaNamba lipa,
  required String paymentRequestId,
  required num amountTzs,
  PaymentRequest? sent,
}) async {
  final out = await Navigator.of(context, rootNavigator: true).push<bool>(
    MaterialPageRoute(
      builder: (_) => LipaNambaPage(
        lipa: lipa,
        paymentRequestId: paymentRequestId,
        amountTzs: amountTzs,
        sent: sent,
      ),
    ),
  );
  return out == true;
}

/// The server's refusals, in the words of this page.
const _errors = {
  'sms_required': 'lipa.err.smsRequired',
  'sms_too_long': 'lipa.err.smsTooLong',
  'sms_not_recognised': 'lipa.err.smsUnknown',
  'payment_reference_required': 'lipa.err.idRequired',
  'payment_reference_invalid': 'lipa.err.idInvalid',
  'no_file_provided': 'lipa.err.receiptRequired',
  'empty_file': 'lipa.err.receiptUnreadable',
  'unsupported_file_type': 'lipa.err.receiptType',
  'unreadable_image': 'lipa.err.receiptUnreadable',
  'invalid_multipart': 'lipa.err.receiptUnreadable',
  'encrypted_pdf': 'lipa.err.receiptLocked',
  'pdf_with_active_content': 'lipa.err.receiptLocked',
  'file_too_large': 'lipa.err.receiptTooLarge',
  'payment_proof_used': 'lipa.err.used',
  'payment_already_verified': 'lipa.err.checked',
  'payment_not_pending': 'lipa.err.decided',
  'payment_in_progress': 'lipa.err.promptOpen',
  'not_payable_this_way': 'lipa.err.off',
  'feature_disabled': 'lipa.err.off',
  'too_many_attempts': 'lipa.err.tooMany',
};

/// Pay the Lipa Namba, then send the SMS, the receipt or the transaction ID.
class LipaNambaPage extends StatefulWidget {
  const LipaNambaPage({
    super.key,
    required this.lipa,
    required this.paymentRequestId,
    required this.amountTzs,
    this.sent,
  });

  final LipaNamba lipa;
  final String paymentRequestId;
  final num amountTzs;
  final PaymentRequest? sent;

  @override
  State<LipaNambaPage> createState() => _LipaNambaPageState();
}

class _LipaNambaPageState extends State<LipaNambaPage> {
  final _sms = TextEditingController();
  final _id = TextEditingController();
  late String _kind = widget.lipa.proofs.first;
  PickedReceipt? _receipt;
  bool _busy = false;
  String? _error;

  /// A proof is with FitFlex: what was sent, and what was found in it.
  late String? _sentKind = widget.sent?.proofKind;
  late String? _reference = widget.sent?.memberReference;
  num? _smsAmount;
  bool _amountDiffers = false;

  /// Something was sent while this page was open.
  bool _sentNow = false;

  /// The form is shown again to replace what was sent.
  bool _replacing = false;

  @override
  void dispose() {
    _sms.dispose();
    _id.dispose();
    super.dispose();
  }

  Future<void> _copyNumber() async {
    await Clipboard.setData(ClipboardData(text: widget.lipa.number));
    if (mounted) FFSnack.success(context, context.tr('lipa.copied'));
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (!mounted) return;
    setState(() {
      if (text == null || text.isEmpty) {
        _error = context.tr('lipa.err.nothingToPaste');
      } else {
        _sms.text = text.length > _smsMax ? text.substring(0, _smsMax) : text;
        _error = null;
      }
    });
  }

  Future<void> _pick({required bool pdf}) async {
    try {
      final file = await pickPaymentReceipt(pdf: pdf);
      if (!mounted || file == null) return;
      setState(() {
        _receipt = file;
        _error = null;
      });
    } catch (_) {
      // No permission, or a file the phone could not open.
      if (mounted) {
        setState(() => _error = context.tr('lipa.err.receiptUnreadable'));
      }
    }
  }

  Future<void> _send() async {
    if (_busy) return; // a second tap must not send twice
    final missing = switch (_kind) {
      PaymentProofKind.sms when _sms.text.trim().isEmpty =>
        'lipa.err.smsRequired',
      PaymentProofKind.receipt when _receipt == null =>
        'lipa.err.receiptRequired',
      PaymentProofKind.transactionId when _id.text.trim().isEmpty =>
        'lipa.err.idRequired',
      _ => null,
    };
    if (missing != null) {
      setState(() => _error = context.tr(missing));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final api = AppScope.of(context).api;
    try {
      final out = _kind == PaymentProofKind.receipt
          ? await api.sendPaymentReceipt(
              widget.paymentRequestId,
              bytes: _receipt!.bytes,
              filename: _receipt!.name,
            )
          : await api.sendPaymentProof(
              widget.paymentRequestId,
              sms: _kind == PaymentProofKind.sms ? _sms.text.trim() : null,
              transactionId: _kind == PaymentProofKind.transactionId
                  ? _id.text.trim()
                  : null,
            );
      if (!mounted) return;
      final found = out['found'] is Map ? out['found'] as Map : const {};
      setState(() {
        _busy = false;
        _sentKind = _kind;
        _sentNow = true;
        _replacing = false;
        _reference = found['reference']?.toString();
        _smsAmount = found['amountTzs'] as num?;
        _amountDiffers = found['amountMatches'] == false;
      });
      FocusManager.instance.primaryFocus?.unfocus();
    } catch (e) {
      if (!mounted) return;
      final key = e is ApiException ? _errors[e.code] : null;
      setState(() {
        _busy = false;
        _error = key != null
            ? context.tr(key)
            : errorMessage(FFLocaleScope.of(context), e);
      });
    }
  }

  void _close() => Navigator.of(context).pop(_sentNow);

  @override
  Widget build(BuildContext context) {
    final waiting = _sentKind != null && !_replacing;
    return PopScope<bool>(
      // The system Back also says whether something was sent.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: context.tr('a11y.back'),
            onPressed: _close,
            icon: const Icon(Icons.arrow_back),
          ),
          title: Text(context.tr('lipa.title')),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(FFTokens.spacingLg),
                children: waiting ? _sent(context) : _form(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _form(BuildContext context) {
    final theme = Theme.of(context);
    return [
      _PayCard(
        lipa: widget.lipa,
        amountTzs: widget.amountTzs,
        onCopy: _copyNumber,
      ),
      const SizedBox(height: FFTokens.spacingMd),
      FFCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr('lipa.step2'),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: FFTokens.spacingXs),
            Text(
              context.tr('lipa.step2Body'),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: FFTokens.spacingSm),
            Wrap(
              spacing: FFTokens.spacingSm,
              children: [
                for (final k in widget.lipa.proofs)
                  FFFilterChip(
                    key: Key('lipa-proof-$k'),
                    label: context.tr('lipa.proof.$k'),
                    selected: _kind == k,
                    tone: FFFilterChipTone.tint,
                    selection: FFChipSelection.radio,
                    onSelected: _busy
                        ? () {}
                        : () => setState(() {
                            _kind = k;
                            _error = null;
                          }),
                  ),
              ],
            ),
            const SizedBox(height: FFTokens.spacingMd),
            ...switch (_kind) {
              PaymentProofKind.sms => _smsFields(context),
              PaymentProofKind.receipt => _receiptFields(context),
              _ => _idFields(context),
            },
            if (_error case final error?) ...[
              const SizedBox(height: FFTokens.spacingMd),
              Semantics(
                liveRegion: true,
                child: FFAlert(
                  key: const Key('lipa-error'),
                  message: error,
                  tone: FFAlertTone.error,
                ),
              ),
            ],
            const SizedBox(height: FFTokens.spacingMd),
            FFButton(
              key: const Key('lipa-send'),
              label: context.tr('lipa.send'),
              fullWidth: true,
              loading: _busy,
              onPressed: _busy ? null : _send,
            ),
          ],
        ),
      ),
      if (_replacing) ...[
        const SizedBox(height: FFTokens.spacingSm),
        FFButton(
          key: const Key('lipa-keep'),
          label: context.tr('lipa.keep'),
          variant: FFButtonVariant.ghost,
          fullWidth: true,
          maxLines: 2,
          onPressed: _busy
              ? null
              : () => setState(() {
                  _replacing = false;
                  _error = null;
                }),
        ),
      ],
    ];
  }

  /// The server takes up to this many characters.
  static const _smsMax = 1000;

  List<Widget> _smsFields(BuildContext context) => [
    FFButton(
      key: const Key('lipa-paste'),
      label: context.tr('lipa.paste'),
      icon: Icons.content_paste,
      variant: FFButtonVariant.secondary,
      fullWidth: true,
      onPressed: _busy ? null : _paste,
    ),
    const SizedBox(height: FFTokens.spacingMd),
    FFTextField(
      key: const Key('lipa-sms'),
      controller: _sms,
      label: context.tr('lipa.smsLabel'),
      helperText: context.tr('lipa.smsHelp'),
      minLines: 4,
      maxLines: 8,
      enabled: !_busy,
      keyboardType: TextInputType.multiline,
      autofillHints: const [],
      inputFormatters: [LengthLimitingTextInputFormatter(_smsMax)],
      onChanged: (_) => _clearError(),
    ),
  ];

  List<Widget> _receiptFields(BuildContext context) {
    final file = _receipt;
    return [
      Text(
        context.tr('lipa.receiptHelp'),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const SizedBox(height: FFTokens.spacingSm),
      FFButton(
        key: const Key('lipa-receipt-photo'),
        label: context.tr('lipa.receiptPhoto'),
        icon: Icons.photo_library_outlined,
        variant: FFButtonVariant.secondary,
        fullWidth: true,
        maxLines: 2,
        onPressed: _busy ? null : () => _pick(pdf: false),
      ),
      const SizedBox(height: FFTokens.spacingSm),
      FFButton(
        key: const Key('lipa-receipt-pdf'),
        label: context.tr('lipa.receiptPdf'),
        icon: Icons.picture_as_pdf_outlined,
        variant: FFButtonVariant.secondary,
        fullWidth: true,
        maxLines: 2,
        onPressed: _busy ? null : () => _pick(pdf: true),
      ),
      if (file != null) ...[
        const SizedBox(height: FFTokens.spacingSm),
        Row(
          key: const Key('lipa-receipt-picked'),
          children: [
            Icon(
              Icons.attach_file,
              size: 20,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: FFTokens.spacingSm),
            Expanded(
              child: Text(
                file.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    ];
  }

  List<Widget> _idFields(BuildContext context) => [
    FFTextField(
      key: const Key('lipa-id'),
      controller: _id,
      label: context.tr('lipa.proof.transaction_id'),
      helperText: context.tr('lipa.idHelp'),
      enabled: !_busy,
      textCapitalization: TextCapitalization.characters,
      autofillHints: const [],
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9._\- ]')),
        LengthLimitingTextInputFormatter(40),
      ],
      onChanged: (_) => _clearError(),
    ),
  ];

  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  /// Sent, and waiting for staff. Never "paid".
  List<Widget> _sent(BuildContext context) {
    final theme = Theme.of(context);
    return [
      FFCard(
        child: Column(
          key: const Key('lipa-sent'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.hourglass_top_rounded,
              size: 40,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: FFTokens.spacingSm),
            Text(
              context.tr('lipa.sentTitle'),
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: FFTokens.spacingXs),
            Text(
              context.tr('lipa.sentBody'),
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: FFTokens.spacingMd),
            _Line(
              label: context.tr('lipa.amount'),
              value: formatCurrency(widget.amountTzs),
            ),
            _Line(
              label: context.tr('lipa.youSent'),
              value: context.tr('lipa.proof.$_sentKind'),
            ),
            if (_reference case final ref?)
              _Line(
                key: const Key('lipa-found-id'),
                label: context.tr('lipa.proof.transaction_id'),
                value: ref,
              ),
            if (_amountDiffers && _smsAmount != null) ...[
              const SizedBox(height: FFTokens.spacingSm),
              FFAlert(
                key: const Key('lipa-amount-differs'),
                message: context
                    .tr('lipa.amountDiffers')
                    .replaceFirst('{sms}', formatCurrency(_smsAmount!))
                    .replaceFirst('{price}', formatCurrency(widget.amountTzs)),
                tone: FFAlertTone.warning,
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: FFTokens.spacingMd),
      FFButton(
        key: const Key('lipa-done'),
        label: context.tr('momo.done'),
        fullWidth: true,
        onPressed: _close,
      ),
      const SizedBox(height: FFTokens.spacingSm),
      FFButton(
        key: const Key('lipa-replace'),
        label: context.tr('lipa.replace'),
        variant: FFButtonVariant.ghost,
        fullWidth: true,
        maxLines: 2,
        onPressed: () => setState(() => _replacing = true),
      ),
    ];
  }
}

/// Step 1: how much, to which number, under which name, and the QR.
class _PayCard extends StatelessWidget {
  const _PayCard({
    required this.lipa,
    required this.amountTzs,
    required this.onCopy,
  });

  final LipaNamba lipa;
  final num amountTzs;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FFCard(
      child: Column(
        key: const Key('lipa-pay-card'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context
                .tr('lipa.step1')
                .replaceFirst('{amount}', formatCurrency(amountTzs)),
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: FFTokens.spacingMd),
          Text(
            lipa.network == null
                ? context.tr('lipa.number')
                : '${context.tr('lipa.number')} (${lipa.network})',
            style: theme.textTheme.bodySmall,
          ),
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  lipa.number,
                  key: const Key('lipa-number'),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
              ),
              const SizedBox(width: FFTokens.spacingSm),
              FFButton(
                key: const Key('lipa-copy'),
                label: context.tr('common.copy'),
                icon: Icons.copy,
                size: FFButtonSize.sm,
                variant: FFButtonVariant.secondary,
                onPressed: onCopy,
              ),
            ],
          ),
          const SizedBox(height: FFTokens.spacingSm),
          Text(context.tr('lipa.name'), style: theme.textTheme.bodySmall),
          Text(
            lipa.accountName,
            key: const Key('lipa-name'),
            style: theme.textTheme.titleSmall,
          ),
          if (lipa.qr case final qr?) ...[
            const SizedBox(height: FFTokens.spacingMd),
            Center(
              child: Semantics(
                image: true,
                label: context.tr('lipa.qrLabel'),
                child: ExcludeSemantics(
                  child: FFQrCode(
                    key: const Key('lipa-qr'),
                    data: qr,
                    size: 200,
                  ),
                ),
              ),
            ),
            const SizedBox(height: FFTokens.spacingXs),
            Text(
              context.tr('lipa.qrHelp'),
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: FFTokens.spacingMd),
          Text(
            context.tr('lipa.checkName'),
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: FFTokens.spacingXs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
        const SizedBox(width: FFTokens.spacingSm),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
      ],
    ),
  );
}
