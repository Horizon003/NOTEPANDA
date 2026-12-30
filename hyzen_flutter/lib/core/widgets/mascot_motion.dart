import 'package:hyzen_pharmd/core/widgets/coach_pose.dart';
import 'package:flutter/material.dart';
import '../theme/tokens.dart';

/// One finite reaction when the semantic state changes; no idle animation.
enum HyzenMascotState { welcome, peeking, studying, downloading, success }

class HyzenMascot extends StatelessWidget {
  const HyzenMascot({
    super.key,
    required this.state,
    this.size = 220,
    this.semanticLabel = 'NotePanda panda mascot',
    this.loop = true,
  });
  final HyzenMascotState state;
  final double size;
  final String semanticLabel;
  // Retained for callers that explicitly request a static pose.
  final bool loop;
  @override
  Widget build(BuildContext context) {
    final still =
        !loop ||
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.of(context);
    return Semantics(
      image: true,
      label: semanticLabel,
      child: SizedBox(
        width: size,
        height: size * 1.5,
        child: AnimatedSwitcher(
          duration: still ? Duration.zero : HMotion.medium,
          switchInCurve: HMotion.curve,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: animation.drive(
                Tween(begin: const Offset(0, .025), end: Offset.zero),
              ),
              child: child,
            ),
          ),
          child: CoachPose(
            const [1, 2, 3, 0, 4][state.index],
            size: size,
            key: ValueKey(state),
          ),
        ),
      ),
    );
  }
}
