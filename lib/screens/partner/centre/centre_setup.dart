// Billing details (partner monetisation P6.1 §6). The account owner sends business billing details for FitFlex finance to
// review: legal name, optional TIN/VRN, address and region, and optionally one of the tax configurations FitFlex has
// approved. Nothing is inferred from location. Sending, or not, never changes what the account can do today.
import 'package:flutter/material.dart';

import '../../../shared/components/components.dart';
import 'centre_common.dart';
import 'partner_centre_repository.dart';

FFBadgeTone _tone(String s) => switch (s) {
  'approved' => FFBadgeTone.success,
  'correction_required' => FFBadgeTone.warning,
  'pending_review' => FFBadgeTone.info,
  _ => FFBadgeTone.gray,
};

class BillingSetupCard extends StatefulWidget {
  const BillingSetupCard({
    super.key,
    required this.repo,
    required this.onChanged,
  });
  final PartnerCentreRepository repo;
  final Future<void> Function() onChanged;

  @override
  State<BillingSetupCard> createState() => _BillingSetupCardState();
}

class _BillingSetupCardState extends State<BillingSetupCard> {
  int _key = 0;
  bool _editing = false;

  @override
  Widget build(BuildContext context) => CentreLoad(
    key: ValueKey('setup-$_key'),
    load: widget.repo.billingSetup,
    builder: (context, v, _) {
      final state = '${v['state'] ?? 'not_started'}';
      final c = v['current'] is Map ? asMap(v['current']) : null;
      final canSubmit = v['canSubmit'] == true;
      final showForm =
          canSubmit &&
          (state == 'not_started' ||
              state == 'correction_required' ||
              _editing);
      return Column(
        key: const Key('pcc-setup'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FFSectionTitle(pcc(context, 'setup.title')),
          SmallText(pcc(context, 'setup.intro')),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FFBadge(
                key: const Key('pcc-setup-state'),
                label: pcc(context, 'setup.state.$state'),
                tone: _tone(state),
              ),
              if (c != null)
                SmallText(
                  '${pcc(context, 'setup.reference')} ${c['reference']} · ${day(context, c['submittedAt'])}',
                ),
            ],
          ),
          if (state == 'correction_required' &&
              c?['correctionReason'] != null) ...[
            const SizedBox(height: 6),
            FFAlert(
              key: const Key('pcc-setup-correction'),
              tone: FFAlertTone.warning,
              message:
                  '${pcc(context, 'setup.correction')}: ${c!['correctionReason']}',
            ),
          ],
          const SizedBox(height: 6),
          SmallText(
            pcc(
              context,
              v['taxConfigured'] == true
                  ? 'setup.taxConfigured'
                  : 'setup.taxNotConfigured',
            ),
          ),
          if (c != null && !showForm) ...[
            const SizedBox(height: 6),
            SmallText('${pcc(context, 'setup.legalName')}: ${c['legalName']}'),
            if (c['tin'] != null)
              SmallText('${pcc(context, 'setup.tin')}: ${c['tin']}'),
            SmallText(
              '${pcc(context, 'setup.address')}: ${c['addressLine']}, ${c['region']}',
            ),
            SmallText(
              '${pcc(context, 'setup.jurisdiction')}: ${c['requestedJurisdiction'] ?? pcc(context, 'setup.notSure')}',
            ),
          ],
          if (showForm)
            _SetupForm(
              repo: widget.repo,
              current: c,
              state: state,
              jurisdictions: [
                for (final j in (v['jurisdictions'] as List? ?? const [])) '$j',
              ],
              onSent: () async {
                setState(() {
                  _editing = false;
                  _key++;
                });
                await widget.onChanged();
              },
            ),
          if (!showForm && canSubmit && state == 'approved')
            FFButton(
              key: const Key('pcc-setup-edit'),
              label: pcc(context, 'setup.edit'),
              size: FFButtonSize.sm,
              variant: FFButtonVariant.ghost,
              onPressed: () => setState(() => _editing = true),
            ),
        ],
      );
    },
  );
}

