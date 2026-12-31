import 'package:flutter/material.dart';

import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';

/// One job on the owner's Home, shown as a tile by [OwnerActionGrid].
class OwnerAction {
  const OwnerAction({
    required this.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.semanticLabel,
  });

  final Key key;
  final IconData icon;

  /// Short enough for a tile a quarter of a phone wide.
  final String title;

  /// The full name for screen readers, when [title] is a shortened one.
  final String? semanticLabel;
  final VoidCallback onTap;
}

/// The owner's jobs as separate icon tiles.
///
/// Four across for 4, 7 or 8 tiles and three for 5, 6 or 9, so staff with
/// less access don't get a row with one tile in it. Fewer across when the
/// longest name would be cut: a small phone, or large text.
class OwnerActionGrid extends StatelessWidget {
  const OwnerActionGrid({super.key, required this.actions});

  final List<OwnerAction> actions;

  static const double _gap = FFTokens.spacing2xs * 3;

  /// Clear space kept on each side of the longest name.
  static const double _labelInset = FFTokens.spacing2xs;

  /// All names may shrink together by this much before a column is dropped:
  /// "Wanachama" then still fits four across on a 360-wide phone.
  static const double _minLabelScale = 0.9;

  static int _preferredColumns(int count) => switch (count) {
    5 || 6 || 9 => 3,
    _ => 4,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fullStyle = (theme.textTheme.labelMedium ?? const TextStyle())
        .copyWith(
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onSurface,
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
      child: LayoutBuilder(
        builder: (context, box) {
          final longest = _longestTitle(context, fullStyle);
          double labelScale(int columns) {
            final tile = (box.maxWidth - _gap * (columns - 1)) / columns;
            return (tile - _labelInset * 2) / longest;
          }

          var columns = _preferredColumns(actions.length);
          while (columns > 1 && labelScale(columns) < _minLabelScale) {
            columns--;
          }
          final style = fullStyle.apply(
            fontSizeFactor: labelScale(columns).clamp(_minLabelScale, 1.0),
          );
          final rows = (actions.length + columns - 1) ~/ columns;
          return Column(
            children: [
              for (var r = 0; r < rows; r++) ...[
                if (r > 0) const SizedBox(height: _gap),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var c = 0; c < columns; c++) ...[
                        if (c > 0) const SizedBox(width: _gap),
                        Expanded(
                          child: r * columns + c < actions.length
                              ? _tile(theme, style, actions[r * columns + c])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  double _longestTitle(BuildContext context, TextStyle style) {
    var longest = 0.0;
    for (final action in actions) {
      final painter = TextPainter(
        text: TextSpan(text: action.title, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      if (painter.width > longest) longest = painter.width;
      painter.dispose();
    }
    return longest;
  }

  Widget _tile(ThemeData theme, TextStyle style, OwnerAction action) {
    return FFSurface(
      color: theme.colorScheme.surface,
      radius: FFTokens.radiusLg,
      child: Semantics(
        button: true,
        child: InkWell(
          key: action.key,
          onTap: action.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    action.icon,
                    color: theme.colorScheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  action.title,
                  semanticsLabel: action.semanticLabel,
                  style: style,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
