import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../shared/activity/health_sync.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../member_shell.dart';

HealthSync? _healthOf(BuildContext context) =>
    context.getInheritedWidgetOfExactType<AppScope>()?.healthSync;

/// Turns watch data on and says what happened. Shared with the Privacy switch.
Future<void> _turnOn(BuildContext context, HealthSync health) async {
  final messenger = ScaffoldMessenger.of(context);
  final shell = context.findAncestorStateOfType<MemberShellState>();
  final on = context.tr('healthConnect.onToast');
  final denied = context.tr('healthConnect.deniedToast');
  final ok = await health.enable();
  if (!ok && health.needsUpdate) return;
  messenger.showSnackBar(SnackBar(content: Text(ok ? on : denied)));
  if (ok) await shell?.syncHealth(force: true);
}

/// "Connect your watch", or once connected a quiet line saying so. Hidden
/// where the feature isn't offered.
class HealthConnectCard extends StatelessWidget {
  const HealthConnectCard({super.key});

  @override
  Widget build(BuildContext context) {
    final health = _healthOf(context);
    if (health == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: health,
      builder: (context, _) {
        if (!health.loaded || !health.supported) return const SizedBox.shrink();
        return health.enabled ? const _Connected() : _Prompt(health: health);
      },
    );
  }
}

class _Connected extends StatelessWidget {
  const _Connected();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      key: const Key('health-connect-on'),
      padding: const EdgeInsets.only(top: FFTokens.spacingSm),
      child: Row(
        children: [
          Icon(
            Icons.watch_outlined,
            size: 16,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: FFTokens.spacingXs),
          Expanded(
            child: Text(
              context.tr('healthConnect.connected'),
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _Prompt extends StatefulWidget {
  const _Prompt({required this.health});

  final HealthSync health;

  @override
  State<_Prompt> createState() => _PromptState();
}

class _PromptState extends State<_Prompt> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final h = widget.health;
    return FFCard(
      key: const Key('health-connect-prompt'),
      margin: const EdgeInsets.only(top: FFTokens.spacingMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.watch_outlined, color: theme.colorScheme.primary),
              const SizedBox(width: FFTokens.spacingSm),
              Expanded(
                child: Text(
                  context.tr('healthConnect.title'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: FFTokens.spacingSm),
          Text(
            context.tr(
              h.needsUpdate
                  ? 'healthConnect.needsUpdate'
                  : h.refused
                  ? 'healthConnect.refused'
                  : 'healthConnect.body',
            ),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: FFTokens.spacingMd),
          Wrap(
            spacing: FFTokens.spacingSm,
            runSpacing: FFTokens.spacingSm,
            children: [
              FFButton(
                key: const Key('health-connect-enable'),
                label: context.tr(
                  h.needsUpdate
                      ? 'healthConnect.update'
                      : 'healthConnect.enable',
                ),
                onPressed: _busy
                    ? null
                    : () async {
                        setState(() => _busy = true);
                        if (h.needsUpdate) {
                          await h.openSettings();
                        } else {
                          await _turnOn(context, h);
                        }
                        if (mounted) setState(() => _busy = false);
                      },
              ),
              if (h.refused)
                FFButton(
                  key: const Key('health-connect-settings'),
                  label: context.tr('healthConnect.open'),
                  onPressed: h.openSettings,
                  variant: FFButtonVariant.ghost,
                  size: FFButtonSize.sm,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Settings → Privacy & data: the on/off switch.
class HealthConnectSwitch extends StatelessWidget {
  const HealthConnectSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final health = _healthOf(context);
    if (health == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: health,
      builder: (context, _) {
        if (!health.loaded || !health.supported) return const SizedBox.shrink();
        return FFCard(
          margin: const EdgeInsets.only(top: FFTokens.spacingMd),
          child: SwitchListTile(
            key: const Key('health-connect-switch'),
            contentPadding: EdgeInsets.zero,
            value: health.enabled,
            title: Text(context.tr('healthConnect.switchTitle')),
            subtitle: Text(
              context.tr(
                health.needsUpdate
                    ? 'healthConnect.needsUpdate'
                    : 'healthConnect.switchBody',
              ),
            ),
            onChanged: (on) async {
              if (!on) {
                await health.disable();
              } else if (health.needsUpdate) {
                await health.openSettings();
              } else {
                await _turnOn(context, health);
              }
            },
          ),
        );
      },
    );
  }
}
