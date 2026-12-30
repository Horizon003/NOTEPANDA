import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

/// Vector marks for rewards.
class RewardArt extends StatelessWidget {
  const RewardArt(
    this.index, {
    super.key,
    this.size = 48,
    this.claimed = false,
  });
  final int index;
  final double size;
  final bool claimed;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Center(
            child: Icon(
              index >= 10
                  ? Iconsax.cup_copy
                  : index == 3
                  ? Iconsax.flash_copy
                  : Iconsax.medal_star_copy,
              size: size * .86,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          if (claimed)
            Positioned.fill(child: CustomPaint(painter: _ClaimSash())),
        ],
      ),
    ),
  );
}

class _ClaimSash extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xffd14f50)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width * .23, size.height * .77),
      Offset(size.width * .77, size.height * .23),
      p,
    );
  }

  @override
  bool shouldRepaint(_ClaimSash old) => false;
}
