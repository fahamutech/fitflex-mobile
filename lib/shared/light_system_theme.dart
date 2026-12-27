// The FitFlex Design System v1.0 themes (docs/design/light-system-switch.md), used only
// when LIGHT_SYSTEM_UI is on. With the switch off, design_tokens.dart builds
// today's themes and nothing here runs.

import 'package:flutter/material.dart';

import 'design_tokens.dart';
import 'tone_theme.dart';

/// Dark theme of the light system (LIGHT_SYSTEM_UI): near-black, never navy.
ThemeData buildLightSystemDarkTheme() {
  const bg = FFTokens.darkBg;
  const surface = FFTokens.darkSurface;
  const raised = FFTokens.darkRaised;
  const muted = FFTokens.darkFgMuted;
  const onSurface = FFTokens.darkFgPrimary;
  const primary = FFTokens.volt;
  const bord = FFTokens.darkBorder;

  return ThemeData(
    useMaterial3: true,
    fontFamily: FFTokens.fontSans,
    brightness: Brightness.dark,
    extensions: const <ThemeExtension<dynamic>>[FFToneTheme.dark],
    scaffoldBackgroundColor: bg,
    colorScheme: const ColorScheme.dark(
      primary: primary,
      onPrimary: FFTokens.onVolt,
      secondary: primary,
      onSecondary: FFTokens.onVolt,
      surface: surface,
      onSurface: onSurface,
      onSurfaceVariant: muted,
      surfaceContainerHighest: raised,
      surfaceContainerLow: Color(0xFF121413),
      outlineVariant: bord,
      outline: bord,
      error: FFTokens.errorOnDark,
      onError: Colors.black,
    ),
    // ── Text ──────────────────────────────────────────────────────────────────
    textTheme: const TextTheme(
      displayLarge: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: onSurface,
        fontSize: 57,
        fontWeight: FontWeight.w400,
      ),
      displayMedium: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: onSurface,
        fontSize: 45,
        fontWeight: FontWeight.w400,
      ),
      displaySmall: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: onSurface,
        fontSize: 36,
        fontWeight: FontWeight.w400,
      ),
      headlineLarge: TextStyle(
        fontFamily: FFTokens.fontSans,
        color: onSurface,
        fontSize: 40,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.0,
      ),
      headlineMedium: TextStyle(
        fontFamily: FFTokens.fontSans,
        color: onSurface,
        fontSize: 32,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
      ),
      headlineSmall: TextStyle(
        fontFamily: FFTokens.fontSans,
        color: onSurface,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      titleLarge: TextStyle(
        fontFamily: FFTokens.fontSans,
        color: onSurface,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
      titleMedium: TextStyle(
        fontFamily: FFTokens.fontSans,
        color: onSurface,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      titleSmall: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: onSurface,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: onSurface,
        fontSize: 16,
        fontWeight: FontWeight.w400,
      ),
      bodyMedium: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: onSurface,
        fontSize: 15,
        fontWeight: FontWeight.w400,
      ),
      bodySmall: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: FFTokens.darkFgMuted,
        fontSize: 13,
        fontWeight: FontWeight.w400,
      ),
      labelLarge: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: onSurface,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      labelMedium: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: FFTokens.darkFgMuted,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      labelSmall: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: FFTokens.darkFgMuted,
        fontSize: 11,
        fontWeight: FontWeight.w500,
      ),
    ),
    // ── App bar ───────────────────────────────────────────────────────────────
    appBarTheme: const AppBarTheme(
      backgroundColor: bg,
      foregroundColor: onSurface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: FFTokens.fontSans,
        color: onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
      iconTheme: IconThemeData(color: onSurface),
    ),
    // ── Bottom navigation ─────────────────────────────────────────────────────
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      elevation: 0,
      height: 72,
      surfaceTintColor: Colors.transparent,
      // DS v1.0: no pill behind the selected tab; a filled icon and a bold
      // label carry the selection.
      indicatorColor: Colors.transparent,
      indicatorShape: _ffPill,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(color: onSurface);
        }
        return const IconThemeData(color: muted);
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const TextStyle(
            fontFamily: FFTokens.fontSans,
            color: onSurface,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          );
        }
        return const TextStyle(
          fontFamily: FFTokens.fontSans,
          color: muted,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        );
      }),
    ),
    // ── Card ──────────────────────────────────────────────────────────────────
    // White (light) or charcoal (dark) on the page; no border, no shadow.
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FFTokens.radiusXl),
      ),
    ),
    // ── Buttons ───────────────────────────────────────────────────────────────
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: FFTokens.onVolt,
        // Disabled sits on the card colour, never grey-on-Volt.
        disabledBackgroundColor: raised,
        disabledForegroundColor: FFTokens.darkFgMuted,
        // No colour tween: otherwise the label fades grey -> onVolt over
        // Volt for 200ms when a button becomes enabled.
        animationDuration: Duration.zero,
        shape: _ffPill,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        textStyle: const TextStyle(
          fontFamily: FFTokens.fontSans,
          fontWeight: FontWeight.w600,
          fontSize: 15,
          letterSpacing: 0,
        ),
      ).copyWith(side: ffFocusRing(ffFocusRingDark)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ButtonStyle(side: ffFocusRing(ffFocusRingDark)),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(side: ffFocusRing(ffFocusRingDark)),
    ),
    // FABs default to the Volt fill; a 45% onVolt overlay gives >= 3:1
    // between the focused and unfocused fill.
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      focusColor: FFTokens.onVolt.withValues(alpha: 0.45),
      shape: _ffPill,
      elevation: 2,
      highlightElevation: 4,
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: onSurface,
        side: const BorderSide(color: onSurface, width: 1.5),
        shape: _ffPill,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        textStyle: _ffButtonLabel,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primary,
        shape: _ffPill,
        textStyle: _ffTextButtonLabel,
      ),
    ),
    // ── Input ─────────────────────────────────────────────────────────────────
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      labelStyle: const TextStyle(
        fontFamily: FFTokens.fontSans,
        color: FFTokens.darkFgMuted,
        fontSize: 14,
      ),
      hintStyle: const TextStyle(
        fontFamily: FFTokens.fontSans,
        color: FFTokens.darkFgMuted,
      ),
      suffixIconColor: FFTokens.darkFgMuted,
      prefixIconColor: FFTokens.darkFgMuted,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(FFTokens.radiusMd),
        borderSide: const BorderSide(color: FFTokens.inputBorderDark),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(FFTokens.radiusMd),
        borderSide: const BorderSide(color: FFTokens.inputBorderDark),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(FFTokens.radiusMd),
        borderSide: const BorderSide(color: primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(FFTokens.radiusMd),
        borderSide: const BorderSide(color: FFTokens.errorOnDark),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(FFTokens.radiusMd),
        borderSide: const BorderSide(color: FFTokens.errorOnDark, width: 2),
      ),
    ),
    // ── Misc ──────────────────────────────────────────────────────────────────
    dividerTheme: const DividerThemeData(color: bord, thickness: 1),
    // Tracks must contrast with cards (surfaceContainerHighest is the card
    // colour), so an empty bar still reads as a bar.
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: primary,
      linearTrackColor: Color(0xFF3A3F3C),
    ),
    iconTheme: const IconThemeData(color: FFTokens.darkFgMuted),
    listTileTheme: const ListTileThemeData(
      textColor: onSurface,
      iconColor: FFTokens.darkFgMuted,
      tileColor: surface,
    ),
    // Pill chips with a hairline. Selected chips are Volt with ink text.
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: FFTokens.volt,
      side: const BorderSide(color: bord),
      shape: _ffPill,
      labelStyle: TextStyle(
        fontFamily: FFTokens.fontSans,
        fontWeight: FontWeight.w500,
        color: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? FFTokens.onVolt
              : onSurface,
        ),
      ),
      checkmarkColor: FFTokens.onVolt,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: surface,
      contentTextStyle: const TextStyle(
        fontFamily: FFTokens.fontSans,
        color: onSurface,
      ),
      actionTextColor: primary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FFTokens.radiusLg),
      ),
      behavior: SnackBarBehavior.floating,
    ),
    // Sheets and dialogs use the page colour, so white or charcoal cards
    // inside them keep their edges.
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: muted,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: bord),
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(FFTokens.radius2xl + 4),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: bord),
        borderRadius: BorderRadius.circular(FFTokens.radius2xl + 4),
      ),
      titleTextStyle: const TextStyle(
        fontFamily: FFTokens.fontSans,
        color: onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
      contentTextStyle: const TextStyle(
        fontFamily: FFTokens.fontSans,
        color: FFTokens.darkFgSecondary,
        fontSize: 14,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return primary;
        return Colors.transparent;
      }),
      checkColor: WidgetStateProperty.all(FFTokens.onVolt),
      side: const BorderSide(color: bord, width: 2),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return FFTokens.onVolt;
        return FFTokens.darkFgMuted;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return primary;
        return bord;
      }),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return primary;
        return bord;
      }),
    ),
  );
}

