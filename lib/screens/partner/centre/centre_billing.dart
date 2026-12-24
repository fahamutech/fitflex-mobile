// Plans & billing: invoices, paying, payment history and add-ons (partner monetisation P6).
// - The mobile-money prompt is for the WHOLE balance, set by the server; the partner never types it.
// - It is offered only when the server says the method is available; otherwise only "I have paid".
// - The phone number is cleared once sent and is never stored on the device.
// - One idempotency key per tap, so a retried tap never asks AzamPay twice.
// - Status checks back off (5, 10, 20, 40 s) and then stop; the partner can refresh by hand.
// - While any payment is unresolved the pay button is replaced by "do not pay again".
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../shared/api_client.dart';
import '../../../shared/components/components.dart';
import '../../../shared/partner_centre/partner_pay_state.dart';
import '../../vendor/documents/document_share_sheet.dart' show DocumentActions;
import 'centre_common.dart';
import 'centre_setup.dart';
import 'centre_help.dart';
import 'partner_centre_repository.dart';

class BillingTab extends StatefulWidget {
  const BillingTab({
    super.key,
    required this.repo,
    required this.providerCheckout,
    required this.onChanged,
  });
  final PartnerCentreRepository repo;
  final bool providerCheckout;
  final Future<void> Function() onChanged;

  @override
  State<BillingTab> createState() => _BillingTabState();
}

/// Open = still to pay (issued or partly paid, with a balance); paid; cancelled (void).
bool _inFilter(Map<String, dynamic> i, String f) {
  if (f == 'all') return true;
  if (f == 'open') {
    return (i['status'] == 'issued' || i['status'] == 'partially_paid') &&
        ((i['balanceTzs'] as num?) ?? 0) > 0;
  }
  return i['status'] == f;
}

class _BillingTabState extends State<BillingTab> {
  late Future<List<Map<String, dynamic>>> _data = _load();
  String _filter = 'all';

  Future<List<Map<String, dynamic>>> _load() => Future.wait([
    widget.repo.invoices(),
    widget.providerCheckout
        ? widget.repo.payments()
        : Future.value(<String, dynamic>{}),
  ]);

  Future<void> _reload() async {
    final f = _load();
    setState(() => _data = f);
    await f.catchError((_) => <Map<String, dynamic>>[]);
    await widget.onChanged();
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _data,
    builder: (context, snap) {
      if (snap.hasError) {
        return FFErrorState(
          message: pcc(context, 'err.load'),
          onRetry: _reload,
          retryLabel: pcc(context, 'retry'),
        );
      }
      if (!snap.hasData) return const FFSkeletonList();
      final invoices = asList(snap.data![0]['invoices']);
      final credit = (snap.data![0]['creditTzs'] as num?) ?? 0;
      final attempts = asList(snap.data![1]['attempts']);
      final unresolvedByInvoice = <String>{
        for (final a in attempts)
          if (payStateOf(a).unresolved) '${a['invoiceId']}',
      };
      return CentreList(
        key: const Key('pcc-billing'),
        onRefresh: _reload,
        children: [
          FFSectionTitle(pcc(context, 'bill.invoices')),
          SmallText(pcc(context, 'bill.notFiscal')),
          FFSegmented(
            key: const Key('pcc-inv-filter'),
            value: _filter,
            options: [
              for (final f in const ['all', 'open', 'paid', 'void'])
                (f, pcc(context, 'bill.filter.$f')),
            ],
            onChanged: (v) => setState(() => _filter = v),
          ),
          if (!invoices.any((i) => _inFilter(i, _filter)))
            SmallText(pcc(context, 'none')),
          for (final i in invoices.where((i) => _inFilter(i, _filter)))
            _InvoiceCard(
              invoice: i,
              unresolved: unresolvedByInvoice.contains('${i['id']}'),
              onOpen: () => showFFSheet<void>(
                context,
                title: pcc(context, 'bill.number'),
                child: InvoiceDetail(repo: widget.repo, id: '${i['id']}'),
              ),
              onPay: () async {
                await showPaySheet(
                  context,
                  repo: widget.repo,
                  invoice: i,
                  providerCheckout: widget.providerCheckout,
                );
                await _reload();
              },
            ),
          if (credit > 0)
            Column(
              key: const Key('pcc-credit-line'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PayStateBadge(PartnerPayState.credited),
                const SizedBox(height: 4),
                FFAlert(
                  message:
                      '${pcc(context, 'bill.creditTitle')}: ${pcc(context, 'bill.creditBody', {'amount': tzs(credit)})}',
                ),
              ],
            ),
          if (widget.providerCheckout) ...[
            FFSectionTitle(pcc(context, 'bill.payments')),
            if (attempts.isEmpty) SmallText(pcc(context, 'none')),
            for (final a in attempts) AttemptRow(attempt: a, repo: widget.repo),
            Align(
              alignment: Alignment.centerLeft,
              child: FFButton(
                key: const Key('pcc-check-status'),
                label: pcc(context, 'bill.refresh'),
                variant: FFButtonVariant.secondary,
                size: FFButtonSize.sm,
                icon: Icons.refresh,
                onPressed: _reload,
              ),
            ),
          ],
          // P6.1 §6: business billing details for finance review (after the invoices, which come first).
          const SizedBox(height: 12),
          BillingSetupCard(repo: widget.repo, onChanged: widget.onChanged),
        ],
      );
    },
  );
}