class _SetupForm extends StatefulWidget {
  const _SetupForm({
    required this.repo,
    required this.current,
    required this.state,
    required this.jurisdictions,
    required this.onSent,
  });
  final PartnerCentreRepository repo;
  final Map<String, dynamic>? current;
  final String state;
  final List<String> jurisdictions;
  final Future<void> Function() onSent;

  @override
  State<_SetupForm> createState() => _SetupFormState();
}

class _SetupFormState extends State<_SetupForm> {
  late final _legal = TextEditingController(
    text: '${widget.current?['legalName'] ?? ''}',
  );
  late final _trading = TextEditingController(
    text: '${widget.current?['tradingName'] ?? ''}',
  );
  late final _tin = TextEditingController(
    text: '${widget.current?['tin'] ?? ''}',
  );
  late final _vrn = TextEditingController(
    text: '${widget.current?['vrn'] ?? ''}',
  );
  late final _address = TextEditingController(
    text: '${widget.current?['addressLine'] ?? ''}',
  );
  late final _region = TextEditingController(
    text: '${widget.current?['region'] ?? ''}',
  );
  late String _jurisdiction =
      '${widget.current?['requestedJurisdiction'] ?? ''}';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // The send button follows the required fields as they are typed.
    for (final c in [_legal, _address, _region]) {
      c.addListener(_changed);
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final c in [_legal, _trading, _tin, _vrn, _address, _region]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _ready =>
      _legal.text.trim().length >= 2 &&
      _address.text.trim().length >= 3 &&
      _region.text.trim().length >= 2;

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    String? opt(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    try {
      await widget.repo.submitBillingSetup({
        'legalName': _legal.text.trim(),
        'tradingName': ?opt(_trading),
        'tin': ?opt(_tin),
        'vrn': ?opt(_vrn),
        'addressLine': _address.text.trim(),
        'region': _region.text.trim(),
        if (_jurisdiction.isNotEmpty) 'requestedJurisdiction': _jurisdiction,
      });
      if (!mounted) return;
      await widget.onSent();
    } catch (e) {
      if (mounted) setState(() => _error = refusal(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    key: const Key('pcc-setup-form'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 8),
      FFTextField(
        key: const Key('pcc-setup-legal'),
        controller: _legal,
        label: pcc(context, 'setup.legalName'),
        maxLength: 200,
        onChanged: (_) => setState(() {}),
      ),
      FFTextField(
        controller: _trading,
        label: pcc(context, 'setup.tradingName'),
        maxLength: 200,
      ),
      FFTextField(
        key: const Key('pcc-setup-tin'),
        controller: _tin,
        label: pcc(context, 'setup.tin'),
        keyboardType: TextInputType.number,
        maxLength: 11,
      ),
      FFTextField(
        controller: _vrn,
        label: pcc(context, 'setup.vrn'),
        maxLength: 20,
      ),
      FFTextField(
        key: const Key('pcc-setup-address'),
        controller: _address,
        label: pcc(context, 'setup.address'),
        maxLength: 300,
        onChanged: (_) => setState(() {}),
      ),
      FFTextField(
        key: const Key('pcc-setup-region'),
        controller: _region,
        label: pcc(context, 'setup.region'),
        maxLength: 80,
        onChanged: (_) => setState(() {}),
      ),
      FFDropdownField<String>(
        key: const Key('pcc-setup-jurisdiction'),
        value: _jurisdiction,
        label: pcc(context, 'setup.jurisdiction'),
        isExpanded: true,
        items: [
          DropdownMenuItem(
            value: '',
            child: Text(pcc(context, 'setup.notSure')),
          ),
          for (final j in widget.jurisdictions)
            DropdownMenuItem(value: j, child: Text(j)),
        ],
        onChanged: (v) => setState(() => _jurisdiction = v ?? ''),
      ),
      SmallText(pcc(context, 'setup.jurisdictionHelp')),
      if (_error != null) ...[
        const SizedBox(height: 6),
        FFAlert(tone: FFAlertTone.error, message: _error!),
      ],
      const SizedBox(height: 8),
      FFButton(
        key: const Key('pcc-setup-send'),
        label: pcc(
          context,
          widget.state == 'correction_required' ? 'setup.resend' : 'setup.send',
        ),
        loading: _busy,
        onPressed: _ready && !_busy ? _send : null,
      ),
    ],
  );
}
