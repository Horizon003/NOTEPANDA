import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

/// Keep Material's drag, back, focus and barrier semantics. Blur belongs to
/// the barrier so the sheet stays crisp and the backdrop tracks dismissal.
Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool useRootNavigator = false,
  bool isScrollControlled = false,
  bool useSafeArea = false,
  bool? showDragHandle,
  Color? backgroundColor,
  ShapeBorder? shape,
  Clip? clipBehavior,
  BoxConstraints? constraints,
}) {
  final nav = Navigator.of(context, rootNavigator: useRootNavigator);
  final labels = MaterialLocalizations.of(context);
  final reduced = MediaQuery.disableAnimationsOf(context);
  return nav.push(
    _GlassRoute<T>(
      builder: builder,
      capturedThemes: InheritedTheme.capture(from: context, to: nav.context),
      barrierLabel: labels.scrimLabel,
      barrierOnTapHint: labels.scrimOnTapHint(labels.bottomSheetLabel),
      blur: !reduced && !MediaQuery.highContrastOf(context),
      sheetAnimationStyle: reduced
          ? AnimationStyle.noAnimation
          : const AnimationStyle(
              duration: Duration(milliseconds: 300),
              reverseDuration: Duration(milliseconds: 210),
            ),
      isScrollControlled: isScrollControlled,
      useSafeArea: useSafeArea,
      showDragHandle: showDragHandle,
      backgroundColor: backgroundColor,
      shape: shape,
      clipBehavior: clipBehavior,
      constraints: constraints,
    ),
  );
}

class _GlassRoute<T> extends ModalBottomSheetRoute<T> {
  _GlassRoute({
    required this.blur,
    required super.builder,
    required super.isScrollControlled,
    super.capturedThemes,
    super.barrierLabel,
    super.barrierOnTapHint,
    super.sheetAnimationStyle,
    super.useSafeArea,
    super.showDragHandle,
    super.backgroundColor,
    super.shape,
    super.clipBehavior,
    super.constraints,
  }) : super(
         modalBarrierColor: blur ? const Color(0x45201B36) : Colors.black54,
       );

  final bool blur;
  @override
  Widget buildModalBarrier() {
    final barrier = super.buildModalBarrier();
    if (!blur) return barrier;
    return AnimatedBuilder(
      animation: animation!,
      child: barrier,
      builder: (_, child) {
        final sigma = 6 * animation!.value;
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: child,
        );
      },
    );
  }
}
