// Plans & billing: usage and help (partner monetisation P6).
// - Usage keeps operational and billable usage apart, and says clearly when something is unlimited.
//   Essential operational and security messages are never shown as chargeable usage.
// - Help: billing enquiries (8 categories) answered by "FitFlex" with no staff names; an enquiry never
//   changes a financial record. Notices are shown here only (delivery off). Terms are explanations
//   and drafts pending counsel: nothing to accept.
import 'package:flutter/material.dart';

import '../../../shared/components/components.dart';
import 'centre_common.dart';
import 'partner_centre_repository.dart';

const enquiryCategories = [
  'unrecognised_payment',
  'payment_not_confirmed',
  'invoice_discrepancy',
  'usage_dispute',
  'missing_benefit',
  'account_credit',
  'subscription_change',
  'cancellation',
];

// ── Usage ─────────────────────────────────────────────────────────────────

class UsageTab extends StatelessWidget {
  const UsageTab({super.key, required this.repo});
  final PartnerCentreRepository repo;

  @override
  Widget build(BuildContext context) => CentreLoad(
    load: repo.usage,
    builder: (context, d, reload) {
      final meters = asList(d['meters']);
      final disputes = asList(d['disputes']);
      return CentreList(
        key: const Key('pcc-usage'),
        children: [
          FFSectionTitle(pcc(context, 'use.title')),
          SmallText(pcc(context, 'use.essential')),
          if (meters.isEmpty) SmallText(pcc(context, 'use.none')),
          for (final m in meters) _MeterCard(m: m),
          if (disputes.isNotEmpty) ...[
            FFSectionTitle(pcc(context, 'use.disputes')),
            for (final x in disputes)
              Row(
                children: [
                  Expanded(child: Text(day(context, x['createdAt']))),
                  FFBadge(
                    label: pcc(context, 'use.dispute.${x['status']}'),
                    tone: FFBadgeTone.gray,
                  ),
                ],
              ),
          ],
        ],
      );
    },
  );
}

class _MeterCard extends StatelessWidget {
  const _MeterCard({required this.m});
  final Map<String, dynamic> m;