/// Light theme of the light system (LIGHT_SYSTEM_UI): sage, forest and lime.
ThemeData buildLightSystemTheme() {
  // ── Light-mode palette (light system) ──
  const bg = FFTokens.lightGround;
  const surface = Colors.white;
  const onSurface = FFTokens.ink; // 13.4:1 on the page, 14.8:1 on white
  const primary = FFTokens.ink; // primary fill: forest ink, white text
  const onPrimary = Colors.white;
  const bord = FFTokens.lightLine;
  const raised = FFTokens.lightRaised;
  const muted = FFTokens.lightFgMuted; // 5.0:1 on the page

  return ThemeData(
    useMaterial3: true,
    fontFamily: FFTokens.fontSans,
    brightness: Brightness.light,
    extensions: const <ThemeExtension<dynamic>>[FFToneTheme.light],
    scaffoldBackgroundColor: bg,
    colorScheme: const ColorScheme.light(
      primary: primary,
      onPrimary: onPrimary,
      secondary: primary,
      onSecondary: onPrimary,
      surface: surface,
      onSurface: onSurface,
      onSurfaceVariant: muted,
      surfaceContainerHighest: raised,
      surfaceContainerLow: bg,
      outlineVariant: bord,
      outline: bord,
      error: FFTokens.danger,
      onError: Colors.white,
    ),
    // ── Text ──────────────────────────────────────────────────────────────────
    textTheme: const TextTheme(
      displayLarge: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: onSurface,
        fontSize: 57,
        fontWeight: FontWeight.w400,
      ),
      displayMedium: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: onSurface,
        fontSize: 45,
        fontWeight: FontWeight.w400,
      ),
      displaySmall: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: onSurface,
        fontSize: 36,
        fontWeight: FontWeight.w400,
      ),
      headlineLarge: TextStyle(
        fontFamily: FFTokens.fontSans,
        color: onSurface,
        fontSize: 40,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.0,
      ),
      headlineMedium: TextStyle(
        fontFamily: FFTokens.fontSans,
        color: onSurface,
        fontSize: 32,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
      ),
      headlineSmall: TextStyle(
        fontFamily: FFTokens.fontSans,
        color: onSurface,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      titleLarge: TextStyle(
        fontFamily: FFTokens.fontSans,
        color: onSurface,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
      titleMedium: TextStyle(
        fontFamily: FFTokens.fontSans,
        color: onSurface,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      titleSmall: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: onSurface,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: onSurface,
        fontSize: 16,
        fontWeight: FontWeight.w400,
      ),
      bodyMedium: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: onSurface,
        fontSize: 15,
        fontWeight: FontWeight.w400,
      ),
      bodySmall: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: muted,
        fontSize: 13,
        fontWeight: FontWeight.w400,
      ),
      labelLarge: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: onSurface,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      labelMedium: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: muted,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      labelSmall: TextStyle(
        fontFamily: FFTokens.fontSans,
        letterSpacing: 0,
        color: muted,
        fontSize: 11,
        fontWeight: FontWeight.w500,
      ),
    ),
    // ── App bar ───────────────────────────────────────────────────────────────
    appBarTheme: const AppBarTheme(
      backgroundColor: bg,
      foregroundColor: onSurface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: FFTokens.fontSans,
        color: onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
      iconTheme: IconThemeData(color: onSurface),
    ),
    // ── Bottom navigation ─────────────────────────────────────────────────────
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      elevation: 0,
      height: 72,
      surfaceTintColor: Colors.transparent,
      // DS v1.0: no pill behind the selected tab; a filled icon and a bold
      // label carry the selection.
      indicatorColor: Colors.transparent,
      indicatorShape: _ffPill,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(color: onSurface);
        }
        return const IconThemeData(color: muted);
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const TextStyle(
            fontFamily: FFTokens.fontSans,
            color: onSurface,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          );
        }
        return const TextStyle(
          fontFamily: FFTokens.fontSans,
          color: muted,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        );
      }),
    ),
    // ── Card ──────────────────────────────────────────────────────────────────
    // White (light) or charcoal (dark) on the page; no border, no shadow.
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FFTokens.radiusXl),
      ),
    ),
    // ── Buttons ───────────────────────────────────────────────────────────────
    filledButtonTheme: FilledButtonThemeData(
      // DS v1.0: the primary button is lime with forest text (11.5:1).
      style: FilledButton.styleFrom(
        backgroundColor: FFTokens.volt,
        foregroundColor: FFTokens.onVolt,
        disabledBackgroundColor: bord,
        disabledForegroundColor: muted,
        shape: _ffPill,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        textStyle: const TextStyle(
          fontFamily: FFTokens.fontSans,
          fontWeight: FontWeight.w600,
          fontSize: 15,
          letterSpacing: 0,
          color: FFTokens.onVolt,
        ),
      ).copyWith(side: ffFocusRing(ffFocusRingLight)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ButtonStyle(side: ffFocusRing(ffFocusRingLight)),
    ),
    // Ink pill with white content; a 24% white overlay marks focus.
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: primary,
      foregroundColor: onPrimary,
      focusColor: Colors.white.withValues(alpha: 0.24),
      shape: _ffPill,
      elevation: 2,
      highlightElevation: 4,
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: onSurface,
        side: const BorderSide(color: onSurface, width: 1.5),
        shape: _ffPill,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        textStyle: _ffButtonLabel,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primary,
        shape: _ffPill,
        textStyle: _ffTextButtonLabel,
      ),
    ),
    // ── Input ─────────────────────────────────────────────────────────────────
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      labelStyle: const TextStyle(
        fontFamily: FFTokens.fontSans,
        color: muted,
        fontSize: 14,
      ),
      hintStyle: const TextStyle(fontFamily: FFTokens.fontSans, color: muted),
      suffixIconColor: muted,
      prefixIconColor: muted,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(FFTokens.radiusMd),
        borderSide: const BorderSide(color: FFTokens.inputBorderLight),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(FFTokens.radiusMd),
        borderSide: const BorderSide(color: FFTokens.inputBorderLight),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(FFTokens.radiusMd),
        borderSide: const BorderSide(color: primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(FFTokens.radiusMd),
        borderSide: const BorderSide(color: FFTokens.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(FFTokens.radiusMd),
        borderSide: const BorderSide(color: FFTokens.danger, width: 2),
      ),
    ),
    // ── Misc ──────────────────────────────────────────────────────────────────
    dividerTheme: const DividerThemeData(color: bord, thickness: 1),
    // Tracks must contrast with cards (surfaceContainerHighest is the card
    // colour), so an empty bar still reads as a bar.
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: primary,
      linearTrackColor: Color(0xFFD3D9D0),
    ),
    iconTheme: const IconThemeData(color: muted),
    listTileTheme: const ListTileThemeData(
      textColor: onSurface,
      iconColor: muted,
      tileColor: surface,
    ),
    // Pill chips with a hairline. Selected chips are Volt with ink text.
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: FFTokens.volt,
      side: const BorderSide(color: bord),
      shape: _ffPill,
      labelStyle: TextStyle(
        fontFamily: FFTokens.fontSans,
        fontWeight: FontWeight.w500,
        color: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? FFTokens.onVolt
              : onSurface,
        ),
      ),
      checkmarkColor: FFTokens.onVolt,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: onSurface,
      contentTextStyle: const TextStyle(
        fontFamily: FFTokens.fontSans,
        color: Colors.white,
      ),
      actionTextColor: FFTokens.volt,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FFTokens.radiusLg),
      ),
      behavior: SnackBarBehavior.floating,
    ),
    // Sheets and dialogs use the page colour, so white or charcoal cards
    // inside them keep their edges.
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: muted,
      shape: RoundedRectangleBorder(
        side: BorderSide.none,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(FFTokens.radius2xl + 4),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        side: BorderSide.none,
        borderRadius: BorderRadius.circular(FFTokens.radius2xl + 4),
      ),
      titleTextStyle: const TextStyle(
        fontFamily: FFTokens.fontSans,
        color: onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
      contentTextStyle: const TextStyle(
        fontFamily: FFTokens.fontSans,
        color: muted,
        fontSize: 14,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return primary;
        return Colors.transparent;
      }),
      checkColor: WidgetStateProperty.all(Colors.white),
      side: const BorderSide(color: bord, width: 2),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.white;
        return muted;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return primary;
        return bord;
      }),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return primary;
        return bord;
      }),
    ),
  );
}

