import 'lumen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'tokens.dart';
import 'page_transitions.dart';

/// The original light palette and the companion dark document surfaces.
class AppTheme {
  AppTheme._();
  static const fontFamily = 'Manrope';
  static const displayFamily = 'Unbounded';
  static TextTheme _text(Color ink, Color muted) {
    TextStyle type(
      double size,
      FontWeight weight, {
      Color? color,
      double height = 1.4,
    }) => TextStyle(
      fontFamily: size >= 20 ? displayFamily : fontFamily,
      fontFamilyFallback: size >= 20 ? const [fontFamily] : null,
      fontSize: size,
      fontWeight: size >= 20 ? FontWeight.w700 : weight,
      color: color ?? ink,
      height: height,
    );
    return TextTheme(
      displayLarge: type(HType.display, FontWeight.w700, height: 1.1),
      displayMedium: type(HType.display, FontWeight.w600, height: 1.15),
      displaySmall: type(HType.display, FontWeight.w600, height: 1.18),
      headlineLarge: type(HType.display, FontWeight.w600, height: 1.2),
      headlineMedium: type(HType.display, FontWeight.w700, height: 1.22),
      headlineSmall: type(20, FontWeight.w600, height: 1.3),
      titleLarge: type(20, FontWeight.w700),
      titleMedium: type(16, FontWeight.w600),
      titleSmall: type(HType.body, FontWeight.w500),
      bodyLarge: type(16, FontWeight.w500),
      bodyMedium: type(16, FontWeight.w500, height: 1.5),
      bodySmall: type(14, FontWeight.w500, color: muted),
      labelLarge: type(HType.body, FontWeight.w600),
      labelMedium: type(14, FontWeight.w500, color: muted),
      labelSmall: type(14, FontWeight.w500, color: muted),
    );
  }

  // Keep fills and their labels paired. Plain text and status actions
  // retain separate contrast-safe roles on paper and dark surfaces.
  static ButtonStyle _action(
    ColorScheme scheme,
    TextTheme text, {
    bool outlined = false,
  }) => FilledButton.styleFrom(
    minimumSize: const Size(0, HLayout.touchTarget),
    padding: const EdgeInsets.symmetric(
      horizontal: HSpace.md,
      vertical: HSpace.xs,
    ),
    tapTargetSize: MaterialTapTargetSize.padded,
    foregroundColor: outlined ? scheme.onSurface : scheme.onPrimaryFixed,
    backgroundColor: outlined ? Colors.transparent : scheme.primaryFixed,
    disabledBackgroundColor: outlined
        ? Colors.transparent
        : scheme.surfaceContainerHighest,
    disabledForegroundColor: scheme.onSurfaceVariant,
    textStyle: text.labelLarge,
    elevation: 0,
    shape: const StadiumBorder(),
  );

  static const _floatingAction = FloatingActionButtonThemeData(
    backgroundColor: HColors.notebookYellow,
    foregroundColor: HColors.primary,
    elevation: 1,
    shape: StadiumBorder(),
  );

