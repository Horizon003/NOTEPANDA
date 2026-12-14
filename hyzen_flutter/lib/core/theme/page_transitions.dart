import 'package:flutter/material.dart';

import 'tokens.dart';

/// Each route owns an opaque canvas, including during its enter/exit motion.
/// Several screens intentionally use transparent Scaffolds for pastel surfaces;
/// fading those Scaffolds directly lets the previous screen's text show through.
class HyzenPageTransitions extends PageTransitionsBuilder {
  const HyzenPageTransitions();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 290);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 220);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final direction = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
    final eased = animation.drive(CurveTween(curve: HMotion.curve));
    final behind = secondaryAnimation.drive(CurveTween(curve: HMotion.curve));
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: MediaQuery.disableAnimationsOf(context) ? child : ClipRect(
        child: SlideTransition(
          position: behind.drive(Tween(begin: Offset.zero, end: Offset(-.035 * direction, 0))),
          child: FadeTransition(
            opacity: eased,
            child: SlideTransition(
              position: eased.drive(Tween(begin: Offset(.065 * direction, 0), end: Offset.zero)),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
