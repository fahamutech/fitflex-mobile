// Plans & billing: invoices, paying, payment history and add-ons (partner monetisation P6).
// - The mobile-money prompt is for the WHOLE balance, set by the server; the partner never types it.
// - It is offered only when the server says the method is available; otherwise only "I have paid".
// - The phone number is cleared once sent and is never stored on the device.
// - One idempotency key per tap, so a retried tap never asks AzamPay twice.
// - Status checks back off (5, 10, 20, 40 s) and then stop; the partner can refresh by hand.
// - While any payment is unresolved the pay button is replaced by "do not pay again".
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../shared/components/components.dart';
import '../../../shared/partner_centre/partner_pay_state.dart';
import 'centre_common.dart';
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

class _BillingTabState extends State<BillingTab> {
  late Future<List<Map<String, dynamic>>> _data = _load();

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
          if (invoices.isEmpty) SmallText(pcc(context, 'none')),
          for (final i in invoices)
            _InvoiceCard(
              invoice: i,
              unresolved: unresolvedByInvoice.contains('${i['id']}'),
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
            for (final a in attempts) AttemptRow(attempt: a),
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
  });
  final Map<String, dynamic> invoice;
  final bool unresolved;
  final VoidCallback onPay;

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
  const AttemptRow({super.key, required this.attempt});
  final Map<String, dynamic> attempt;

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

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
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
      if (mounted) setState(() => _error = refusal(context, e));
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
      if (_error != null) ...[
        const SizedBox(height: 8),
        FFAlert(tone: FFAlertTone.error, message: _error!),
      ],
      const SizedBox(height: 8),
      FFButton(
        key: const Key('pcc-send-push'),
        label: pcc(context, 'bill.send'),
        loading: _busy,
        onPressed: _busy || _phone.text.trim().length < 9 ? null : _send,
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

// ── Add-ons (held only; buying stays with FitFlex while ordering is off) ──

class AddOnsTab extends StatelessWidget {
  const AddOnsTab({super.key, required this.repo, required this.ordering});
  final PartnerCentreRepository repo;
  final bool ordering;

  @override
  Widget build(BuildContext context) => CentreLoad(
    load: repo.addOnsMine,
    builder: (context, d, reload) {
      final held = asList(d['addOns']);
      return CentreList(
        key: const Key('pcc-addons'),
        children: [
          FFSectionTitle(pcc(context, 'ao.mine')),
          if (!ordering) FFAlert(message: pcc(context, 'ao.orderOff')),
          if (held.isEmpty) SmallText(pcc(context, 'none')),
          for (final a in held)
            FFCard(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(named(context, asMap(a['addOn']))),
                        ),
                        FFBadge(
                          label: pccHas(context, 'ao.status.${a['status']}')
                              ? pcc(context, 'ao.status.${a['status']}')
                              : '${a['status']}',
                          tone: a['status'] == 'active'
                              ? FFBadgeTone.success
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
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