  @override
  Widget build(BuildContext context) {
    final meter = asMap(m['meter']);
    final billable = m['billable'] == true;
    final unlimited = m['unlimited'] == true;
    final allowances = asList(m['allowances']);
    final rate = m['rate'] == null ? null : asMap(m['rate']);
    return FFCard(
      key: Key('pcc-meter-${meter['key']}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    named(context, meter),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                FFBadge(
                  label: pcc(
                    context,
                    billable ? 'use.billable' : 'use.operational',
                  ),
                  tone: billable ? FFBadgeTone.warning : FFBadgeTone.gray,
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (unlimited)
              Text(
                pcc(
                  context,
                  m['unlimitedBecause'] == 'default_plan'
                      ? 'use.unlimitedFree'
                      : 'use.unlimited',
                ),
                key: Key('pcc-unlimited-${meter['key']}'),
              )
            else
              for (final a in allowances)
                SmallText(
                  '${pcc(context, 'use.used')}: ${a['used']}'
                  '${a['total'] == null ? '' : ' / ${a['total']} · ${pcc(context, 'use.left')}: ${a['remaining']}'}',
                ),
            if (rate != null && billable)
              SmallText(
                pcc(context, 'use.rate', {
                  'price': tzs(rate['unitPriceTzs'] as num?),
                }),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Help ──────────────────────────────────────────────────────────────────

class HelpTab extends StatefulWidget {
  const HelpTab({super.key, required this.repo});
  final PartnerCentreRepository repo;

  @override
  State<HelpTab> createState() => _HelpTabState();
}

class _HelpTabState extends State<HelpTab> {
  int _key = 0;

  Future<void> _new() async {
    final ref = await showFFSheet<String>(
      context,
      title: pcc(context, 'help.new'),
      child: NewEnquiryForm(repo: widget.repo),
    );
    if (!mounted || ref == null) return;
    FFSnack.success(context, pcc(context, 'help.sent', {'ref': ref}));
    setState(() => _key++);
  }

  @override
  Widget build(BuildContext context) => CentreList(
    key: const Key('pcc-help'),
    children: [
      Row(
        children: [
          Expanded(child: FFSectionTitle(pcc(context, 'help.enquiries'))),
          FFButton(
            key: const Key('pcc-enquiry-new'),
            label: pcc(context, 'help.new'),
            size: FFButtonSize.sm,
            icon: Icons.add,
            onPressed: _new,
          ),
        ],
      ),
      SmallText(pcc(context, 'help.noEffect')),
      CentreLoad(
        key: ValueKey('enq-$_key'),
        load: widget.repo.enquiries,
        builder: (context, d, reload) {
          final list = asList(d['enquiries']);
          if (list.isEmpty) return SmallText(pcc(context, 'help.noEnquiries'));
          return Column(
            children: [
              for (final e in list)
                FFActionTile(
                  key: Key('pcc-enq-${e['reference']}'),
                  icon: Icons.forum_outlined,
                  title:
                      '${e['reference']} · ${pcc(context, 'help.cat.${e['category']}')}',
                  subtitle:
                      '${pcc(context, 'help.status.${e['status']}')} · ${day(context, e['updatedAt'])}',
                  onTap: () async {
                    await showFFSheet<void>(
                      context,
                      title: '${e['reference']}',
                      child: EnquiryThread(repo: widget.repo, id: '${e['id']}'),
                    );
                    reload();
                  },
                ),
            ],
          );
        },
      ),
      CentreLoad(
        load: widget.repo.notifications,
        builder: (context, d, _) => _Notices(list: asList(d['notifications'])),
      ),
      CentreLoad(
        load: widget.repo.terms,
        builder: (context, d, _) => _Terms(terms: d),
      ),
    ],
  );
}

class NewEnquiryForm extends StatefulWidget {
  const NewEnquiryForm({
    super.key,
    required this.repo,
    this.relatedType,
    this.relatedId,
  });
  final PartnerCentreRepository repo;
  final String? relatedType;
  final String? relatedId;

  @override
  State<NewEnquiryForm> createState() => _NewEnquiryFormState();
}

class _NewEnquiryFormState extends State<NewEnquiryForm> {
  String _category = enquiryCategories.first;
  final _msg = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _msg.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await widget.repo.openEnquiry({
        'category': _category,
        'message': _msg.text.trim(),
        if (widget.relatedType != null) 'relatedType': widget.relatedType,
        if (widget.relatedId != null) 'relatedId': widget.relatedId,
      });
      if (mounted) {
        Navigator.of(context).pop('${asMap(r['enquiry'])['reference']}');
      }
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
      if (widget.relatedType != null)
        SmallText(pcc(context, 'help.related.${widget.relatedType}')),
      DropdownButtonFormField<String>(
        key: const Key('pcc-enquiry-category'),
        initialValue: _category,
        isExpanded: true,
        decoration: InputDecoration(labelText: pcc(context, 'help.category')),
        items: [
          for (final c in enquiryCategories)
            DropdownMenuItem(
              value: c,
              child: Text(pcc(context, 'help.cat.$c')),
            ),
        ],
        onChanged: (v) => setState(() => _category = v ?? _category),
      ),
      const SizedBox(height: 8),
      FFTextField(
        key: const Key('pcc-enquiry-message'),
        controller: _msg,
        label: pcc(context, 'help.message'),
        hint: pcc(context, 'help.messageHint'),
        maxLines: 5,
        minLines: 3,
        onChanged: (_) => setState(() {}),
      ),
      if (_error != null) ...[
        const SizedBox(height: 8),
        FFAlert(tone: FFAlertTone.error, message: _error!),
      ],
      const SizedBox(height: 12),
      FFButton(
        key: const Key('pcc-enquiry-send'),
        label: pcc(context, 'help.send'),
        loading: _busy,
        onPressed: _busy || _msg.text.trim().length < 10 ? null : _send,
      ),
    ],
  );
}

class EnquiryThread extends StatefulWidget {
  const EnquiryThread({super.key, required this.repo, required this.id});
  final PartnerCentreRepository repo;
  final String id;

  @override
  State<EnquiryThread> createState() => _EnquiryThreadState();
}

class _EnquiryThreadState extends State<EnquiryThread> {
  late Future<Map<String, dynamic>> _f = widget.repo.enquiry(widget.id);
  final _reply = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repo.replyEnquiry(widget.id, _reply.text.trim());
      _reply.clear();
      if (mounted) setState(() => _f = widget.repo.enquiry(widget.id));
    } catch (e) {
      if (mounted) setState(() => _error = refusal(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _f,
    builder: (context, snap) {
      if (snap.hasError) {
        return FFAlert(
          tone: FFAlertTone.error,
          message: refusal(context, snap.error!),
        );
      }
      if (!snap.hasData) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: FFSpinner()),
        );
      }
      final e = asMap(snap.data!['enquiry']);
      final closed = e['status'] == 'closed';
      return Column(
        key: const Key('pcc-enquiry-thread'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SmallText(
            '${pcc(context, 'help.cat.${e['category']}')} · ${pcc(context, 'help.status.${e['status']}')}',
          ),
          const SizedBox(height: 8),
          for (final m in asList(e['messages']))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FFCard(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        // Never a staff name: FitFlex answers as FitFlex.
                        pcc(
                          context,
                          m['author'] == 'fitflex'
                              ? 'help.fitflex'
                              : 'help.you',
                        ),
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      Text('${m['body']}'),
                      SmallText(day(context, m['createdAt'])),
                    ],
                  ),
                ),
              ),
            ),
          if (!closed) ...[
            FFTextField(
              controller: _reply,
              label: pcc(context, 'help.reply'),
              maxLines: 3,
              onChanged: (_) => setState(() {}),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              FFAlert(tone: FFAlertTone.error, message: _error!),
            ],
            const SizedBox(height: 8),
            FFButton(
              label: pcc(context, 'help.send'),
              loading: _busy,
              onPressed: _busy || _reply.text.trim().length < 2 ? null : _send,
            ),
          ],
        ],
      );
    },
  );
}

