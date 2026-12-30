import 'package:flutter/material.dart';

/// Equal square cells, ordered left to right, then top to bottom.
class CoachPose extends StatelessWidget {
  const CoachPose(this.pose, {super.key, required this.size, this.label})
    : assert(pose >= 0 && pose < 6);
  final int pose;
  final double size;
  final String? label;
  @override
  Widget build(BuildContext context) => Semantics(
    image: label != null,
    label: label,
    child: SizedBox.square(
      dimension: size,
      child: ClipRect(
        child: Stack(
          children: [
            Positioned(
              left: -(pose % 3) * size,
              top: -(pose ~/ 3) * size,
              width: size * 3,
              height: size * 2,
              child: Image.asset(
                'assets/mascot/coach.png',
                cacheWidth: 900,
                excludeFromSemantics: true,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
