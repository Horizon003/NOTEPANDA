import 'dart:async';
import 'package:flutter/material.dart';

/// Short cues with idle time between them. Avoid ticking hidden routes.
class Rhythm extends StatefulWidget {
  const Rhythm({
    super.key,
    required this.child,
    this.shift = false,
    this.effect,
  });
  final Widget child;
  final bool shift;
  final Widget Function(double, Widget)? effect;
  @override
  State<Rhythm> createState() => _RhythmState();
}

class _RhythmState extends State<Rhythm> with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );
  Timer? timer;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    timer?.cancel();
    if (MediaQuery.disableAnimationsOf(context) || !TickerMode.of(context)) {
      motion.reset();
      return;
    }
    timer = Timer.periodic(
      Duration(milliseconds: widget.effect == null ? 2400 : 5100),
      (_) => motion.forward(from: 0),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: motion,
    child: widget.child,
    builder: (_, child) {
      if (widget.effect != null) return widget.effect!(motion.value, child!);
      final t = Curves.easeInOut.transform(1 - (2 * motion.value - 1).abs());
      return widget.shift
          ? Transform.translate(offset: Offset(4 * t, 0), child: child)
          : Transform.scale(scale: 1 + .09 * t, child: child);
    },
  );
}
