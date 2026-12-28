import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app_scope.dart';
import '../../../shared/api_client.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_campaigns.dart';
import 'campaign_status_section.dart';
import 'campaign_widgets.dart';

const _live = ['scheduled', 'active', 'paused'];
const _cardOrder = [
  'activeEnrolments',
  'zeroProgress',
  'welcomeCreditOnly',
  'partialProgress',
  'nearTarget',
  'completedAwaitingIssue',
  'issuedOutstanding',
  'underReview',
  'redeemed',
  'openCases',
  'openCorrections',
];
const _cardAlways = [
  'activeEnrolments',
  'zeroProgress',
  'issuedOutstanding',
  'underReview',
];

typedef CampaignRun =
    Future<bool> Function(
      Future<void> Function() work,
      String doneKey, {
      Map<String, Object?> vars,
    });

/// M7-5D: running a campaign from the phone. Every figure, refusal and
/// consequence comes from the server's previews; this screen only chooses
/// words. The server checks role, version and state again on every action.
class CampaignOperations extends StatefulWidget {
  const CampaignOperations({
    super.key,
    required this.gymId,
    required this.campaign,
    required this.caps,
    required this.settings,
    required this.run,
    required this.reload,
  });
  final String gymId;
  final Json campaign;
  final CampaignCaps caps;
  final Json settings;
  final CampaignRun run;
  final Future<void> Function() reload;

  @override
  State<CampaignOperations> createState() => _OpsState();
}

class _OpsState extends State<CampaignOperations> {
  // stock
  final _next = TextEditingController();
  Json? _stockPreview;
  String? _level;
  bool _levelKnown = false;
  // pause
  String _pauseCat = '';
  final _pauseReason = TextEditingController();
  // closure
  Json? _closePreview;
  String _closeCat = '';
  final _closeReason = TextEditingController();
  bool _closeSure = false;
  final _closeKey = GlobalKey();
  // cancel
  Json? _cancelPreview;
  final _cancelReason = TextEditingController();
  bool _cancelSure = false;

  String? _busy;
  final _msg = <String, ({String text, FFAlertTone tone})>{};
  int _seenVersion = -1;

