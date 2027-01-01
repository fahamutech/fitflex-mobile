import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../components/ff_button.dart';
import '../components/ff_sheet.dart';
import '../design_tokens.dart';
import '../i18n.dart';
import 'app_update.dart';

/// Wraps a role's home: looks for a newer build on arrival and when the app
/// comes back to the front, and offers it while nothing else is open.
class AppUpdateArrival extends StatefulWidget {
  const AppUpdateArrival({
    super.key,
    required this.updates,
    required this.child,
  });

  final AppUpdates updates;
  final Widget child;

  @override
  State<AppUpdateArrival> createState() => _AppUpdateArrivalState();
}

class _AppUpdateArrivalState extends State<AppUpdateArrival>
    with WidgetsBindingObserver {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  /// Home is what the person sees: no page, sheet or tour over it, here or
  /// above the bottom bar (the shells have a navigator of their own).
  bool get _homeOnTop {
    BuildContext? at = context;
    while (at != null) {
      if (ModalRoute.isCurrentOf(at) == false) return false;
      // Not Navigator.maybeOf: from a navigator it answers that same one.
      at = at.findAncestorStateOfType<NavigatorState>()?.context;
    }
    return true;
  }

  Future<void> _check() async {
    if (_busy || !mounted) return;
    _busy = true;
    try {
      final update = await widget.updates.due();
      if (update == null || !mounted || !_homeOnTop) return;
      final installed = await PackageInfo.fromPlatform();
      if (!mounted || !_homeOnTop) return;
      await widget.updates.offered(update);
      if (!mounted || !_homeOnTop) return;
      final root = Navigator.of(context, rootNavigator: true).context;
      if (!root.mounted) return;
      await showFFSheet<void>(
        root,
        title: root.tr('update.title'),
        child: AppUpdateOffer(
          update: update,
          source: widget.updates.source,
          installed: widget.updates.source.nameOf(installed),
        ),
      );
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The sheet's content: what is new against what is here, and two buttons.
class AppUpdateOffer extends StatefulWidget {
  const AppUpdateOffer({
    super.key,
    required this.update,
    required this.source,
    required this.installed,
  });

  final AppUpdate update;
  final AppUpdateSource source;
  final String installed;

  @override
  State<AppUpdateOffer> createState() => _AppUpdateOfferState();
}

class _AppUpdateOfferState extends State<AppUpdateOffer> {
  bool _starting = false;
  bool _failed = false;

  Future<void> _start() async {
    setState(() {
      _starting = true;
      _failed = false;
    });
    var started = false;
    try {
      started = await widget.source.start(widget.update);
    } catch (error) {
      debugPrint('Update not started: $error');
    }
    if (!mounted) return;
    if (started) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _starting = false;
      _failed = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final version = widget.update.version;
    return Column(
      key: const Key('app-update'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: colors.primaryContainer,
              child: Icon(
                Icons.system_update,
                size: 24,
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: FFTokens.spacingMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    version == null
                        ? context.tr('update.body')
                        : context
                              .tr('update.bodyVersion')
                              .replaceAll('{new}', version)
                              .replaceAll('{old}', widget.installed),
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: FFTokens.spacingSm),
                  Text(
                    context.tr(widget.source.hint),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (_failed) ...[
          const SizedBox(height: FFTokens.spacingMd),
          Semantics(
            liveRegion: true,
            child: Text(
              context.tr('update.failed'),
              style: theme.textTheme.bodyMedium?.copyWith(color: colors.error),
            ),
          ),
        ],
        const SizedBox(height: FFTokens.spacingLg),
        FFButton(
          key: const Key('app-update-now'),
          label: context.tr('update.now'),
          fullWidth: true,
          loading: _starting,
          onPressed: _start,
        ),
        const SizedBox(height: FFTokens.spacingSm),
        FFButton(
          key: const Key('app-update-later'),
          label: context.tr('update.later'),
          variant: FFButtonVariant.ghost,
          fullWidth: true,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}
