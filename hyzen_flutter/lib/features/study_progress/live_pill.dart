import 'package:flutter/services.dart';
import 'dart:ui' show DisplayFeatureType;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/coach_pose.dart';
import 'study_tracker.dart';

/// Conservative in-app indicator. Android notifications are independent.
bool supportsReadingPill(MediaQueryData media) {
  if (media.orientation != Orientation.portrait || media.viewPadding.top <= 0) {
    return false;
  }
  final holes = media.displayFeatures
      .where((e) => e.type == DisplayFeatureType.cutout)
      .toList();
  if (holes.length != 1) return false;
  final r = holes.single.bounds;
  return r.width >= 6 &&
      r.width <= 88 &&
      r.height >= 6 &&
      r.height <= 48 &&
      r.bottom <= media.viewPadding.top + 2 &&
      (r.center.dx - media.size.width / 2).abs() <= 6;
}

final _promotion = FutureProvider.autoDispose<bool>((ref) async {
  final listener = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(listener.dispose);
  try {
    return await const MethodChannel(
          'com.hyzen.pharmd/study',
        ).invokeMethod<bool>('promotionAvailable') ==
        true;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
});

class ReadingActivity extends ConsumerWidget {
  const ReadingActivity({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!supportsReadingPill(MediaQuery.of(context)) ||
        !ref.watch(boolPrefProvider('pref_live_timer'))) {
      return const SizedBox.shrink();
    }
    final seconds = ref.watch(
      studyTrackerProvider.select((s) => s.liveSeconds),
    );
    if (seconds == null ||
        ref.watch(_promotion).valueOrNull != true ||
        MediaQuery.sizeOf(context).height < 440) {
      return const SizedBox.shrink();
    }
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: LivePill(seconds: seconds, countdown: false),
      ),
    );
  }
}

class LivePill extends StatefulWidget {
  const LivePill({super.key, required this.seconds, this.countdown = true});
  final int seconds;
  final bool countdown;
  @override
  State<LivePill> createState() => _LivePillState();
}

class _LivePillState extends State<LivePill>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1450),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || !TickerMode.of(context)) {
      controller.stop();
    } else if (!controller.isAnimating) {
      controller.repeat();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String two(int n) => n.toString().padLeft(2, '0');
    final span = Duration(seconds: widget.seconds);
    final time =
        '${span.inDays > 0 ? "${span.inDays}d " : ""}${two(span.inHours % 24)}:${two(span.inMinutes % 60)}:${two(span.inSeconds % 60)}';
    return Semantics(
      label: '${widget.countdown ? "Time left" : "Reading time"} $time',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: const ShapeDecoration(
          color: HColors.darkBackground,
          shape: StadiumBorder(side: BorderSide(color: HColors.darkSurfaceAlt)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: [
              const CoachPose(0, size: 38),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'NotePanda',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: HType.caption,
                      decoration: TextDecoration.none,
                      color: HColors.darkInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  RepaintBoundary(
                    child: CustomPaint(
                      size: const Size(60, 14),
                      painter: _Wave(controller),
                    ),
                  ),
                ],
              ),
              Text(
                time,
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w600,
                  fontSize: HType.body,
                  decoration: TextDecoration.none,
                  color: HColors.notebookYellow,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Wave extends CustomPainter {
  _Wave(this.phase) : super(repaint: phase);
  final Animation<double> phase;
  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint()
      ..color = HColors.notebookYellow
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 15; i++) {
      final x = (i + .5) * size.width / 15;
      final amplitude =
          1 + 4 * (.5 + .5 * math.sin(i * .75 - phase.value * 2 * math.pi));
      canvas.drawLine(
        Offset(x, 7 - amplitude),
        Offset(x, 7 + amplitude),
        brush,
      );
    }
  }

  @override
  bool shouldRepaint(_Wave old) => old.phase != phase;
}
