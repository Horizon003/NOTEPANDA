import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/tokens.dart';

class StudyCoach extends StatefulWidget {
  const StudyCoach({
    super.key,
    required this.name,
    required this.progress,
    required this.now,
    required this.animate,
    required this.compact,
    required this.child,
  });
  final String name;
  final num progress;
  final DateTime now;
  final bool animate, compact;
  final Widget child;
  @override
  State<StudyCoach> createState() => _CoachState();
}

class _CoachState extends State<StudyCoach> {
  Timer? timer;
  int page = 0;
  bool motion = false;
  void configure() {
    motion =
        widget.animate &&
        TickerMode.of(context) &&
        !MediaQuery.disableAnimationsOf(context);
    if (!motion) {
      timer?.cancel();
      timer = null;
      return;
    }
    timer ??= Timer.periodic(const Duration(seconds: 9), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        setState(() => page++);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    configure();
  }

  @override
  void didUpdateWidget(StudyCoach oldWidget) {
    super.didUpdateWidget(oldWidget);
    configure();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hour = widget.now.hour;
    final name = widget.name.trim().isEmpty ? '' : ', ${widget.name.trim()}';
    final pct = (widget.progress * 100).floor();
    final messages = [
      if (hour < 5 || hour >= 21)
        ('Still up$name?', 5)
      else if (hour < 12)
        ('Good morning$name!', 1)
      else if (hour < 17)
        ('Good afternoon$name!', 0)
      else
        ('Good evening$name!', 5),
      ('How are you$name?', 1),
      if (pct >= 100)
        ('Goal reached!', 4)
      else if (pct > 0)
        ('${100 - pct}% to go!', 4)
      else
        ('Ready to start?', 3),
      ('One page at a time', 3),
      ('What’s next$name?', 2),
      ('Try a quick quiz', 0),
      ('Time for a stretch?', 5),
      ('Pick a topic', 2),
      ('You’ve got this!', 4),
      ('Review your notes', 3),
      ('Take a deep breath', 0),
      ('Let’s focus$name!', 1),
    ];
    final (text, pose) = messages[page % messages.length];
    return LayoutBuilder(
      builder: (context, c) {
        final size = widget.compact ? 0.0 : math.min(138.0, c.maxWidth * .38);
        return Stack(
          alignment: Alignment.centerRight,
          children: [
            Positioned(
              right: 6,
              bottom: 21,
              child: SizedBox.square(
                key: const ValueKey('home-hero-art'),
                dimension: size,
                child: size == 0
                    ? null
                    : TweenAnimationBuilder<double>(
                        key: ValueKey(page),
                        duration: motion
                            ? const Duration(milliseconds: 650)
                            : Duration.zero,
                        tween: Tween(begin: 0, end: 1),
                        builder: (_, v, child) => Transform.rotate(
                          angle: .12 * math.sin(v * math.pi * 3) * (1 - v),
                          child: child,
                        ),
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
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, size + 8, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: HColors.primary,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 7,
                        ),
                        child: AnimatedSwitcher(
                          duration: motion ? HMotion.medium : Duration.zero,
                          child: Text(
                            text,
                            key: ValueKey(text),
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(color: HColors.darkInk),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                widget.child,
              ],
            ),
          ],
        );
      },
    );
  }
}
