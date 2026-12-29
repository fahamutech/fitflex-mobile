/// Build-time switch for Godliving's look, the FitFlex Design System v1.0
/// (docs/design/light-system-switch.md): lime and forest, Plus Jakarta Sans, pill
/// buttons, the Check in tab, and the lime pass and Today cards.
///
/// Off by default: `--dart-define=LIGHT_SYSTEM_UI=true` turns it on. With it
/// off every screen keeps today's look. It is a compile-time constant, so
/// the theme tokens can stay `const`; there is no switch inside the app.
const bool kLightSystemUi = bool.fromEnvironment('LIGHT_SYSTEM_UI');