  static ChipThemeData _chips(ColorScheme scheme, TextTheme text) =>
      ChipThemeData(
        backgroundColor: scheme.surfaceContainer,
        selectedColor: scheme.primaryFixed,
        secondarySelectedColor: scheme.primaryFixed,
        labelStyle: text.labelMedium!.copyWith(
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.onPrimaryFixed
                : scheme.onSurface,
          ),
        ),
        secondaryLabelStyle: text.labelMedium!.copyWith(
          color: scheme.onPrimaryFixed,
        ),
        checkmarkColor: scheme.onPrimaryFixed,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      );

  static ThemeData light([Color seed = HColors.primary]) {
    const ink = HColors.ink, muted = HColors.ink2;
    final text = _text(ink, muted);
    const scheme = ColorScheme.light(
      primary: HColors.primary,
      onPrimary: Colors.white,
      primaryContainer: HColors.primarySoft,
      primaryFixed: HColors.notebookYellow,
      onPrimaryFixed: HColors.primary,
      onPrimaryContainer: ink,
      secondary: HColors.ink2,
      onSecondary: Colors.white,
      secondaryContainer: HColors.surfaceAlt,
      onSecondaryContainer: ink,
      tertiary: HColors.lectures,
      onTertiary: Colors.white,
      tertiaryContainer: HColors.pink,
      onTertiaryContainer: ink,
      surface: HColors.surface,
      onSurface: ink,
      onSurfaceVariant: muted,
      surfaceContainerLowest: HColors.background,
      surfaceContainerLow: HColors.surface,
      surfaceContainer: HColors.surfaceAlt,
      surfaceContainerHigh: Color(0xFFEFECE5),
      surfaceContainerHighest: Color(0xFFE6E2DA),
      surfaceTint: Colors.transparent,
      outline: HColors.outlineStrong,
      outlineVariant: HColors.outline,
      error: HColors.error,
      onError: Colors.white,
      inverseSurface: HColors.ink,
      onInverseSurface: Colors.white,
    );
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(HRadius.md),
      borderSide: const BorderSide(color: HColors.outline),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      fontFamily: fontFamily,
      sliderTheme: lumenSlider(scheme),
      textTheme: text,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: HColors.background,
      iconTheme: const IconThemeData(size: HLayout.icon, color: ink),
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: ink,
        titleTextStyle: text.titleLarge,
        systemOverlayStyle: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HRadius.lg),
          side: const BorderSide(color: HColors.outline),
        ),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: HSpace.md,
          vertical: 4,
        ),
        minLeadingWidth: 36,
        horizontalTitleGap: 12,
        minVerticalPadding: 8,
        iconColor: ink,
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodyMedium,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: const BorderSide(color: ink, width: 1.2),
        ),
        errorBorder: border.copyWith(
          borderSide: const BorderSide(color: HColors.error),
        ),
        focusedErrorBorder: border.copyWith(
          borderSide: const BorderSide(color: HColors.error),
        ),
        hintStyle: text.bodyMedium?.copyWith(color: muted),
        labelStyle: text.bodyMedium,
        floatingLabelStyle: text.labelMedium,
        errorStyle: text.bodySmall?.copyWith(color: HColors.error),
        prefixIconColor: ink,
        suffixIconColor: muted,
      ),
      filledButtonTheme: FilledButtonThemeData(style: _action(scheme, text)),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: _action(scheme, text),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: _action(scheme, text, outlined: true).copyWith(
          side: const WidgetStatePropertyAll(
            BorderSide(color: HColors.outlineStrong),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ink,
          minimumSize: const Size(0, HLayout.touchTarget),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          tapTargetSize: MaterialTapTargetSize.padded,
          textStyle: text.labelLarge,
          shape: const StadiumBorder(),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(HLayout.touchTarget),
          iconSize: 18,
          padding: const EdgeInsets.all(8),
          tapTargetSize: MaterialTapTargetSize.padded,
          foregroundColor: ink,
          shape: const CircleBorder(),
        ),
      ),
      floatingActionButtonTheme: _floatingAction,
      chipTheme: _chips(scheme, text),
      tabBarTheme: TabBarThemeData(
        labelColor: ink,
        unselectedLabelColor: muted,
        indicatorColor: ink,
        dividerColor: HColors.outline,
        labelStyle: text.labelLarge,
        unselectedLabelStyle: text.labelMedium,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ink,
        linearTrackColor: Color(0x55FFFFFF),
        circularTrackColor: HColors.surfaceAlt,
      ),
      dividerTheme: const DividerThemeData(
        color: HColors.outline,
        space: 1,
        thickness: .8,
      ),
      dialogTheme: DialogThemeData(
        // White frosted surfaces keep every prompt readable while allowing a
        // hint of the soft page gradient to show through at the edges.
        backgroundColor: const Color(0xF4FFFFFF),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: const Color(0x24121216),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyLarge,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        modalBackgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: HyzenPageTransitions(),
          TargetPlatform.iOS: HyzenPageTransitions(),
        },
      ),
    );
  }

  static ThemeData dark([Color seed = HColors.primary]) {
    const scheme = ColorScheme.dark(
      primary: HColors.darkPrimary,
      primaryFixed: HColors.notebookYellow,
      onPrimaryFixed: HColors.primary,
      onPrimary: Color(0xFF242421),
      primaryContainer: Color(0xFF403923),
      onPrimaryContainer: Color(0xFFFFE68A),
      secondary: Color(0xFFFFE68A),
      onSecondary: Color(0xFF242421),
      secondaryContainer: Color(0xFF313136),
      onSecondaryContainer: Color(0xFFF5F4EE),
      surface: HColors.darkSurface,
      onSurface: HColors.darkInk,
      onSurfaceVariant: HColors.darkInk2,
      surfaceContainerLowest: HColors.darkBackground,
      surfaceContainerLow: Color(0xFF1D1D21),
      surfaceContainer: HColors.darkSurfaceAlt,
      surfaceContainerHigh: Color(0xFF35353B),
      surfaceContainerHighest: Color(0xFF404047),
      surfaceTint: Colors.transparent,
      outline: Color(0xFFBDBCC4),
      outlineVariant: HColors.darkDivider,
      inverseSurface: Color(0xFFFFF7EA),
      onInverseSurface: Color(0xFF1B1922),
    );
    final base = light(seed);
    final text = _text(scheme.onSurface, scheme.onSurfaceVariant);
    final input = OutlineInputBorder(
      borderRadius: BorderRadius.circular(HRadius.md),
      borderSide: BorderSide(color: scheme.outlineVariant),
    );
    return ThemeData(
      brightness: Brightness.dark,
      splashFactory: InkRipple.splashFactory,
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      sliderTheme: lumenSlider(scheme),
      textTheme: text.copyWith(
        bodySmall: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
      scaffoldBackgroundColor: scheme.surfaceContainerLowest,
      canvasColor: scheme.surfaceContainerLowest,
      iconTheme: IconThemeData(color: scheme.onSurface, size: HLayout.icon),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        titleTextStyle: text.titleLarge,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        hintStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        contentPadding: base.inputDecorationTheme.contentPadding,
        enabledBorder: input,
        border: input,
        focusedBorder: input.copyWith(
          borderSide: BorderSide(color: scheme.primary, width: 1.3),
        ),
      ),
      listTileTheme: base.listTileTheme.copyWith(
        iconColor: scheme.onSurface,
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(style: _action(scheme, text)),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: _action(scheme, text),
      ),
      floatingActionButtonTheme: _floatingAction,
      chipTheme: _chips(scheme, text),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: text.labelLarge,
        ),
      ),
      cardTheme: base.cardTheme.copyWith(color: scheme.surface),
      dividerTheme: base.dividerTheme.copyWith(color: scheme.outlineVariant),
      bottomSheetTheme: base.bottomSheetTheme.copyWith(
        backgroundColor: scheme.surface,
        modalBackgroundColor: scheme.surface,
      ),
      pageTransitionsTheme: base.pageTransitionsTheme,
    );
  }
}
