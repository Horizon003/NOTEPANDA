import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

/// Milestone colours follow the bronze, gold, diamond, ruby, ultimate and mythic tiers.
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
          if (index >= 10 && index < 16)
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const [
                  Color(0xFFD6955B),
                  Color(0xFFFFDA53),
                  Color(0xFF75DBF4),
                  Color(0xFFFF7785),
                  Color(0xFFC6A2FF),
                  Color(0xFF57D4B4),
                ][index - 10].withValues(alpha: .30),
              ),
              child: Image.asset(
                'assets/mascot/trophy.webp',
                width: size,
                height: size,
                cacheWidth: 384,
                excludeFromSemantics: true,
              ),
            )
          else
            Center(
              child: Icon(
                index == 3 ? Iconsax.flash_copy : Iconsax.medal_star_copy,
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