/// Shared shapes of the light system: every button and chip is a pill.
const OutlinedBorder _ffPill = StadiumBorder();

/// Button label: sentence case, semibold, no extra tracking.
const TextStyle _ffButtonLabel = TextStyle(
  fontFamily: FFTokens.fontSans,
  fontWeight: FontWeight.w600,
  fontSize: 15,
  letterSpacing: 0,
);

/// Text buttons sit beside other content, so they are a step smaller: at 320
/// wide and 2x text a long Swahili label still fits.
const TextStyle _ffTextButtonLabel = TextStyle(
  fontFamily: FFTokens.fontSans,
  fontWeight: FontWeight.w600,
  fontSize: 14,
  letterSpacing: 0,
);

/// Theme for the one Volt card on a screen (the member's active pass).
///
/// The card looks the same in light and dark mode: Volt fill, forest-ink
/// text (11.5:1), muted text 7.7:1, an ink primary button with white text,
/// and status badges as ink pills. Wrap the card in
/// `Theme(data: buildVoltCardTheme(), child: ...)` and build its content
/// with the inner context.
ThemeData buildVoltCardTheme() {
  const ink = FFTokens.ink;
  const inkMuted = Color(0xFF2F4A28); // 7.7:1 on Volt
  final base = buildLightSystemTheme();
  const inkPill = FFToneColors(
    bg: ink,
    fg: Colors.white,
    border: ink,
    dot: FFTokens.volt,
  );
  return base.copyWith(
    // On the lime card the primary button is forest with white text.
    // (styleFrom first: `merge` only fills what the first style leaves null.)
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ink,
        foregroundColor: Colors.white,
      ).merge(base.filledButtonTheme.style),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        side: const BorderSide(color: ink, width: 1.5),
      ).merge(base.outlinedButtonTheme.style),
    ),
    colorScheme: base.colorScheme.copyWith(
      surface: FFTokens.volt,
      onSurface: ink,
      onSurfaceVariant: inkMuted,
      primary: ink,
      onPrimary: Colors.white,
      outline: ink.withValues(alpha: 0.24),
      outlineVariant: ink.withValues(alpha: 0.16),
    ),
    textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
    extensions: <ThemeExtension<dynamic>>[
      FFToneTheme.light.copyWith(
        brand: inkPill,
        success: inkPill,
        neutral: inkPill,
        gray: inkPill,
      ),
    ],
  );
}