class _InvoiceCard extends StatelessWidget {
  const _InvoiceCard({
    required this.invoice,
    required this.unresolved,
    required this.onPay,
    required this.onOpen,
  });
  final Map<String, dynamic> invoice;
  final bool unresolved;
  final VoidCallback onPay;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final status = '${invoice['status']}';
    final balance = (invoice['balanceTzs'] as num?) ?? 0;
    final number = '${invoice['number'] ?? ''}';
    final payable =
        balance > 0 &&
        (status == 'issued' || status == 'partially_paid') &&
        invoice['lapsedAt'] == null;
    return FFCard(
      key: Key('pcc-inv-$number'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    number,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                FFBadge(
                  label: pccHas(context, 'bill.inv.$status')
                      ? pcc(context, 'bill.inv.$status')
                      : status,
                  tone: status == 'paid'
                      ? FFBadgeTone.success
                      : status == 'void'
                      ? FFBadgeTone.gray
                      : FFBadgeTone.info,
                ),
                if (invoice['overdue'] == true) ...[
                  const SizedBox(width: 6),
                  FFBadge(
                    label: pcc(context, 'bill.overdue'),
                    tone: FFBadgeTone.danger,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            if (status == 'partially_paid') ...[
              const PayStateBadge(PartnerPayState.partiallySettled),
              SmallText(pcc(context, 'pay.partially_settled.d')),
              const SizedBox(height: 4),
            ],
            Text(
              '${pcc(context, 'bill.total')}: ${tzs(invoice['totalTzs'] as num?)}',
            ),
            Text('${pcc(context, 'bill.balance')}: ${tzs(balance)}'),
            if (invoice['dueAt'] != null)
              SmallText(
                '${pcc(context, 'bill.due')}: ${day(context, invoice['dueAt'])}',
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: FFButton(
                key: Key('pcc-inv-open-$number'),
                label: pcc(context, 'bill.open'),
                size: FFButtonSize.sm,
                variant: FFButtonVariant.ghost,
                onPressed: onOpen,
              ),
            ),
            if (payable) ...[
              const SizedBox(height: 10),
              if (unresolved)
                FFAlert(
                  tone: FFAlertTone.warning,
                  message: pcc(context, 'bill.dontPayAgain'),
                )
              else
                FFButton(
                  key: Key('pcc-pay-$number'),
                  label: pcc(context, 'bill.pay'),
                  size: FFButtonSize.sm,
                  onPressed: onPay,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One mobile-money payment, in the partner's words. The state's own sentence says what happens next.
class AttemptRow extends StatelessWidget {
  const AttemptRow({super.key, required this.attempt, this.repo});
  final Map<String, dynamic> attempt;

  /// With a repository, verified payments offer their confirmation.
  final PartnerCentreRepository? repo;

  @override
  Widget build(BuildContext context) {
    final state = payStateOf(attempt);
    return FFCard(
      key: Key('pcc-attempt-${attempt['reference']}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${attempt['invoiceNumber'] ?? ''} · ${tzs(attempt['amountTzs'] as num?)}',
                  ),
                ),
                PayStateBadge(state),
              ],
            ),
            const SizedBox(height: 4),
            SmallText(pcc(context, 'pay.${state.key}.d')),
            SmallText(
              [
                day(context, attempt['createdAt']),
                if (attempt['operator'] != null) '${attempt['operator']}',
                if (attempt['phoneLast3'] != null)
                  '•••${attempt['phoneLast3']}',
              ].join(' · '),
            ),
            if (repo != null &&
                const {
                  PartnerPayState.fulfilled,
                  PartnerPayState.paidNotApplied,
                  PartnerPayState.reversed,
                }.contains(state))
              Align(
                alignment: Alignment.centerLeft,
                child: FFButton(
                  key: Key('pcc-receipt-${attempt['reference']}'),
                  label: pcc(context, 'bill.receipt'),
                  size: FFButtonSize.sm,
                  variant: FFButtonVariant.ghost,
                  onPressed: () => showFFSheet<void>(
                    context,
                    title: pcc(context, 'bill.receipt'),
                    child: ReceiptView(
                      repo: repo!,
                      attemptId: '${attempt['id']}',
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> showPaySheet(
  BuildContext context, {
  required PartnerCentreRepository repo,
  required Map<String, dynamic> invoice,
  required bool providerCheckout,
}) => showFFSheet<void>(
  context,
  title: pcc(context, 'bill.payTitle', {'number': invoice['number']}),
  child: _PayBody(
    repo: repo,
    invoice: invoice,
    providerCheckout: providerCheckout,
  ),
);

class _PayBody extends StatefulWidget {
  const _PayBody({
    required this.repo,
    required this.invoice,
    required this.providerCheckout,
  });
  final PartnerCentreRepository repo;
  final Map<String, dynamic> invoice;
  final bool providerCheckout;

  @override
  State<_PayBody> createState() => _PayBodyState();
}

class _PayBodyState extends State<_PayBody> {
  late final Future<Map<String, dynamic>> _methods = widget.providerCheckout
      ? widget.repo.paymentMethods()
      : Future.value(<String, dynamic>{'methods': const []});
  Map<String, dynamic>? _attempt;

  @override
  Widget build(BuildContext context) {
    final balance = (widget.invoice['balanceTzs'] as num?) ?? 0;
    return FutureBuilder<Map<String, dynamic>>(
      future: _methods,
      builder: (context, snap) {
        if (!snap.hasData && !snap.hasError) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: FFSpinner()),
          );
        }
        final methods = asList(snap.data?['methods']);
        final push = methods
            .where((m) => m['method'] == 'mobile_money_push')
            .firstOrNull;
        final pushOn = push != null && push['available'] == true;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              pcc(context, 'bill.payAmount', {'amount': tzs(balance)}),
              key: const Key('pcc-pay-amount'),
            ),
            const SizedBox(height: 12),
            if (_attempt != null)
              AttemptTracker(repo: widget.repo, attempt: _attempt!)
            else if (pushOn) ...[
              Text(
                pcc(context, 'bill.method.push'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              if (push['environment'] == 'sandbox')
                SmallText(pcc(context, 'bill.sandbox')),
              _PushForm(
                repo: widget.repo,
                invoiceId: '${widget.invoice['id']}',
                operators: [
                  for (final o in (push['operators'] as List? ?? const []))
                    '$o',
                ],
                onStarted: (a) => setState(() => _attempt = a),
              ),
            ] else
              FFAlert(
                key: const Key('pcc-push-off'),
                message: pcc(context, 'bill.pushOff'),
              ),
            if (_attempt == null) ...[
              const SizedBox(height: 16),
              Text(
                pcc(context, 'bill.method.manual'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              _ManualForm(repo: widget.repo, invoice: widget.invoice),
            ],
          ],
        );
      },
    );
  }
}

class _PushForm extends StatefulWidget {
  const _PushForm({
    required this.repo,
    required this.invoiceId,
    required this.operators,
    required this.onStarted,
  });
  final PartnerCentreRepository repo;
  final String invoiceId;
  final List<String> operators;
  final void Function(Map<String, dynamic> attempt) onStarted;

  @override
  State<_PushForm> createState() => _PushFormState();
}

class _PushFormState extends State<_PushForm> {
  final _phone = TextEditingController();
  late String? _operator = widget.operators.isEmpty
      ? null
      : widget.operators.first;
  // One key per tap: a retry of the same tap (timeout, double tap) reuses it.
  String _key = newPartnerCheckoutKey();
  bool _busy = false;
  String? _error;
  bool _unknown = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
      _unknown = false;
    });
    try {
      final r = await widget.repo.checkout(
        widget.invoiceId,
        phone: _phone.text.trim(),
        operator: _operator,
        idempotencyKey: _key,
      );
      _phone.clear(); // the number is not kept once sent
      _key = newPartnerCheckoutKey();
      widget.onStarted(asMap(r['attempt']));
    } catch (e) {
      if (!mounted) return;
      // Security review M-2: no answer (timeout, network drop) or a server fault means the prompt may have gone out:
      // "no answer yet, do not pay again", same key kept, no resend here. Only a refusal (4xx) is a clear "not
      // started", and only then does the next tap get a new key.
      if (e is ApiException && e.status < 500) {
        _key = newPartnerCheckoutKey();
        setState(() => _error = refusal(context, e));
      } else {
        _phone.clear();
        setState(() => _unknown = true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 8),
      FFTextField(
        key: const Key('pcc-phone'),
        controller: _phone,
        label: pcc(context, 'bill.phone'),
        hint: pcc(context, 'bill.phoneHint'),
        keyboardType: TextInputType.phone,
        onChanged: (_) => setState(() {}),
      ),
      if (widget.operators.length > 1) ...[
        const SizedBox(height: 8),
        FFSegmented(
          value: _operator ?? widget.operators.first,
          options: [for (final o in widget.operators) (o, o)],
          onChanged: (v) => setState(() => _operator = v),
        ),
      ],
      if (_unknown) ...[
        const SizedBox(height: 8),
        FFAlert(
          key: const Key('pcc-push-unknown'),
          tone: FFAlertTone.warning,
          message: pcc(context, 'pay.outcome_unknown.d'),
        ),
      ],
      if (_error != null) ...[
        const SizedBox(height: 8),
        FFAlert(tone: FFAlertTone.error, message: _error!),
      ],
      const SizedBox(height: 8),
      FFButton(
        key: const Key('pcc-send-push'),
        label: pcc(context, 'bill.send'),
        loading: _busy,
        onPressed: _busy || _unknown || _phone.text.trim().length < 9
            ? null
            : _send,
      ),
    ],
  );
}

/// Follows one payment after the prompt: a few spaced checks, then stops and leaves a refresh button.
class AttemptTracker extends StatefulWidget {
  const AttemptTracker({super.key, required this.repo, required this.attempt});
  final PartnerCentreRepository repo;
  final Map<String, dynamic> attempt;

  @override
  State<AttemptTracker> createState() => _AttemptTrackerState();
}

class _AttemptTrackerState extends State<AttemptTracker> {
  late Map<String, dynamic> _a = widget.attempt;
  int _step = 0;
  Timer? _timer;
  bool _stopped = false;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  void _schedule() {
    if (!payStateOf(_a).moving) return;
    if (_step >= partnerStatusBackoff.length) {
      setState(() => _stopped = true);
      return;
    }
    _timer = Timer(partnerStatusBackoff[_step++], _check);
  }

  Future<void> _check() async {
    try {
      final r = await widget.repo.attempt('${_a['id']}');
      if (!mounted) return;
      setState(() => _a = asMap(r['attempt']));
    } catch (_) {
      // A failed check changes nothing; the next one (or the button) tries again.
    }
    if (mounted) _schedule();
  }

  Future<void> _manual() async {
    _timer?.cancel();
    setState(() {
      _step = 0;
      _stopped = false;
    });
    await _check();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = payStateOf(_a);
    final next =
        _step > 0 &&
            _step <= partnerStatusBackoff.length &&
            state.moving &&
            !_stopped
        ? partnerStatusBackoff[_step - 1].inSeconds
        : null;
    return Column(
      key: const Key('pcc-attempt'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PayStateBadge(state),
        const SizedBox(height: 6),
        Text(pcc(context, 'pay.${state.key}.d')),
        if (state.unresolved) ...[
          const SizedBox(height: 6),
          FFAlert(
            tone: FFAlertTone.warning,
            message: pcc(context, 'bill.dontPayAgain'),
          ),
        ],
        if (next != null)
          SmallText(pcc(context, 'bill.nextCheck', {'seconds': next})),
        if (_stopped) SmallText(pcc(context, 'bill.stopped')),
        const SizedBox(height: 8),
        FFButton(
          label: pcc(context, 'bill.refresh'),
          variant: FFButtonVariant.secondary,
          size: FFButtonSize.sm,
          onPressed: _manual,
        ),
      ],
    );
  }
}

const _manualMethods = [
  'mobile_money',
  'bank_transfer',
  'cash_deposit',
  'cheque',
  'other',
];

class _ManualForm extends StatefulWidget {
  const _ManualForm({required this.repo, required this.invoice});
  final PartnerCentreRepository repo;
  final Map<String, dynamic> invoice;

  @override
  State<_ManualForm> createState() => _ManualFormState();
}

class _ManualFormState extends State<_ManualForm> {
  late final _amount = TextEditingController(
    text: '${widget.invoice['balanceTzs'] ?? ''}',
  );
  final _ref = TextEditingController();
  String _method = 'mobile_money';
  bool _busy = false;
  String? _error;
  bool _sent = false;

  @override
  void dispose() {
    _amount.dispose();
    _ref.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      await widget.repo.paymentNotice('${widget.invoice['id']}', {
        'amountTzs': int.tryParse(_amount.text.trim()) ?? 0,
        'method': _method,
        'reference': _ref.text.trim(),
        'paidOn': today,
      });
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) setState(() => _error = refusal(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) {
      return FFAlert(
        key: const Key('pcc-manual-sent'),
        tone: FFAlertTone.success,
        message: pcc(context, 'bill.manual.sent'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SmallText(pcc(context, 'bill.manual.note')),
        const SizedBox(height: 8),
        FFTextField(
          key: const Key('pcc-manual-amount'),
          controller: _amount,
          label: pcc(context, 'bill.manual.amount'),
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _method,
          decoration: InputDecoration(
            labelText: pcc(context, 'bill.manual.method'),
          ),
          items: [
            for (final m in _manualMethods)
              DropdownMenuItem(
                value: m,
                child: Text(pcc(context, 'bill.manual.m.$m')),
              ),
          ],
          onChanged: (v) => setState(() => _method = v ?? _method),
        ),
        const SizedBox(height: 8),
        FFTextField(
          key: const Key('pcc-manual-ref'),
          controller: _ref,
          label: pcc(context, 'bill.manual.reference'),
          onChanged: (_) => setState(() {}),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          FFAlert(tone: FFAlertTone.error, message: _error!),
        ],
        const SizedBox(height: 8),
        FFButton(
          key: const Key('pcc-manual-send'),
          label: pcc(context, 'bill.manual.send'),
          loading: _busy,
          variant: FFButtonVariant.secondary,
          onPressed:
              _busy ||
                  _ref.text.trim().isEmpty ||
                  (int.tryParse(_amount.text.trim()) ?? 0) <= 0
              ? null
              : _send,
        ),
      ],
    );
  }
}

// ── Add-ons: held (stop at period end / keep) and, with PARTNER_ADDONS_SELF_SERVICE on, ordering after a preview ──

class AddOnsTab extends StatefulWidget {
  const AddOnsTab({
    super.key,
    required this.repo,
    required this.ordering,
    this.usageOrdering = false,
    this.usageScope = const {},
  });
  final PartnerCentreRepository repo;
  final bool ordering;

  /// OD-1: the server lets this owner order usage-only packs (some gyms designated).
  final bool usageOrdering;

  /// OD-1: `{eligibleGyms, excludedGyms}` from the server; empty unless partly designated.
  final Map<String, dynamic> usageScope;

  /// Partly designated (the server sends a scope only then): usage packs only,
  /// at the gyms the server names.
  bool get usageOnlyOwner => usageOrdering && usageScope.isNotEmpty;

  @override
  State<AddOnsTab> createState() => _AddOnsTabState();
}

class _AddOnsTabState extends State<AddOnsTab> {
  int _n = 0;
  void _reload() => setState(() => _n++);

  Future<void> _cancel(Map<String, dynamic> a) async {
    final done = await showFFSheet<bool>(
      context,
      title: pcc(context, 'ao.cancel'),
      child: _AddOnCancelForm(repo: widget.repo, id: '${a['id']}'),
    );
    if (done == true) _reload();
  }

  Future<void> _resume(Map<String, dynamic> a) async {
    try {
      await widget.repo.addOnResume('${a['id']}');
      _reload();
    } catch (e) {
      if (mounted) FFSnack.error(context, refusal(context, e));
    }
  }

  Future<void> _order(Map<String, dynamic> o) async {
    final done = await showFFSheet<bool>(
      context,
      title: pcc(context, 'ao.previewTitle'),
      child: _AddOnOrderForm(
        repo: widget.repo,
        offer: o,
        usageScope: widget.usageOnlyOwner ? widget.usageScope : const {},
      ),
    );
    if (done == true && mounted) {
      FFSnack.success(context, pcc(context, 'ao.ordered'));
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) => CentreList(
    key: const Key('pcc-addons'),
    children: [
      FFSectionTitle(pcc(context, 'ao.mine')),
      CentreLoad(
        key: ValueKey('mine-$_n'),
        load: widget.repo.addOnsMine,
        builder: (context, d, _) {
          final held = asList(d['addOns']);
          if (held.isEmpty) return SmallText(pcc(context, 'none'));
          return Column(
            key: const Key('pcc-addons-mine'),
            children: [for (final a in held) _heldCard(context, a)],
          );
        },
      ),
      FFSectionTitle(pcc(context, 'ao.available')),
      CentreLoad(
        key: ValueKey('offers-$_n'),
        load: widget.repo.addOnOffers,
        builder: (context, d, _) {
          final ordering = d['selfServiceOrdering'] == true;
          final offers = asList(d['addOns']);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!ordering) FFAlert(message: pcc(context, 'ao.orderOff')),
              if (ordering && widget.usageOnlyOwner)
                UsageScopeCard(scope: widget.usageScope),
              if (offers.isEmpty) SmallText(pcc(context, 'none')),
              for (final o in offers) _offerCard(context, o, ordering),
            ],
          );
        },
      ),
    ],
  );

  Widget _heldCard(BuildContext context, Map<String, dynamic> a) {
    final live = a['status'] == 'active' || a['status'] == 'grace';
    final recurring = a['billingPeriod'] != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FFCard(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(named(context, asMap(a['addOn'])))),
                  FFBadge(
                    label: pccHas(context, 'ao.status.${a['status']}')
                        ? pcc(context, 'ao.status.${a['status']}')
                        : '${a['status']}',
                    tone: a['status'] == 'active'
                        ? FFBadgeTone.success
                        : a['status'] == 'payment_pending' ||
                              a['status'] == 'grace'
                        ? FFBadgeTone.warning
                        : FFBadgeTone.gray,
                  ),
                ],
              ),
              SmallText(pcc(context, 'ao.qty', {'qty': a['quantity']})),
              if (a['currentPeriodEnd'] != null)
                SmallText(
                  pcc(context, 'ao.until', {
                    'date': day(context, a['currentPeriodEnd']),
                  }),
                ),
              if (a['cancelAtPeriodEnd'] == true)
                SmallText(pcc(context, 'ao.endsAtPeriodEnd')),
              if (a['redundantSince'] != null)
                SmallText(pcc(context, 'ao.redundant')),
              if (a['fulfilmentStatus'] != null &&
                  pccHas(context, 'ao.fulfil.${a['fulfilmentStatus']}'))
                SmallText(pcc(context, 'ao.fulfil.${a['fulfilmentStatus']}')),
              if (live && recurring) ...[
                const SizedBox(height: 8),
                a['cancelAtPeriodEnd'] == true
                    ? FFButton(
                        label: pcc(context, 'ao.resume'),
                        size: FFButtonSize.sm,
                        variant: FFButtonVariant.secondary,
                        onPressed: () => _resume(a),
                      )
                    : FFButton(
                        label: pcc(context, 'ao.cancel'),
                        size: FFButtonSize.sm,
                        variant: FFButtonVariant.secondary,
                        onPressed: () => _cancel(a),
                      ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _offerCard(
    BuildContext context,
    Map<String, dynamic> o,
    bool ordering,
  ) {
    final addOn = asMap(o['addOn']);
    final prices = asList(o['prices']);
    final forSale = o['forSale'] == true;
    final eligible = o['eligible'] == true;
    final usageOnly = o['usageOnly'] == true;
    // OD-1: the server decides; a partly designated owner may order usage-only packs only.
    final mayOrder = !widget.usageOnlyOwner || usageOnly;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: FFCard(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                named(context, addOn),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              if (addOn['description'] != null)
                SmallText('${addOn['description']}'),
              const SizedBox(height: 4),
              FFBadge(
                key: Key('pcc-ao-scope-${addOn['key']}'),
                label: pcc(
                  context,
                  usageOnly ? 'ao.usageOnlyBadge' : 'ao.accountWideBadge',
                ),
                tone: usageOnly ? FFBadgeTone.info : FFBadgeTone.gray,
              ),
              for (final p in prices)
                Text(
                  pcc(context, 'ao.price', {
                    'price': tzs(p['priceTzs'] as num?),
                    'period': p['billingPeriod'] == 'one_time'
                        ? pcc(context, 'ao.oneTime')
                        : pcc(context, 'period.${p['billingPeriod']}'),
                  }),
                ),
              if (!forSale) SmallText(pcc(context, 'ao.notForSale')),
              if (forSale && !eligible)
                SmallText(pcc(context, 'ao.notEligible')),
              if (ordering && widget.usageOnlyOwner && !usageOnly && forSale)
                SmallText(pcc(context, 'ao.needsAllGyms')),
              if (ordering &&
                  mayOrder &&
                  forSale &&
                  eligible &&
                  prices.isNotEmpty) ...[
                const SizedBox(height: 8),
                FFButton(
                  key: Key('pcc-ao-order-${addOn['key']}'),
                  label: pcc(context, 'ao.choose'),
                  size: FFButtonSize.sm,
                  onPressed: () => _order(o),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AddOnCancelForm extends StatefulWidget {
  const _AddOnCancelForm({required this.repo, required this.id});
  final PartnerCentreRepository repo;
  final String id;

  @override
  State<_AddOnCancelForm> createState() => _AddOnCancelFormState();
}

class _AddOnCancelFormState extends State<_AddOnCancelForm> {
  final _reason = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repo.addOnCancel(widget.id, _reason.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = refusal(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SmallText(pcc(context, 'pv.cancel')),
      const SizedBox(height: 8),
      FFTextField(
        controller: _reason,
        label: pcc(context, 'pv.reason'),
        hint: pcc(context, 'pv.reasonHint'),
        maxLines: 3,
        onChanged: (_) => setState(() {}),
      ),
      if (_error != null) ...[
        const SizedBox(height: 8),
        FFAlert(tone: FFAlertTone.error, message: _error!),
      ],
      const SizedBox(height: 12),
      FFButton(
        label: pcc(context, 'confirm'),
        loading: _busy,
        onPressed: _busy || _reason.text.trim().length < 5 ? null : _send,
      ),
    ],
  );
}

/// Check before ordering: the server's preview (writes nothing), then the order. The amount is never typed.
class _AddOnOrderForm extends StatefulWidget {
  const _AddOnOrderForm({
    required this.repo,
    required this.offer,
    this.usageScope = const {},
  });
  final PartnerCentreRepository repo;
  final Map<String, dynamic> offer;

  /// OD-1: shown before confirming when the owner is partly designated.
  final Map<String, dynamic> usageScope;

  @override
  State<_AddOnOrderForm> createState() => _AddOnOrderFormState();
}

class _AddOnOrderFormState extends State<_AddOnOrderForm> {
  late final List<String> _periods = [
    for (final p in asList(widget.offer['prices'])) '${p['billingPeriod']}',
  ];
  late String _period = _periods.first;
  late int _qty = ((asMap(widget.offer['version'])['minQuantity'] as num?) ?? 1)
      .toInt()
      .clamp(1, 1 << 20);
  Future<Map<String, dynamic>>? _pv;
  bool _busy = false;
  String? _error;

  Map<String, dynamic> get _item => {
    'addOnVersionId': asMap(widget.offer['version'])['id'],
    'quantity': _qty,
    if (_period != 'one_time') 'billingPeriod': _period,
  };

  @override
  void initState() {
    super.initState();
    _pv = widget.repo.addOnPreview([_item]);
  }

  void _again() => setState(() => _pv = widget.repo.addOnPreview([_item]));

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repo.addOnOrder(_item);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = refusal(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final max = asMap(widget.offer['version'])['maxQuantity'];
    return FutureBuilder<Map<String, dynamic>>(
      future: _pv,
      builder: (context, snap) {
        final pv = snap.data;
        final first = pv == null ? null : asList(pv['items']).firstOrNull;
        final ok = first?['ok'] == true;
        final setup = pv != null && asMap(pv['pricing'])['tax'] == null;
        final changes = asList(pv?['entitlements']);
        return Column(
          key: const Key('pcc-addon-order'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              named(context, asMap(widget.offer['addOn'])),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (_periods.length > 1) ...[
              const SizedBox(height: 8),
              FFSegmented(
                value: _period,
                options: [
                  for (final p in _periods)
                    (
                      p,
                      p == 'one_time'
                          ? pcc(context, 'ao.oneTime')
                          : pcc(context, 'period.$p'),
                    ),
                ],
                onChanged: (v) {
                  _period = v;
                  _again();
                },
              ),
            ],
            if (max != 1) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: Text(pcc(context, 'ao.qtyLabel'))),
                  FFQuantityStepper(
                    label: pcc(context, 'ao.qtyLabel'),
                    addLabel: pcc(context, 'ao.qtyAdd'),
                    removeLabel: pcc(context, 'ao.qtyRemove'),
                    value: _qty,
                    min: 1,
                    max: max is num ? max.toInt() : 99,
                    onChanged: (v) {
                      _qty = v;
                      _again();
                    },
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            if (snap.hasError)
              FFAlert(
                tone: FFAlertTone.error,
                message: refusal(context, snap.error!),
              ),
            if (!snap.hasData && !snap.hasError)
              const Center(child: FFSpinner()),
            if (first != null && !ok)
              FFAlert(
                tone: FFAlertTone.warning,
                message: pccHas(context, 'err.${first['error']}')
                    ? pcc(context, 'err.${first['error']}')
                    : pcc(context, 'err.code', {'code': first['error']}),
              ),
            if (changes.isNotEmpty) ...[
              Text(
                pcc(context, 'pv.changes'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final c in changes)
                SmallText(
                  '${c['name'] ?? c['key']}: ${c['before'] ?? '-'} → ${c['after'] ?? '-'}',
                ),
            ],
            if (asList(pv?['redundantHeld']).isNotEmpty)
              FFAlert(message: pcc(context, 'ao.redundantWarn')),
            if (ok && !setup)
              Text(
                '${pcc(context, 'pv.estimate')}: ${tzs(asMap(asMap(pv!['pricing'])['estimatedInvoice'])['totalTzs'] as num?)}',
                key: const Key('pcc-ao-estimate'),
              ),
            if (setup)
              FFAlert(
                key: const Key('pcc-ao-setup'),
                message: pcc(context, 'pv.accountSetup'),
              ),
            const SizedBox(height: 4),
            SmallText(pcc(context, 'ao.orderNote')),
            // OD-1: the commercial scope, as the server names it, before confirming.
            if (widget.usageScope.isNotEmpty) ...[
              const SizedBox(height: 8),
              FFAlert(
                key: const Key('pcc-ao-usage-scope'),
                message: pcc(context, 'ao.scopeConfirm', {
                  'gyms': usageGymList(
                    context,
                    asList(widget.usageScope['eligibleGyms']),
                  ),
                  'excluded': usageGymList(
                    context,
                    asList(widget.usageScope['excludedGyms']),
                  ),
                }),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              FFAlert(tone: FFAlertTone.error, message: _error!),
            ],
            const SizedBox(height: 12),
            FFButton(
              key: const Key('pcc-ao-confirm'),
              label: pcc(context, 'ao.order'),
              loading: _busy,
              onPressed: ok && !setup && !_busy ? _send : null,
            ),
          ],
        );
      },
    );
  }
}

/// One invoice: lines, totals, payments noted, and asking FitFlex about it. A TEST document, not fiscal.
class InvoiceDetail extends StatelessWidget {
  const InvoiceDetail({super.key, required this.repo, required this.id});
  final PartnerCentreRepository repo;
  final String id;

  @override
  Widget build(BuildContext context) => CentreLoad(
    load: () => repo.invoice(id),
    builder: (context, d, _) {
      final inv = asMap(d['invoice']);
      final strong = Theme.of(context).textTheme.titleSmall;
      Widget row(String k, Object? v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          children: [
            Expanded(child: Text(pcc(context, k), style: bold ? strong : null)),
            Text(tzs(v as num?), style: bold ? strong : null),
          ],
        ),
      );
      return Column(
        key: const Key('pcc-invoice'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${inv['number'] ?? ''}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(pcc(context, 'bill.lines'), style: strong),
          for (final l in asList(d['lines']))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Expanded(child: Text('${l['description']}')),
                  Text(tzs(l['grossTzs'] as num?)),
                ],
              ),
            ),
          const Divider(height: 20),
          row('bill.subtotal', inv['netTzs']),
          row('bill.tax', inv['taxTzs']),
          row('bill.total', inv['totalTzs'], bold: true),
          row('bill.paid', inv['paidTzs']),
          if (((inv['creditedTzs'] as num?) ?? 0) > 0)
            row('bill.credited', inv['creditedTzs']),
          row('bill.balance', inv['balanceTzs'], bold: true),
          if (inv['status'] == 'partially_paid') ...[
            const SizedBox(height: 8),
            const Align(
              alignment: Alignment.centerLeft,
              child: PayStateBadge(PartnerPayState.partiallySettled),
            ),
          ],
          for (final x in asList(d['notices']))
            SmallText(
              '${pcc(context, 'bill.method.manual')}: ${tzs(x['amountTzs'] as num?)} · ${x['paidOn'] ?? '-'}',
            ),
          const SizedBox(height: 8),
          SmallText(pcc(context, 'bill.notFiscal')),
          const SizedBox(height: 8),
          FFButton(
            key: const Key('pcc-inv-pdf'),
            label: pcc(context, 'bill.pdf'),
            variant: FFButtonVariant.secondary,
            onPressed: () async {
              final name = 'invoice-${inv['number'] ?? 'test'}.pdf';
              try {
                final bytes = await repo.invoicePdf(id);
                if (DocumentActions.isWeb()) {
                  await DocumentActions.openPdf(bytes, name);
                } else {
                  await DocumentActions.shareFile(bytes, name);
                }
              } catch (e) {
                if (context.mounted) {
                  FFSnack.error(context, refusal(context, e));
                }
              }
            },
          ),
          const SizedBox(height: 8),
          FFButton(
            key: const Key('pcc-inv-ask'),
            label: pcc(context, 'help.new'),
            variant: FFButtonVariant.secondary,
            onPressed: () async {
              final ref = await showFFSheet<String>(
                context,
                title: pcc(context, 'help.new'),
                child: NewEnquiryForm(
                  repo: repo,
                  relatedType: 'invoice',
                  relatedId: id,
                ),
              );
              if (ref != null && context.mounted) {
                FFSnack.success(
                  context,
                  pcc(context, 'help.sent', {'ref': ref}),
                );
              }
            },
          ),
        ],
      );
    },
  );
}

/// The confirmation of one verified payment: what was applied and what became credit. Not a fiscal receipt.
class ReceiptView extends StatelessWidget {
  const ReceiptView({super.key, required this.repo, required this.attemptId});
  final PartnerCentreRepository repo;
  final String attemptId;

  @override
  Widget build(BuildContext context) => CentreLoad(
    load: () => repo.receipt(attemptId),
    builder: (context, d, _) {
      final r = asMap(d['receipt']);
      final credit = (r['accountCreditTzs'] as num?) ?? 0;
      return Column(
        key: const Key('pcc-receipt'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${r['invoiceNumber'] ?? ''} · ${r['operator'] ?? ''}'
            '${r['phoneLast3'] != null ? ' •••${r['phoneLast3']}' : ''}',
          ),
          const SizedBox(height: 6),
          Text('${pcc(context, 'bill.amount')}: ${tzs(r['paidTzs'] as num?)}'),
          Text(
            '${pcc(context, 'bill.receipt.applied')}: ${tzs(r['appliedToInvoiceTzs'] as num?)}',
          ),
          if (credit > 0) ...[
            Text('${pcc(context, 'bill.receipt.credit')}: ${tzs(credit)}'),
            const SizedBox(height: 6),
            const Align(
              alignment: Alignment.centerLeft,
              child: PayStateBadge(PartnerPayState.credited),
            ),
          ],
          if (r['reversed'] == true) ...[
            const SizedBox(height: 6),
            const Align(
              alignment: Alignment.centerLeft,
              child: PayStateBadge(PartnerPayState.reversed),
            ),
          ],
          const SizedBox(height: 8),
          SmallText(pcc(context, 'bill.notFiscal')),
        ],
      );
    },
  );
}

/// OD-1 (P7.0 closure §3): the gyms a usage-only purchase covers and those it does
/// not, with why, exactly as the server names them. Nothing here decides anything.
String usageGymName(BuildContext context, Object? g) {
  final name = asMap(g)['name'];
  return name is String && name.trim().isNotEmpty
      ? name
      : pcc(context, 'ao.unnamedGym');
}

String usageGymList(BuildContext context, List<dynamic> gyms) => gyms.isEmpty
    ? pcc(context, 'ao.scopeNone')
    : gyms.map((g) => usageGymName(context, g)).join(', ');

class UsageScopeCard extends StatelessWidget {
  const UsageScopeCard({super.key, required this.scope});
  final Map<String, dynamic> scope;

  @override
  Widget build(BuildContext context) {
    final eligible = asList(scope['eligibleGyms']);
    final excluded = asList(scope['excludedGyms']);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: FFCard(
        key: const Key('pcc-usage-scope'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                pcc(context, 'ao.scopeTitle'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              SmallText(pcc(context, 'ao.scopeIntro')),
              const SizedBox(height: 8),
              Text(pcc(context, 'ao.scopeEligible')),
              for (final g in eligible)
                SmallText(
                  '• ${usageGymName(context, g)}',
                  key: Key('pcc-usage-eligible-${asMap(g)['id']}'),
                ),
              if (eligible.isEmpty) SmallText(pcc(context, 'ao.scopeNone')),
              const SizedBox(height: 8),
              Text(pcc(context, 'ao.scopeExcluded')),
              for (final g in excluded)
                SmallText(
                  '• ${usageGymName(context, g)}: ${pccHas(context, 'ao.scopeReason.${asMap(g)['reason']}') ? pcc(context, 'ao.scopeReason.${asMap(g)['reason']}') : asMap(g)['reason']}',
                  key: Key('pcc-usage-excluded-${asMap(g)['id']}'),
                ),
              if (excluded.isEmpty) SmallText(pcc(context, 'ao.scopeNone')),
            ],
          ),
        ),
      ),
    );
  }
}
