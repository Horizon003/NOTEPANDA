import 'package:flutter/material.dart';
import '../theme/tokens.dart';
import 'coach_pose.dart';

class StreakFlame extends StatelessWidget {
  const StreakFlame({super.key, this.size = 36});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      color: HColors.primary,
      shape: BoxShape.circle,
    ),
    child: Icon(
      Icons.local_fire_department_rounded,
      color: HColors.notebookYellow,
      size: size * .78,
    ),
  );
}

class StreakGrid extends CustomPainter {
  const StreakGrid();
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = HColors.ink.withValues(alpha: .075)
      ..strokeWidth = .8;
    for (double x = 4; x < size.width; x += HSpace.md) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    for (double y = 4; y < size.height; y += HSpace.md) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  @override
  bool shouldRepaint(StreakGrid oldDelegate) => false;
}

/// The date remains live text, independent of the mascot artwork.
class StreakDay extends StatelessWidget {
  const StreakDay({
    super.key,
    required this.date,
    required this.claimed,
    required this.today,
    required this.diameter,
  });
  final DateTime date;
  final bool claimed, today;
  final double diameter;
  @override
  Widget build(BuildContext context) {
    final d = diameter;
    final theme = Theme.of(context);
    final fullDate = MaterialLocalizations.of(context).formatFullDate(date);
    return Semantics(
      label: [
        fullDate,
        if (today) 'today',
        claimed ? 'claimed' : 'not claimed',
      ].join(', '),
      excludeSemantics: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox.square(
            dimension: d,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: AnimatedContainer(
                    duration: HMotion.duration(context),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: claimed
                          ? HColors.notebookYellow
                          : Colors.transparent,
                      border: today
                          ? Border.all(
                              color: claimed
                                  ? HColors.primary
                                  : HColors.notebookYellow,
                              width: 2,
                            )
                          : null,
                    ),
                  ),
                ),
                Positioned(
                  top: d * .065,
                  child: CoachPose(claimed ? 4 : 0, size: d * .75),
                ),
                Positioned(
                  top: d * .50,
                  child: Container(
                    width: d * .60,
                    height: d * .39,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(d * .14),
                      color: claimed
                          ? HColors.primary
                          : today
                          ? HColors.notebookYellow
                          : HColors.background,
                      border: Border.all(
                        color: HColors.primary.withValues(alpha: .18),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${date.day}',
                        style: TextStyle(
                          fontSize: d * .29,
                          height: 1,
                          fontWeight: FontWeight.w800,
                          color: claimed ? HColors.notebookYellow : HColors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
                for (final side in [-1, 1])
                  Align(
                    alignment: Alignment(side * .68, .33),
                    child: Transform.rotate(
                      angle: side * .55,
                      child: Container(
                        width: d * .15,
                        height: d * .21,
                        decoration: BoxDecoration(
                          color: HColors.primaryDeep,
                          borderRadius: BorderRadius.circular(d * .09),
                          border: Border.all(color: Colors.white30, width: .7),
                        ),
                      ),
                    ),
                  ),
                if (claimed)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: HColors.notebookYellow,
                      ),
                      child: Icon(
                        Icons.check_circle_rounded,
                        color: HColors.primary,
                        size: d * .32,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 3),
          Text(
            today
                ? 'Today'
                : const [
                    'Mon',
                    'Tue',
                    'Wed',
                    'Thu',
                    'Fri',
                    'Sat',
                    'Sun',
                  ][date.weekday - 1],
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: today || claimed ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
