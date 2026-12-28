import 'package:flutter/material.dart';

/// NotePanda design tokens.
///
/// Reference-led pastel surfaces, geometric typography and charcoal controls.
/// Semantic status colors and document annotation ink remain meaningful.
class HColors {
  HColors._();
  static const focusInk = Color(0xFF282444);
  // Brand
  static const notebookYellow = Color(0xFFFFDA53);
  static const primary = Color(0xFF242421);
  static const primaryDeep = Color(0xFF20201E);
  static const primarySoft = Color(0xFFFFE68A);
  static const slate = Color(0xFF25252B);
  static const slateDeep = Color(0xFF17171C);
  static const teal = Color(0xFF66717B);
  static const mint = Color(0xFFDFEDE7);
  static const onPrimary = Colors.white;

  // Ink
  static const ink = Color(0xFF20201E);
  static const ink2 = Color(0xFF696963);
  static const ink3 = Color(0xFF6B6B66);

  // Surfaces (light)
  static const background = Color(0xFFFAF9F6);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceAlt = Color(0xFFF5EEE5);
  static const outline = Color(0xFFEAE8E2);
  static const outlineStrong = Color(0xFFC5C5CC);

  // Warm nude accents: confined to content surfaces, never text on pale ink.
  static const nudePeach = Color(0xFFF6E5D9);
  static const nudeSand = Color(0xFFFFE4CC);
  static const darkPeach = Color(0xFF49382D);

  static const lavender = Color(0xFFEAE5F6);
  static const blue = Color(0xFFE3ECFA);
  static const pink = Color(0xFFF2B3F2);
  static const apricot = Color(0xFFFFC568);
  static const sage = Color(0xFFB8DFCD);

  // Status
  static const success = Color(0xFF146442);
  static const warning = Color(0xFF815108);
  static const error = Color(0xFFC0392B);
  static const info = Color(0xFF64646F);

  // Dark
  static const darkBackground = Color(0xFF151412);
  static const darkSurface = Color(0xFF23211F);
  static const darkSurfaceAlt = Color(0xFF34302B);
  static const darkInk = Color(0xFFFFF9EF);
  static const darkInk2 = Color(0xFFD5CCC1);
  static const darkPrimary = Color(0xFFFFDA71);

  /// Restrained module accents – used on small icon badges only.
  static const notes = Color(0xFF487866);
  static const mcqs = Color(0xFF78629B);
  static const papers = Color(0xFF527692);
  static const special = Color(0xFF945E7F);
  static const lectures = Color(0xFF95693A);
}

/// Four-point rhythm; touch targets remain at least 48dp.
class HSpace {
  HSpace._();
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const xxxl = 48.0;
  static const screen = 16.0;
}

class HRadius {
  HRadius._();
  static const sm = 10.0;
  static const md = 20.0;
  static const lg = 26.0;
  static const xl = 32.0;
  static const pill = 999.0;
  static BorderRadius all(double r) => BorderRadius.circular(r);
}

/// Geometry shared by the app shell and Material controls (logical pixels).
class HLayout {
  HLayout._();
  static const touchTarget = 48.0;
  static const icon = 20.0;
  static const narrowPhone = 350.0;
  static const dockMaxWidth = 470.0;
  static const pageMaxWidth = 1080.0;
  static const dockBottomGap = 10.0;
}

class HMotion {
  HMotion._();
  static const fast = Duration(milliseconds: 160);
  static const medium = Duration(milliseconds: 240);
  static const slow = Duration(milliseconds: 320);
  static const curve = Cubic(0.22, 1, 0.36, 1);
  static Duration duration(BuildContext context, [Duration value = fast]) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : value;
}

class HShadow {
  HShadow._();
  static const soft = [
    BoxShadow(color: Color(0x0D1A1A1A), blurRadius: 4, offset: Offset(0, 1)),
  ];
  static const lifted = [
    BoxShadow(color: Color(0x161A1A1A), blurRadius: 12, offset: Offset(0, 4)),
  ];
  static const glow = [
    BoxShadow(color: Color(0x261C1C1E), blurRadius: 4, offset: Offset(0, 1)),
  ];
}

/// Quiet graphite hero gradient for selected surfaces only.
const hSlateGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF111111), Color(0xFF111111), Color(0xFF111111)],
  stops: [0, .62, 1],
);

/// Keep module colours legible on both opaque surface themes.
Color adaptiveAccent(BuildContext context, Color color) {
  final theme = Theme.of(context);
  if (color == HColors.primary ||
      color == HColors.primaryDeep ||
      color == HColors.notes) {
    return theme.colorScheme.primary;
  }
  if (color == HColors.primarySoft) return theme.colorScheme.primaryContainer;
  if (theme.brightness != Brightness.dark) return color;
  if (color == HColors.error) return theme.colorScheme.error;
  if (color == HColors.success) return const Color(0xFF8BD8B4);
  if (color == HColors.warning) return const Color(0xFFFFD58B);
  if (color == HColors.info) return theme.colorScheme.onSurfaceVariant;
  final hsl = HSLColor.fromColor(color);
  return hsl
      .withLightness(hsl.lightness < 0.68 ? 0.68 : hsl.lightness)
      .toColor();
}

BoxDecoration pageDecoration(BuildContext context) =>
    BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerLowest);

const hStudyGradient = LinearGradient(
  begin: Alignment.centerLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFB8DFCD), Color(0xFFDFE3AA), Color(0xFFF1DEB3)],
);
const hFocusGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFC0A5FC), Color(0xFFA995F1)],
);
const hLessonGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFFCD9EA), Color(0xFFF8C5DF)],
);

/// Preserve the module hue without putting light text on a pastel background.
Color studyTint(BuildContext context, Color tint) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.light
      ? tint
      : Color.alphaBlend(tint.withValues(alpha: .105), scheme.surface);
}

const darkStudyGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xff483226), Color(0xff302A25)],
);
