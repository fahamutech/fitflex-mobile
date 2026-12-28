import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/api_client.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_campaigns.dart';
import 'campaign_member_preview.dart';
import 'campaign_widgets.dart';

const _steps = ['start', 'basics', 'who', 'reward', 'dates', 'preview'];

/// M7-5B: the step-by-step campaign wizard. One subject per step, sensible
/// defaults within the server's limits. Every save goes to the server with the
/// version it was based on; the server's validation is the authority. Unsaved
/// work is kept on this phone, so an interruption, a lost connection or
/// closing the app does not lose it.
class PartnerCampaignBuilderPage extends StatefulWidget {
  const PartnerCampaignBuilderPage({
    super.key,
    required this.gymId,
    this.campaignId,
    this.now,
    this.focusField,
  });
  final String gymId;

  /// D-R129: the field a required change names ('campaign' for a change
  /// about the whole campaign). The builder opens its step and repeats what
  /// FitFlex asked there.
  final String? focusField;

  /// Null for a new campaign.
  final String? campaignId;
  final DateTime? now;

  @override
  State<PartnerCampaignBuilderPage> createState() => _State();
}

class _State extends State<PartnerCampaignBuilderPage>
    with WidgetsBindingObserver {
  Json? _settings;
  Json? _campaign;
  String? _id;
  CampaignForm? _form;
  CampaignForm? _server;
  int? _version;
  String _step = 'start';
  Map<String, String> _fields = const {};
  ({String text, FFAlertTone tone})? _msg;
  bool _conflict = false;
  bool _saving = false;
  DateTime? _savedAt;
  ({CampaignForm form, DateTime savedAt})? _recovery;
  String? _template;
  Object? _loadError;
  bool _notEditable = false;
  bool _revising = false;
  bool _passMore = false;
  int _percent = 50;
  int _gen = 0;
  bool _started = false;
  Timer? _keep;
  late CampaignDraftStore _store;
  final _scroll = ScrollController();

  bool get _firstTerms =>
      _campaign == null || '${_campaign!['status']}' == 'draft';

  /// D-R129: what FitFlex asked for on the last rejected version, while it
  /// is newer than anything approved.
  List<({String? field, String message})> get _asked {
    final c = _campaign;
    if (c == null) return const [];
    final r = jlist(
      c['termsVersions'],
    ).reversed.where((t) => '${t['status']}' == 'rejected').firstOrNull;
    if (r == null ||
        jint(r['version']) <= jint(jmap(c['currentTerms'])['version'])) {
      return const [];
    }
    return campaignRejectionOf(r)?.changes ?? const [];
  }

  bool get _dirty =>
      _form != null && (_server == null || !_form!.same(_server!));

  @override
  void initState() {
    super.initState();
    _id = widget.campaignId;
    if (_id != null) {
      _step = widget.focusField == null
          ? 'basics'
          : campaignStepOfChange(widget.focusField);
    }
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _keep?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  /// Going to the background: keep the work now, not after the debounce.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _keepNow();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _store = CampaignDraftStore(
      '${AppScope.of(context).auth.user?['id'] ?? 'anon'}',
    );
    _load();
  }

  Future<void> _load() async {
    final api = AppScope.of(context).api;
    setState(() => _loadError = null);
    try {
      final settings = _settings ?? await api.campaignSettings(widget.gymId);
      final id = _id;
      if (id == null) {
        final form = CampaignForm.blank(settings, today: widget.now);
        final kept = await _store.read(widget.gymId, null);
        if (!mounted) return;
        setState(() {
          _settings = settings;
          _form = form;
          _recovery = kept == null || kept.form.same(form)
              ? null
              : (form: kept.form, savedAt: kept.savedAt);
          _gen++;
        });
        return;
      }
      final c = await api.campaignDetail(widget.gymId, id);
      final open = editableTerms(c);
      final canStart =
          open == null &&
          c['openTerms'] == null &&
          c['currentTerms'] != null &&
          kCampaignRevisable.contains('${c['status']}') &&
          c['enrolmentClosed'] != true &&
          c['terminated'] != true &&
          CampaignCaps(settings).can('campaign.manage');
      final terms = open ?? (canStart ? jmap(c['currentTerms']) : null);
      final form = terms == null ? null : CampaignForm.from(c, terms);
      final kept = form == null ? null : await _store.read(widget.gymId, id);
      if (kept != null && form != null && kept.form.same(form)) {
        await _store.clear(widget.gymId, id);
      }
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _campaign = c;
        _version = jint(c['version']);
        _revising = canStart;
        _notEditable = terms == null;
        _form = form;
        _server = form?.copy();
        _conflict = false;
        _recovery = kept == null || form == null || kept.form.same(form)
            ? null
            : (form: kept.form, savedAt: kept.savedAt);
        _gen++;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e);
    }
  }

  void _keepNow() {
    _keep?.cancel();
    final form = _form;
    if (form == null || !_dirty || _recovery != null) return;
    _store.write(widget.gymId, _id, form, _version);
  }

  void _changed(VoidCallback change) {
    setState(change);
    _keep?.cancel();
    _keep = Timer(const Duration(milliseconds: 400), _keepNow);
  }

  Future<String?> _save() async {
    final form = _form;
    final settings = _settings;
    if (form == null || settings == null || _saving) return null;
    final api = AppScope.of(context).api;
    final locale = FFLocaleScope.of(context);
    FocusManager.instance.primaryFocus?.unfocus();
    _keep?.cancel();
    setState(() {
      _saving = true;
      _msg = null;
      _fields = const {};
    });
    try {
      final body = form.body(settings, isNew: _firstTerms);
      final id = _id;
      final Json c;
      if (_revising && id != null) {
        c = jmap(
          (await api.campaignRevise(widget.gymId, id, {
            ...body,
            'version': _version,
          }))['campaign'],
        );
      } else if (id != null) {
        c = await api.campaignEdit(widget.gymId, id, {
          ...body,
          'version': _version,
        });
      } else {
        c = await api.campaignCreate(widget.gymId, body);
      }
      await _store.clear(widget.gymId, id);
      await _store.clear(widget.gymId, '${c['id']}');
      if (!mounted) return '${c['id']}';
      final open = editableTerms(c);
      final fresh = open == null ? form : CampaignForm.from(c, open);
      setState(() {
        _revising = false;
        _campaign = c;
        _id = '${c['id']}';
        _version = jint(c['version']);
        _server = fresh.copy();
        _form = fresh;
        _savedAt = DateTime.now().toUtc();
        _saving = false;
        _conflict = false;
        _msg = (text: locale.t('pc.b.saved'), tone: FFAlertTone.success);
      });
      return _id;
    } catch (e) {
      await _store.write(widget.gymId, _id, form, _version);
      if (!mounted) return null;
      final api5 = e is ApiException && e.status >= 500;
      final fields = e is ApiException && e.body is Map
          ? campaignFieldErrors((e.body as Map)['fields'])
          : const <String, String>{};
      final problem = e is ApiException && e.body is Map
          ? jlist((e.body as Map)['fields'])
          : const <Json>[];
      setState(() {
        _saving = false;
        _fields = fields;
        if (e is ApiException && e.code == 'version_conflict') _conflict = true;
        _msg = (
          text: e is! ApiException || api5
              ? locale.t('pc.err.save')
              : fields.isNotEmpty
              ? locale.t('pc.b.fixFields')
              : campaignErrorMessage(locale, e),
          tone: FFAlertTone.error,
        );
        if (problem.isNotEmpty) {
          _step = campaignStepOf('${problem.first['path']}');
        }
      });
      _toTop();
      return null;
    }
  }

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _go(String to) async {
    if (to == 'preview' && (_dirty || _id == null)) {
      if (await _save() == null) return;
    }
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _step = to);
    _toTop();
    SemanticsService.sendAnnouncement(
      View.of(context),
      fill(context.tr('pc.b.stepOf'), {
        'n': _steps.indexOf(to) + 1,
        'total': _steps.length,
        'name': context.tr('pc.s.$to'),
      }),
      Directionality.of(context),
    );
  }

  Future<void> _saveAndExit() async {
    if (_dirty || _id == null) {
      if (await _save() == null) return;
    }
    if (mounted) context.pop();
  }

  /// Leaving with unsaved changes: they are already kept on this phone; say so.
  Future<void> _leave() async {
    if (!_dirty || _recovery != null) {
      context.pop();
      return;
    }
    _keepNow();
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('pc-leave'),
        title: Text(ctx.tr('pcm.b.leave.title')),
        content: Text(ctx.tr('pcm.b.leave.body')),
        actions: [
          TextButton(
            key: const Key('pc-leave-go'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(ctx.tr('pcm.b.leave.go')),
          ),
          FilledButton(
            key: const Key('pc-leave-stay'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ctx.tr('pcm.b.leave.stay')),
          ),
        ],
      ),
    );
    if (go == true && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final title = _campaign?['currentTerms'] != null
        ? 'pc.l.b.title'
        : (_id != null ? 'pc.b.title.edit' : 'pc.b.title.new');
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(context.tr(title))),
        body: SafeArea(child: _body(context)),
        bottomNavigationBar: _form == null || _notEditable || _loadError != null
            ? null
            : _bar(context),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (!canManageCampaigns(AppScope.of(context).auth.user)) {
      return CampaignGate(
        error: ApiException(403, {'error': 'acl_forbidden'}),
        onRetry: _load,
      );
    }
    if (_loadError != null) {
      return CampaignGate(error: _loadError!, onRetry: _load);
    }
    if (_notEditable) {
      return CampaignBody(
        children: [
          FFAlert(
            key: const Key('pc-not-editable'),
            message: context.tr('pc.b.notEditable'),
            tone: FFAlertTone.warning,
          ),
          const SizedBox(height: FFTokens.spacingMd),
          FFButton(
            label: context.tr('pc.back'),
            variant: FFButtonVariant.secondary,
            onPressed: () => context.pop(),
          ),
        ],
      );
    }
    final form = _form;
    final settings = _settings;
    if (form == null || settings == null) {
      return const Center(child: FFSpinner(size: 32));
    }
    final n = _steps.indexOf(_step);
    final theme = Theme.of(context);
    final lang = context.lang;
    final stepOf = fill(context.tr('pc.b.stepOf'), {
      'n': n + 1,
      'total': _steps.length,
      'name': context.tr('pc.s.$_step'),
    });

    return ListView(
      key: const Key('pc-builder'),
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(FFTokens.spacingLg),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_campaign?['currentTerms'] != null) ...[
                  FFAlert(
                    key: const Key('pc-b-revising'),
                    message: context.tr('pc.l.b.revising'),
                  ),
                  const SizedBox(height: FFTokens.spacingMd),
                ],
                Semantics(
                  container: true,
                  label: stepOf,
                  value: '${n + 1} / ${_steps.length}',
                  child: ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          stepOf,
                          key: const Key('pc-step-of'),
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: FFTokens.spacingXs),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (n + 1) / _steps.length,
                            minHeight: 8,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: FFTokens.spacingSm),
                FFDropdownField<String>(
                  key: ValueKey('pc-step-select-$_step'),
                  label: context.tr('pc.b.goto'),
                  value: _step,
                  isExpanded: true,
                  items: [
                    for (final (i, s) in _steps.indexed)
                      DropdownMenuItem(
                        value: s,
                        child: Text(
                          '${i + 1}. ${context.tr('pc.s.$s')}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null && v != _step) _go(v);
                  },
                ),
                const SizedBox(height: FFTokens.spacingMd),
                if (_recovery != null) ...[
                  FFCard(
                    key: const Key('pc-recover'),
                    padding: const EdgeInsets.all(FFTokens.spacingMd),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          context.tr('pc.b.recover.title'),
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          fill(context.tr('pc.b.recover.body'), {
                            'time': campaignStamp(
                              _recovery!.savedAt.toIso8601String(),
                              lang,
                            ),
                          }),
                        ),
                        const SizedBox(height: FFTokens.spacingSm),
                        Wrap(
                          spacing: FFTokens.spacingSm,
                          runSpacing: FFTokens.spacingXs,
                          children: [
                            FFButton(
                              key: const Key('pc-recover-use'),
                              size: FFButtonSize.sm,
                              label: context.tr('pc.b.recover.use'),
                              onPressed: () => setState(() {
                                _form = _recovery!.form;
                                _recovery = null;
                                _gen++;
                              }),
                            ),
                            FFButton(
                              key: const Key('pc-recover-discard'),
                              size: FFButtonSize.sm,
                              variant: FFButtonVariant.secondary,
                              label: context.tr('pc.b.recover.discard'),
                              onPressed: () {
                                _store.clear(widget.gymId, _id);
                                setState(() => _recovery = null);
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: FFTokens.spacingMd),
                ],
                if (_conflict) ...[
                  FFCard(
                    key: const Key('pc-conflict'),
                    padding: const EdgeInsets.all(FFTokens.spacingMd),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          context.tr('pc.b.conflict.title'),
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(context.tr('pc.b.conflict.body')),
                        const SizedBox(height: FFTokens.spacingSm),
                        FFButton(
                          key: const Key('pc-conflict-load'),
                          size: FFButtonSize.sm,
                          label: context.tr('pc.b.conflict.load'),
                          onPressed: _load,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: FFTokens.spacingMd),
                ],
                for (final (i, r) in _asked.indexed)
                  if (campaignStepOfChange(r.field) == _step) ...[
                    FFAlert(
                      key: Key('pc-asked-$i'),
                      tone: FFAlertTone.warning,
                      message: fill(context.tr('pc.rj.focus'), {
                        'field': r.field == null
                            ? context.tr('pc.rj.scope.campaign')
                            : context.tr(campaignFieldLabelKey(r.field!)),
                        'message': r.message,
                      }),
                    ),
                    const SizedBox(height: FFTokens.spacingMd),
                  ],
                if (_msg != null) ...[
                  Semantics(
                    liveRegion: true,
                    child: FFAlert(
                      key: const Key('pc-msg'),
                      message: _msg!.text,
                      tone: _msg!.tone,
                    ),
                  ),
                  const SizedBox(height: FFTokens.spacingMd),
                ],
                Semantics(
                  header: true,
                  child: Text(
                    context.tr('pc.s.$_step'),
                    key: const Key('pc-step-title'),
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: FFTokens.spacingMd),
                KeyedSubtree(
                  key: ValueKey('pc-step-$_step-$_gen'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: switch (_step) {
                      'start' => _startStep(context, form, settings),
                      'basics' => _basicsStep(context, form, settings),
                      'who' => _whoStep(context, form, settings),
                      'reward' => _rewardStep(context, form, settings),
                      'dates' => _datesStep(context, form, settings),
                      _ => [
                        if (_id != null)
                          CampaignMemberPreview(
                            gymId: widget.gymId,
                            campaignId: _id!,
                            version: _version,
                          )
                        else
                          Text(context.tr('pc.p.needsSave')),
                      ],
                    },
                  ),
                ),
                const SizedBox(height: FFTokens.spacingLg),
                Wrap(
                  key: const Key('pc-save-row'),
                  spacing: FFTokens.spacingSm,
                  runSpacing: FFTokens.spacingXs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FFButton(
                      key: const Key('pc-save'),
                      variant: FFButtonVariant.secondary,
                      label: context.tr(_saving ? 'pc.b.saving' : 'pc.b.save'),
                      loading: _saving,
                      onPressed: (!_dirty && _id != null) || _saving
                          ? null
                          : _save,
                    ),
                    FFButton(
                      key: const Key('pc-save-exit'),
                      variant: FFButtonVariant.ghost,
                      label: context.tr('pc.b.saveExit'),
                      onPressed: _saving ? null : _saveAndExit,
                    ),
                  ],
                ),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _dirty
                        ? context.tr('pc.b.unsavedChanges')
                        : _savedAt != null
                        ? fill(context.tr('pc.b.savedAt'), {
                            'time': campaignStamp(
                              _savedAt!.toIso8601String(),
                              lang,
                            ),
                          })
                        : '',
                    key: const Key('pc-save-state'),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Back / Continue stay in reach, above the keyboard and the system bar.
  Widget _bar(BuildContext context) {
    final n = _steps.indexOf(_step);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          FFTokens.spacingLg,
          FFTokens.spacingSm,
          FFTokens.spacingLg,
          FFTokens.spacingSm + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Row(
          key: const Key('pc-actions'),
          children: [
            if (n > 0)
              Expanded(
                child: FFButton(
                  key: const Key('pc-prev'),
                  variant: FFButtonVariant.secondary,
                  label: context.tr('pc.b.prev'),
                  onPressed: _saving ? null : () => _go(_steps[n - 1]),
                ),
              ),
            if (n > 0) const SizedBox(width: FFTokens.spacingSm),
            if (n < _steps.length - 1)
              Expanded(
                child: FFButton(
                  key: const Key('pc-next'),
                  label: context.tr('pc.b.next'),
                  loading: _saving && _steps[n + 1] == 'preview',
                  onPressed: _saving ? null : () => _go(_steps[n + 1]),
                ),
              ),
            if (_step == 'preview' && _id != null)
              Expanded(
                child: FFButton(
                  key: const Key('pc-done'),
                  label: context.tr('pc.b.continue'),
                  onPressed: () => context.pushReplacement(
                    AppRoutes.partnerCampaign(widget.gymId, _id!),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String? _fe(BuildContext context, String field) =>
      _fields[field] == null ? null : context.tr(_fields[field]!);

  Widget _hint(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );

  Widget _label(BuildContext context, String text, {bool required = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: FFTokens.spacingXs),
        child: Semantics(
          header: true,
          child: Text(
            required ? '$text *' : text,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
      );

  Widget _number(
    BuildContext context,
    CampaignForm form,
    String field,
    String key, {
    String? label,
    String? hint,
    bool enabled = true,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: FFTokens.spacingMd),
    child: FFTextField(
      key: Key(key),
      label: label,
      helperText: hint,
      initialValue: form.text(field),
      enabled: enabled,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      textInputAction: TextInputAction.next,
      errorText: _fe(context, field),
      onChanged: (v) => _changed(() => form.set(field, v)),
    ),
  );

  List<Widget> _bi(
    BuildContext context,
    CampaignForm form,
    String field,
    String key,
    String label,
    String hint,
    int max, {
    bool multiline = false,
  }) {
    final error = _fe(context, field);
    return [
      _label(context, context.tr(label), required: true),
      _hint(context, context.tr(hint)),
      for (final l in const ['en', 'sw'])
        Padding(
          padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
          child: FFTextField(
            key: Key('$key-$l'),
            label: context.tr('pc.f.$l'),
            initialValue: form.bi(field, l),
            maxLength: max > 0 ? max : null,
            maxLines: multiline ? 4 : 1,
            minLines: multiline ? 2 : null,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: multiline
                ? TextInputAction.newline
                : TextInputAction.next,
            errorText:
                error != null &&
                    (form.bi(field, l).trim().isEmpty ||
                        form
                            .bi(field, l == 'en' ? 'sw' : 'en')
                            .trim()
                            .isNotEmpty)
                ? error
                : null,
            onChanged: (v) => _changed(() => form.setBi(field, l, v)),
          ),
        ),
      const SizedBox(height: FFTokens.spacingSm),
    ];
  }

  List<Widget> _startStep(
    BuildContext context,
    CampaignForm form,
    Json settings,
  ) => [
    _label(context, context.tr('pc.start.goal')),
    _hint(context, context.tr('pc.start.goal.hint')),
    FFDropdownField<String>(
      key: const Key('pc-objective'),
      value: form.text('objective'),
      isExpanded: true,
      items: [
        DropdownMenuItem(
          value: '',
          child: Text(
            context.tr('pc.start.goal.none'),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        for (final o in jstrings(settings['objectives']))
          DropdownMenuItem(
            value: o,
            child: Text(
              context.tr('pc.obj.$o'),
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (v) => _changed(() => form.set('objective', v ?? '')),
    ),
    const SizedBox(height: FFTokens.spacingLg),
    _label(context, context.tr('pc.start.template')),
    _hint(context, context.tr('pc.start.template.hint')),
    FFChoiceTile(
      key: const Key('pc-tpl-blank'),
      title: context.tr('pc.start.blank'),
      selected: _template == null,
      onSelected: () => setState(() => _template = null),
    ),
    for (final k in kCampaignTemplates.keys) ...[
      const SizedBox(height: FFTokens.spacingSm),
      FFChoiceTile(
        key: Key('pc-tpl-$k'),
        title: context.tr('pc.tpl.$k'),
        subtitle: context.tr('pc.tpl.$k.d'),
        selected: _template == k,
        onSelected: () => _changed(() {
          _template = k;
          form.applyTemplate(k, settings);
          _gen++;
        }),
      ),
    ],
    if (_template != null) ...[
      const SizedBox(height: FFTokens.spacingSm),
      Semantics(
        liveRegion: true,
        child: Text(
          fill(context.tr('pc.tpl.chosen'), {
            'name': context.tr('pc.tpl.$_template'),
          }),
        ),
      ),
    ],
  ];

  List<Widget> _basicsStep(
    BuildContext context,
    CampaignForm form,
    Json settings,
  ) {
    final limits = jmap(settings['limits']);
    return [
      _hint(context, context.tr('pc.basics.lang')),
      ..._bi(
        context,
        form,
        'name',
        'pc-name',
        'pc.f.name',
        'pc.f.name.hint',
        jint(limits['nameMax']),
      ),
      ..._bi(
        context,
        form,
        'description',
        'pc-desc',
        'pc.f.description',
        'pc.f.description.hint',
        jint(limits['descriptionMax']),
        multiline: true,
      ),
    ];
  }

  List<Widget> _whoStep(
    BuildContext context,
    CampaignForm form,
    Json settings,
  ) {
    final allowed = jstrings(settings['availableCategories']);
    bool can(String a) =>
        (a == 'both' ? const ['direct', 'platform_pass'] : [a]).every(
          allowed.contains,
        );
    final pass = form.text('audience') != 'direct';
    final stamps = int.tryParse(form.text('stampsRequired')) ?? 0;
    final cap = jint(settings['welcomeMax']);
    final welcomeMax = stamps > 1 ? (cap < stamps - 1 ? cap : stamps - 1) : cap;
    final welcome = int.tryParse(form.text('welcomeCredits')) ?? 0;
    final error = _fe(context, 'eligibleCategories');
    return [
      _label(context, context.tr('pc.who.title')),
      for (final a in const ['direct', 'platform_pass', 'both']) ...[
        Opacity(
          opacity: can(a) ? 1 : 0.55,
          child: FFChoiceTile(
            key: Key('pc-aud-$a'),
            title: context.tr('pc.who.${a == 'platform_pass' ? 'pass' : a}'),
            subtitle: context.tr(
              can(a)
                  ? 'pc.who.${a == 'platform_pass' ? 'pass' : a}.d'
                  : 'pc.who.notAllowed',
            ),
            selected: form.text('audience') == a,
            onSelected: () {
              if (can(a)) _changed(() => form.set('audience', a));
            },
          ),
        ),
        const SizedBox(height: FFTokens.spacingSm),
      ],
      if (error != null)
        Text(
          error,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      Semantics(
        liveRegion: true,
        child: FFAlert(
          key: const Key('pc-who-rules'),
          message: [
            if (form.text('audience') != 'platform_pass')
              context.tr('pc.who.direct.rule'),
            if (pass)
              fill(context.tr('pc.who.pass.rule'), {
                'visits': form.text('passVisitsRequired'),
                'days': form.text('passWindowDays'),
              }),
          ].join('\n'),
        ),
      ),
      if (pass) ...[
        const SizedBox(height: FFTokens.spacingSm),
        if (!_passMore)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FFButton(
              key: const Key('pc-pass-more'),
              variant: FFButtonVariant.ghost,
              label: context.tr('pc.who.pass.more'),
              onPressed: () => setState(() => _passMore = true),
            ),
          )
        else ...[
          FFDropdownField<String>(
            key: const Key('pc-pass-visits'),
            label: context.tr('pc.f.passVisits'),
            value: form.text('passVisitsRequired'),
            isExpanded: true,
            items: [
              for (var i = 1; i <= 10; i++)
                DropdownMenuItem(value: '$i', child: Text('$i')),
            ],
            onChanged: (v) =>
                _changed(() => form.set('passVisitsRequired', v ?? '1')),
          ),
          const SizedBox(height: FFTokens.spacingSm),
          FFDropdownField<String>(
            key: const Key('pc-pass-window'),
            label: context.tr('pc.f.passWindow'),
            value: form.text('passWindowDays'),
            isExpanded: true,
            items: [
              for (final d in {
                ...jstrings(settings['passWindows']),
                form.text('passWindowDays'),
              })
                DropdownMenuItem(
                  value: d,
                  child: Text(fill(context.tr('pc.f.days'), {'n': d})),
                ),
            ],
            onChanged: (v) =>
                _changed(() => form.set('passWindowDays', v ?? '30')),
          ),
        ],
      ],
      const SizedBox(height: FFTokens.spacingLg),
      _label(context, context.tr('pc.welcome.title')),
      if (jmap(settings['features'])['welcomeCredits'] == true) ...[
        _hint(
          context,
          fill(context.tr('pc.welcome.body'), {'max': welcomeMax}),
        ),
        FFDropdownField<String>(
          key: const Key('pc-welcome'),
          label: context.tr('pc.f.welcome'),
          value: '$welcome',
          isExpanded: true,
          items: [
            for (final i in {for (var i = 0; i <= welcomeMax; i++) i, welcome})
              DropdownMenuItem(value: '$i', child: Text('$i')),
          ],
          onChanged: (v) =>
              _changed(() => form.set('welcomeCredits', v ?? '0')),
        ),
        const SizedBox(height: FFTokens.spacingXs),
        _hint(context, context.tr('pc.welcome.example')),
      ] else
        Text(context.tr('pc.welcome.off'), key: const Key('pc-welcome-off')),
    ];
  }

  List<Widget> _rewardStep(
    BuildContext context,
    CampaignForm form,
    Json settings,
  ) {
    final limits = jmap(settings['limits']);
    List<int> range(String k) => [
      for (final v in (limits[k] as List? ?? const [0, 0])) jint(v),
    ];
    return [
      _number(
        context,
        form,
        'stampsRequired',
        'pc-stamps',
        label: '${context.tr('pc.f.stamps')} *',
        hint: fill(context.tr('pc.f.stamps.hint'), {
          'min': range('stampsRequired').first,
          'max': range('stampsRequired').last,
        }),
      ),
      _label(context, context.tr('pc.f.rewardType')),
      for (final rt in jstrings(settings['rewardTypes']))
        Text('• ${campaignWord(context, 'pc.rt', rt)}'),
      _hint(context, context.tr('pc.rewardType.rules')),
      ..._bi(
        context,
        form,
        'rewardName',
        'pc-reward',
        'pc.f.rewardName',
        'pc.f.rewardName.hint',
        jint(limits['nameMax']),
      ),
      ..._bi(
        context,
        form,
        'rewardDescription',
        'pc-reward-desc',
        'pc.f.rewardDescription',
        'pc.f.rewardDescription.hint',
        jint(limits['descriptionMax']),
        multiline: true,
      ),
      _number(
        context,
        form,
        'rewardValidityDays',
        'pc-validity',
        label: '${context.tr('pc.f.validity')} *',
        hint: fill(context.tr('pc.f.validity.hint'), {
          'min': range('rewardValidityDays').first,
          'max': range('rewardValidityDays').last,
        }),
      ),
      ..._bi(
        context,
        form,
        'terms',
        'pc-terms',
        'pc.f.terms',
        'pc.f.terms.hint',
        jint(limits['termsMax']),
        multiline: true,
      ),
    ];
  }

  Future<void> _pickDay(
    CampaignForm form,
    String field, {
    String? notBefore,
  }) async {
    final now = (widget.now ?? DateTime.now()).toUtc();
    final current = DateTime.tryParse('${form.text(field)}T00:00:00Z') ?? now;
    final first =
        DateTime.tryParse('${notBefore ?? ''}T00:00:00Z') ??
        DateTime.utc(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      helpText: context.tr('pcm.b.pickDate'),
      initialDate: current.isBefore(first) ? first : current,
      firstDate: first,
      lastDate: first.add(const Duration(days: 730)),
    );
    if (picked == null || !mounted) return;
    _changed(
      () => form.set(
        field,
        DateTime.utc(
          picked.year,
          picked.month,
          picked.day,
        ).toIso8601String().substring(0, 10),
      ),
    );
  }

  Widget _day(
    BuildContext context,
    CampaignForm form,
    String field,
    String key,
    String label, {
    String? hint,
    bool enabled = true,
    String? notBefore,
  }) {
    final error = _fe(context, field);
    final value = campaignDay(form.text(field), context.lang);
    return Padding(
      padding: const EdgeInsets.only(bottom: FFTokens.spacingMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FFActionTile(
            key: Key(key),
            icon: Icons.calendar_today_outlined,
            title: '${context.tr(label)} *',
            subtitle: value.isEmpty ? context.tr('pcm.b.pickDate') : value,
            onTap: enabled
                ? () => _pickDay(form, field, notBefore: notBefore)
                : null,
          ),
          if (hint != null)
            Text(hint, style: Theme.of(context).textTheme.bodySmall),
          if (error != null)
            Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    );
  }

  List<Widget> _datesStep(
    BuildContext context,
    CampaignForm form,
    Json settings,
  ) {
    final first = _firstTerms;
    final plan = form.costPlan(_percent);
    final theme = Theme.of(context);
    return [
      _number(
        context,
        form,
        'inventoryTotal',
        'pc-inventory',
        label: '${context.tr('pc.f.inventory')} *',
        hint: context.tr(
          first ? 'pc.f.inventory.hint' : 'pc.f.inventory.locked',
        ),
        enabled: first,
      ),
      _day(
        context,
        form,
        'startsAt',
        'pc-start',
        'pc.f.startsAt',
        enabled: first,
        hint: first
            ? fill(context.tr('pc.f.dates.hint'), {
                'days': jint(jmap(settings['limits'])['maxCampaignDays']),
              })
            : context.tr('pc.f.startsAt.locked'),
      ),
      _day(
        context,
        form,
        'endsAt',
        'pc-end',
        'pc.f.endsAt',
        notBefore: form.text('startsAt'),
      ),
      _number(
        context,
        form,
        'estimatedCostTzs',
        'pc-cost',
        label: '${context.tr('pc.f.cost')} *',
        hint: context.tr('pc.f.cost.hint'),
      ),
      FFCard(
        key: const Key('pc-calc'),
        padding: const EdgeInsets.all(FFTokens.spacingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                context.tr('pc.calc.title'),
                style: theme.textTheme.titleSmall,
              ),
            ),
            Text(context.tr('pc.calc.note'), style: theme.textTheme.bodySmall),
            const SizedBox(height: FFTokens.spacingSm),
            Text(
              context.tr('pc.calc.percent.label'),
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: FFTokens.spacingXs),
            FFSegmented(
              key: const Key('pc-calc-percent'),
              value: '$_percent',
              options: [
                for (final p in const [25, 50, 75, 100])
                  ('$p', fill(context.tr('pcm.b.percent'), {'percent': p})),
              ],
              onChanged: (v) => setState(() => _percent = int.parse(v)),
            ),
            const SizedBox(height: FFTokens.spacingSm),
            Semantics(
              liveRegion: true,
              child: plan == null
                  ? Text(context.tr('pc.calc.missing'))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CampaignFact(
                          context.tr('pc.calc.max'),
                          formatTzs(plan.max),
                          valueKey: const Key('pc-calc-max'),
                        ),
                        CampaignFact(
                          fill(context.tr('pc.calc.percent'), {
                            'percent': plan.percent,
                          }),
                          formatTzs(plan.expected),
                          valueKey: const Key('pc-calc-expected'),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    ];
  }
}