  Json get c => widget.campaign;
  String get _id => '${c['id']}';
  int get _version => jint(c['version']);
  ApiClient get _api => AppScope.of(context).api;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadLevel();
  }

  @override
  void didUpdateWidget(CampaignOperations old) {
    super.didUpdateWidget(old);
    _loadLevel();
  }

  /// D-R95: the warning level is the server's (overview), never worked out
  /// here. Until it answers, no warning is shown.
  Future<void> _loadLevel() async {
    if (_seenVersion == _version) return;
    _seenVersion = _version;
    try {
      final o = await _api.campaignOverview(widget.gymId);
      final row = jlist(
        o['campaigns'],
      ).where((r) => '${r['id']}' == _id).firstOrNull;
      if (mounted) {
        setState(() {
          _level = row?['inventoryWarning'] as String?;
          _levelKnown = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _level = null;
          _levelKnown = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _next.dispose();
    _pauseReason.dispose();
    _closeReason.dispose();
    _cancelReason.dispose();
    super.dispose();
  }

  void _say(
    String panel,
    String text, [
    FFAlertTone tone = FFAlertTone.error,
  ]) => setState(() => _msg[panel] = (text: text, tone: tone));

  /// Reads a preview; a failure is said in words inside the panel.
  Future<Json?> _read(
    String panel,
    String busy,
    Future<Json> Function() get,
  ) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final locale = FFLocaleScope.of(context);
    setState(() {
      _busy = busy;
      _msg.remove(panel);
    });
    try {
      return await get();
    } catch (e) {
      if (campaignAreaClosed(e)) {
        await widget.reload();
      } else if (mounted) {
        _say(panel, campaignErrorMessage(locale, e));
      }
      return null;
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _act(
    String busy,
    Future<void> Function() work,
    String done, {
    Map<String, Object?> vars = const {},
  }) async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = busy;
      _msg.clear();
    });
    final ok = await widget.run(work, done, vars: vars);
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (ok) {
        _stockPreview = null;
        _next.clear();
        _pauseCat = '';
        _pauseReason.clear();
        _closePreview = null;
        _closeSure = false;
        _cancelPreview = null;
        _cancelSure = false;
      } else {
        // a refusal: nothing stays confirmed against figures that may be old
        _closeSure = false;
        _cancelSure = false;
      }
    });
  }

  Widget _banner(String panel) {
    final m = _msg[panel];
    if (m == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
      child: FFAlert(
        key: Key('pc-o-$panel-msg'),
        message: m.text,
        tone: m.tone,
      ),
    );
  }

  Widget _gap([double h = FFTokens.spacingSm]) => SizedBox(height: h);

  Widget _check(
    String key,
    bool value,
    String label,
    ValueChanged<bool> onChanged,
  ) => CheckboxListTile(
    key: Key(key),
    value: value,
    onChanged: _busy != null ? null : (v) => onChanged(v ?? false),
    title: Text(label, style: Theme.of(context).textTheme.bodyMedium),
    controlAffinity: ListTileControlAffinity.leading,
    contentPadding: EdgeInsets.zero,
    dense: true,
  );

  Widget _reasonField(
    String key,
    TextEditingController ctl,
    String label, {
    String? hint,
  }) => FFTextField(
    key: Key(key),
    controller: ctl,
    label: '$label *',
    helperText: hint,
    maxLength: 500,
    minLines: 2,
    maxLines: 4,
    textCapitalization: TextCapitalization.sentences,
    onChanged: (_) => setState(() {}),
  );

  Widget _select(
    String key,
    String label,
    String value,
    List<String> options,
    String prefix,
    ValueChanged<String> onChanged,
  ) => FFDropdownField<String>(
    key: Key(key),
    label: '$label *',
    value: value,
    isExpanded: true,
    items: [
      DropdownMenuItem(
        value: '',
        child: Text(context.tr('pc.o.choose'), overflow: TextOverflow.ellipsis),
      ),
      for (final k in options)
        DropdownMenuItem(
          value: k,
          child: Text(context.tr('$prefix$k'), overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (v) => setState(() => onChanged(v ?? '')),
  );

  // ---- stock ---------------------------------------------------------------

  List<Widget> _stockActions(BuildContext context) {
    final status = '${c['status']}';
    if (!_live.contains(status)) return const [];
    final theme = Theme.of(context);
    if (c['enrolmentClosed'] == true) {
      return [
        _gap(),
        Text(context.tr('pc.o.add.closed'), key: const Key('pc-o-add-closed')),
      ];
    }
    if (!widget.caps.can('campaign.inventory')) {
      return [
        _gap(),
        Text(
          context.tr('pc.o.add.ownerOnly'),
          key: const Key('pc-o-add-owner'),
          style: theme.textTheme.bodySmall,
        ),
      ];
    }
    final pv = _stockPreview;
    String money(Object? n) => n is num ? formatTzs(n) : '—';
    return [
      const Divider(height: FFTokens.spacingLg * 2),
      Text(context.tr('pc.o.add.title'), style: theme.textTheme.titleSmall),
      _gap(),
      _banner('inv'),
      FFTextField(
        key: const Key('pc-o-add-input'),
        controller: _next,
        label: context.tr('pc.o.add.new'),
        helperText: fill(context.tr('pc.o.add.hint'), {
          'total': jint(c['inventoryTotal']),
        }),
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(7),
        ],
        onChanged: (_) => setState(() => _stockPreview = null),
      ),
      _gap(),
      FFButton(
        key: const Key('pc-o-add-check'),
        label: context.tr('pc.o.add.check'),
        variant: FFButtonVariant.secondary,
        fullWidth: true,
        loading: _busy == 'stock-check',
        onPressed: _busy != null || _next.text.isEmpty
            ? null
            : () async {
                final p = await _read(
                  'inv',
                  'stock-check',
                  () => _api.campaignPreview(
                    widget.gymId,
                    _id,
                    'inventory-preview?inventoryTotal=${int.parse(_next.text)}',
                  ),
                );
                if (mounted && p != null) setState(() => _stockPreview = p);
              },
      ),
      if (pv != null) ...[
        _gap(),
        Semantics(
          container: true,
          liveRegion: true,
          child: Column(
            key: Key(
              'pc-o-add-preview-${pv['allowed'] == true ? 'yes' : 'no'}',
            ),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CampaignFact(
                context.tr('pc.o.add.existing'),
                '${jint(pv['existingInventory'])}',
              ),
              CampaignFact(
                context.tr('pc.o.add.additional'),
                '${jint(pv['additional'])}',
              ),
              CampaignFact(
                context.tr('pc.o.add.revised'),
                '${jint(pv['revisedInventory'])}',
              ),
              CampaignFact(
                context.tr('pc.o.add.cost'),
                money(pv['incrementalMaxCostTzs']),
                valueKey: const Key('pc-o-add-cost'),
              ),
              CampaignFact(
                context.tr('pc.o.add.revisedCost'),
                money(pv['revisedMaxCostTzs']),
              ),
              Text(
                context.tr('pc.l.costNote'),
                style: theme.textTheme.bodySmall,
              ),
              _gap(),
              if (pv['allowed'] == true)
                FFButton(
                  key: const Key('pc-o-add-go'),
                  label: context.tr('pc.o.add.go'),
                  fullWidth: true,
                  loading: _busy == 'stock',
                  onPressed: _busy != null
                      ? null
                      : () {
                          final total = jint(pv['revisedInventory']);
                          _act(
                            'stock',
                            () => _api.campaignAct(
                              widget.gymId,
                              _id,
                              'inventory',
                              {'version': _version, 'inventoryTotal': total},
                            ),
                            'pc.o.add.done',
                            vars: {'total': total},
                          );
                        },
                )
              else
                FFAlert(
                  key: const Key('pc-o-add-refusal'),
                  tone: FFAlertTone.warning,
                  message: campaignWord(
                    context,
                    'pc.o.add.r',
                    pv['refusal'],
                    fallback: 'pc.e.generic',
                  ),
                ),
            ],
          ),
        ),
      ],
    ];
  }

  // ---- pause / resume --------------------------------------------------------

  Widget? _pause(BuildContext context) {
    final status = '${c['status']}';
    final caps = widget.caps;
    if (status == 'paused') {
      final fitflex = c['holdBy'] == 'admin' || c['holdBy'] == 'system';
      if (!fitflex && !caps.can('campaign.resume')) return null;
      return CampaignSection(
        key: const Key('pc-o-pause'),
        title: context.tr('pc.o.pause.title'),
        children: [
          if (fitflex)
            Text(
              context.tr('pc.o.resume.fitflex'),
              key: const Key('pc-o-resume-fitflex'),
            )
          else
            FFButton(
              key: const Key('pc-o-resume'),
              label: context.tr('pc.o.resume.go'),
              fullWidth: true,
              loading: _busy == 'resume',
              onPressed: _busy != null
                  ? null
                  : () => _act(
                      'resume',
                      () => _api.campaignAct(widget.gymId, _id, 'resume', {
                        'version': _version,
                      }),
                      'pc.o.resume.done',
                    ),
            ),
        ],
      );
    }
    if (status != 'active' || !caps.can('campaign.pause')) return null;
    final reason = _pauseReason.text.trim();
    final ready =
        _pauseCat.isNotEmpty && reason.length >= 3 && reason.length <= 500;
    return CampaignSection(
      key: const Key('pc-o-pause'),
      title: context.tr('pc.o.pause.title'),
      children: [
        Text(context.tr('pc.o.pause.body')),
        _gap(),
        _select(
          'pc-o-pause-cat',
          context.tr('pc.o.pause.category'),
          _pauseCat,
          jstrings(widget.settings['pauseReasonCategories']),
          'pc.l.pc.',
          (v) => _pauseCat = v,
        ),
        _gap(),
        _reasonField(
          'pc-o-pause-reason',
          _pauseReason,
          context.tr('pc.o.pause.reason'),
          hint: context.tr('pc.o.pause.reason.hint'),
        ),
        if (!caps.isOwner) ...[
          _gap(FFTokens.spacingXs),
          Text(
            context.tr('pc.o.pause.manager'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        _gap(),
        FFButton(
          key: const Key('pc-o-pause-go'),
          label: context.tr('pc.o.pause.go'),
          variant: FFButtonVariant.secondary,
          fullWidth: true,
          loading: _busy == 'pause',
          onPressed: _busy != null || !ready
              ? null
              : () => _act(
                  'pause',
                  () => _api.campaignAct(widget.gymId, _id, 'pause', {
                    'version': _version,
                    'reasonCategory': _pauseCat,
                    'reason': reason,
                  }),
                  'pc.o.pause.done',
                ),
        ),
      ],
    );
  }

  // ---- closing enrolment -------------------------------------------------------

  Future<void> _openClosure({bool scroll = false}) async {
    final p = await _read(
      'close',
      'close-open',
      () => _api.campaignPreview(widget.gymId, _id, 'closure-preview'),
    );
    if (!mounted || p == null) return;
    setState(() => _closePreview = p);
    if (scroll) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _closeKey.currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx);
      });
    }
  }

  Future<void> _close(Json pv) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final locale = FFLocaleScope.of(context);
    final lang = context.lang;
    final cat = _closeCat;
    setState(() {
      _busy = 'close';
      _msg.clear();
    });
    try {
      await _api.campaignAct(widget.gymId, _id, 'close-enrolment', {
        'version': _version,
        'previewCommitted': jint(pv['committed']),
        'confirm': true,
        'reasonCategory': cat,
        'reason': _closeReason.text.trim(),
        if (jstrings(pv['pauseRecommendedFor']).contains(cat))
          'pauseConsidered': true,
      });
      // The panel disappears with the action; the detail screen keeps the
      // confirmation, at the top.
      await widget.run(
        () async {},
        'pc.o.close.done',
        vars: {'date': _lastDay(pv['earningEndsAt'], lang)},
      );
      if (mounted) {
        setState(() {
          _closePreview = null;
          _closeSure = false;
          _closeReason.clear();
          _closeCat = '';
        });
      }
    } catch (e) {
      if (!mounted) return;
      if (campaignAreaClosed(e)) {
        await widget.reload();
        return;
      }
      final code = e is ApiException ? e.code : null;
      final stale = code == 'preview_stale' || code == 'version_conflict';
      // D-R107: a stale picture is never closed on. Fresh figures first, then
      // say why, and ask for the confirmation again.
      if (stale) {
        setState(() => _closeSure = false);
        await widget.reload();
        if (!mounted) return;
        try {
          final fresh = await _api.campaignPreview(
            widget.gymId,
            _id,
            'closure-preview',
          );
          if (mounted) setState(() => _closePreview = fresh);
        } catch (_) {
          if (mounted) setState(() => _closePreview = null);
        }
      }
      if (mounted) {
        _say(
          'close',
          stale
              ? locale.t('pc.o.close.stale')
              : campaignErrorMessage(locale, e),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  String _lastDay(Object? iso, String lang) {
    final d = jdate(iso);
    return d == null ? '—' : campaignDay(lastDayOf(d), lang);
  }

  Widget _closure(BuildContext context) {
    final pv = _closePreview;
    final theme = Theme.of(context);
    final lang = context.lang;
    final isOwner = widget.caps.can('campaign.close_enrolment');
    final cards = jmap(pv?['cards']);
    final otherMin = pv == null
        ? 20
        : (pv['otherExplanationMin'] is num
              ? jint(pv['otherExplanationMin'])
              : 20);
    final min = _closeCat == 'other' ? otherMin : 3;
    final ready =
        pv != null &&
        pv['canClose'] == true &&
        _closeCat.isNotEmpty &&
        _closeReason.text.trim().length >= min &&
        _closeSure;
    return CampaignSection(
      key: _closeKey,
      title: context.tr('pc.o.close.title'),
      children: [
        KeyedSubtree(
          key: const Key('pc-o-close'),
          child: Text(context.tr('pc.o.close.lead')),
        ),
        _gap(),
        _banner('close'),
        if (pv == null)
          FFButton(
            key: const Key('pc-o-close-open'),
            label: context.tr('pc.o.close.open'),
            variant: FFButtonVariant.secondary,
            fullWidth: true,
            loading: _busy == 'close-open',
            onPressed: _busy != null ? null : _openClosure,
          )
        else ...[
          KeyedSubtree(
            key: Key(
              'pc-o-close-preview-${pv['canClose'] == true ? 'yes' : 'no'}',
            ),
            child: Text(
              fill(context.tr('pc.o.close.asOf'), {
                'time': campaignStamp(pv['asOf'], lang),
              }),
              style: theme.textTheme.bodySmall,
            ),
          ),
          if (pv['refusal'] != null) ...[
            _gap(),
            FFAlert(
              key: const Key('pc-o-close-refusal'),
              tone: FFAlertTone.warning,
              message: campaignWord(
                context,
                'pc.o.close.refusal',
                pv['refusal'],
                fallback: 'pc.e.generic',
              ),
            ),
          ],
          _gap(),
          Text(
            fill(context.tr('pc.o.close.deadline'), {
              'date': _lastDay(pv['earningEndsAt'], lang),
            }),
            key: const Key('pc-o-close-deadline'),
            style: theme.textTheme.titleSmall,
          ),
          _gap(),
          Text(
            context.tr('pc.o.close.cards'),
            style: theme.textTheme.titleSmall,
          ),
          for (final k in _cardOrder)
            if (_cardAlways.contains(k) || jint(cards[k]) > 0)
              CampaignFact(
                context.tr('pc.o.c.$k'),
                '${jint(cards[k])}',
                valueKey: Key('pc-o-card-$k'),
              ),
          if (pv['estimatedOutstandingCostTzs'] is num)
            CampaignFact(
              context.tr('pc.o.close.cost'),
              formatTzs(pv['estimatedOutstandingCostTzs'] as num),
            ),
          _gap(),
          Text(
            context.tr('pc.o.close.what'),
            style: theme.textTheme.titleSmall,
          ),
          for (final e in jstrings(pv['effects']))
            if (campaignHasWord(context, 'pc.o.fx', e))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '• ${context.tr('pc.o.fx.$e')}',
                  key: Key('pc-o-close-fx-$e'),
                ),
              ),
          _gap(),
          FFAlert(
            key: const Key('pc-o-close-vs'),
            message:
                '${context.tr('pc.o.close.vs')}\n${context.tr('pc.o.close.vs.body')}',
          ),
          _gap(),
          if (!isOwner)
            FFAlert(
              key: const Key('pc-o-close-owner'),
              message: context.tr('pc.o.close.ownerOnly'),
            )
          else if (pv['canClose'] == true) ...[
            _select(
              'pc-o-close-cat',
              context.tr('pc.o.close.category'),
              _closeCat,
              jstrings(pv['reasonCategories']),
              'pc.o.cc.',
              (v) => _closeCat = v,
            ),
            if (jstrings(pv['pauseRecommendedFor']).contains(_closeCat)) ...[
              _gap(),
              FFAlert(
                key: const Key('pc-o-close-pausefirst'),
                tone: FFAlertTone.warning,
                message: context.tr('pc.o.close.pauseFirst'),
              ),
            ],
            _gap(),
            _reasonField(
              'pc-o-close-reason',
              _closeReason,
              context.tr('pc.o.close.reason'),
              hint: _closeCat == 'other'
                  ? fill(context.tr('pc.o.close.reason.other'), {
                      'min': otherMin,
                    })
                  : null,
            ),
            _check(
              'pc-o-close-sure',
              _closeSure,
              context.tr('pc.o.close.confirm'),
              (v) => setState(() => _closeSure = v),
            ),
            _gap(),
            FFButton(
              key: const Key('pc-o-close-go'),
              label: context.tr('pc.o.close.go'),
              variant: FFButtonVariant.destructive,
              fullWidth: true,
              loading: _busy == 'close',
              onPressed: _busy != null || !ready ? null : () => _close(pv),
            ),
            _gap(FFTokens.spacingXs),
          ],
          FFButton(
            key: const Key('pc-o-close-back'),
            label: context.tr('pc.o.cancelAction'),
            variant: FFButtonVariant.secondary,
            fullWidth: true,
            onPressed: _busy != null
                ? null
                : () => setState(() {
                    _closePreview = null;
                    _closeSure = false;
                  }),
          ),
        ],
      ],
    );
  }

  // ---- cancel --------------------------------------------------------------------

  Widget _cancel(BuildContext context) {
    final pv = _cancelPreview;
    final status = '${c['status']}';
    return CampaignSection(
      key: const Key('pc-o-cancel'),
      title: context.tr('pc.o.cancel.title'),
      children: [
        Text(context.tr('pc.o.cancel.lead')),
        _gap(),
        _banner('cancel'),
        if (pv == null)
          FFButton(
            key: const Key('pc-o-cancel-open'),
            label: context.tr('pc.o.cancel.open'),
            variant: FFButtonVariant.secondary,
            fullWidth: true,
            loading: _busy == 'cancel-open',
            onPressed: _busy != null
                ? null
                : () async {
                    final p = await _read(
                      'cancel',
                      'cancel-open',
                      () => _api.campaignPreview(
                        widget.gymId,
                        _id,
                        'cancel-preview',
                      ),
                    );
                    if (mounted && p != null) {
                      setState(() => _cancelPreview = p);
                    }
                  },
          )
        else ...[
          KeyedSubtree(
            key: Key('pc-o-cancel-preview-${pv['outcome']}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final e in jstrings(pv['effects']))
                  if (campaignHasWord(context, 'pc.o.fx', e))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('• ${context.tr('pc.o.fx.$e')}'),
                    ),
              ],
            ),
          ),
          if (pv['outcome'] == 'use_close_enrolment' &&
              pv['alternative'] == 'close_enrolment' &&
              ['active', 'paused'].contains(status)) ...[
            _gap(),
            FFButton(
              key: const Key('pc-o-cancel-useclose'),
              label: context.tr('pc.o.cancel.useClose'),
              variant: FFButtonVariant.secondary,
              fullWidth: true,
              onPressed: _busy != null
                  ? null
                  : () {
                      setState(() => _cancelPreview = null);
                      _openClosure(scroll: true);
                    },
            ),
          ],
          if (pv['canCancel'] == true) ...[
            _gap(),
            _reasonField(
              'pc-o-cancel-reason',
              _cancelReason,
              context.tr('pc.o.cancel.reason'),
            ),
            _check(
              'pc-o-cancel-sure',
              _cancelSure,
              context.tr('pc.o.cancel.confirm'),
              (v) => setState(() => _cancelSure = v),
            ),
            _gap(),
            FFButton(
              key: const Key('pc-o-cancel-go'),
              label: context.tr('pc.o.cancel.go'),
              variant: FFButtonVariant.destructive,
              fullWidth: true,
              loading: _busy == 'cancel',
              onPressed:
                  _busy != null ||
                      !_cancelSure ||
                      _cancelReason.text.trim().length < 3
                  ? null
                  : () => _act(
                      'cancel',
                      () => _api.campaignAct(widget.gymId, _id, 'cancel', {
                        'version': _version,
                        'reason': _cancelReason.text.trim(),
                        'previewCommitted': jint(pv['committed']),
                      }),
                      'pc.o.cancel.done',
                    ),
            ),
          ],
          _gap(FFTokens.spacingXs),
          FFButton(
            key: const Key('pc-o-cancel-keep'),
            label: context.tr('pc.o.cancel.keep'),
            variant: FFButtonVariant.secondary,
            fullWidth: true,
            onPressed: _busy != null
                ? null
                : () => setState(() {
                    _cancelPreview = null;
                    _cancelSure = false;
                  }),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = '${c['status']}';
    final ended = kCampaignEnded.contains(status) || c['terminated'] == true;
    final pause = ended ? null : _pause(context);
    return Column(
      key: const Key('pc-ops'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ended) ...[
          FFAlert(
            key: const Key('pc-o-readonly'),
            message: context.tr('pc.o.ended.readOnly'),
          ),
          _gap(FFTokens.spacingMd),
        ],
        CampaignStockSection(
          c,
          level: (known: _levelKnown, level: _level),
          footer: ended ? const [] : _stockActions(context),
        ),
        ?pause,
        if (!ended &&
            ['active', 'paused'].contains(status) &&
            c['enrolmentClosed'] != true)
          _closure(context),
        if (!ended &&
            _live.contains(status) &&
            widget.caps.can('campaign.cancel'))
          _cancel(context),
      ],
    );
  }
}