class _Notices extends StatelessWidget {
  const _Notices({required this.list});
  final List<Map<String, dynamic>> list;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FFSectionTitle(pcc(context, 'notice.title')),
      SmallText(pcc(context, 'notice.deliveryOff')),
      if (list.isEmpty) SmallText(pcc(context, 'none')),
      for (final n in list)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            '${day(context, n['createdAt'])} · '
            '${pccHas(context, 'notice.${n['template']}') ? pcc(context, 'notice.${n['template']}') : n['template']}',
          ),
        ),
    ],
  );
}

class _Terms extends StatelessWidget {
  const _Terms({required this.terms});
  final Map<String, dynamic> terms;

  @override
  Widget build(BuildContext context) {
    final policy = terms['policy'] == null ? null : asMap(terms['policy']);
    final lines = <String>[
      if (policy != null) ...[
        pcc(context, 'terms.trial', {'days': policy['trialDays']}),
        pcc(context, 'terms.due', {'days': policy['invoiceDueDays']}),
        pcc(context, 'terms.grace', {'days': policy['graceDays']}),
      ],
      pcc(context, 'terms.noProration'),
      pcc(context, 'terms.downgrade'),
      pcc(context, 'terms.upgrade'),
      pcc(context, 'terms.credit'),
      pcc(context, 'terms.verify'),
      pcc(context, 'terms.disputes'),
      pcc(context, 'terms.documents'),
    ];
    return Column(
      key: const Key('pcc-terms'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FFSectionTitle(pcc(context, 'terms.title')),
        FFAlert(
          tone: FFAlertTone.warning,
          message: pcc(context, 'terms.draft'),
        ),
        for (final l in lines)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text('• $l')),
      ],
    );
  }
}
