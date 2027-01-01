import 'package:hyzen_pharmd/core/widgets/spot.dart';
import 'package:flutter/services.dart';
import 'package:hyzen_pharmd/core/widgets/coach_pose.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/tokens.dart';

class StudyCoach extends StatefulWidget {
  const StudyCoach({
    super.key,
    required this.greeting,
    required this.progress,
    required this.now,
    required this.animate,
    required this.compact,
    required this.child,
  });
  final String greeting;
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
        if (ModalRoute.of(context)?.isCurrent != true ||
            !TickerMode.of(context)) {
          return;
        }
        final box = context.findRenderObject();
        if (box is! RenderBox ||
            !box.hasSize ||
            box.localToGlobal(Offset.zero).dy + box.size.height <= 0) {
          return;
        }
        HapticFeedback.selectionClick();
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
    final pct = (widget.progress * 100).floor();
    final messages = [
      if (pct >= 100) ...[
        ('Goal reached!', 4),
        ('Nice work!', 4),
        ('Take a break', 5),
      ] else ...[
        if (pct > 0)
          ('${100 - pct}% to go', 3)
        else
          (widget.greeting, hour < 12 ? 1 : 0),
        if (pct == 0) ('Try one page', 1),
        ('Test yourself', 3),
        ('Read a chapter', 3),
        ('Recall a fact', 2),
        if (pct > 0) ('Take a break', 5),
        ('Pick a topic', 2),
        if (pct > 0) ('Keep going!', 4),
        ('Review notes', 3),
        ('Stretch a little', 0),
        ('Focus time', 1),
      ],
    ];
    final (text, pose) = messages[page % messages.length];
    return LayoutBuilder(
      builder: (context, c) {
        final size = widget.compact ? 0.0 : math.min(116.0, c.maxWidth * .36);
        return Stack(
          alignment: Alignment.centerRight,
          children: [
            Positioned(
              right: 7,
              bottom: 0,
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
                        child: page == 0
                            ? CoachPose(pose, size: size)
                            : SceneArt(
                                [
                                  PandaScene.wave,
                                  pct >= 100
                                      ? PandaScene.done
                                      : PandaScene.encourage,
                                  PandaScene.write,
                                  PandaScene.present,
                                  PandaScene.hold,
                                  PandaScene.dusk,
                                  PandaScene.search,
                                  PandaScene.encourage,
                                  PandaScene.organize,
                                  PandaScene.headphones,
                                  PandaScene.wave,
                                ][(page - 1) % 11],
                                size: size,
                              ),
                      ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                17,
                widget.compact ? 16 : size + 15,
                17,
              ),
              child: widget.child,
            ),
            if (!widget.compact)
              Positioned(
                right: 7,
                top: 7,
                width: size,
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: HColors.primarySoft,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      child: AnimatedSwitcher(
                        duration: motion ? HMotion.medium : Duration.zero,
                        child: FittedBox(
                          key: ValueKey(text),
                          fit: BoxFit.scaleDown,
                          child: Text(
                            text,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: HColors.ink,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
