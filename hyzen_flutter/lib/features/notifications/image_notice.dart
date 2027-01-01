import 'notice_canvas.dart';
import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../academics/domain/drive.dart';

final homeNoticeBellKey = GlobalKey(debugLabel: 'Home notification bell');

String noticeSource(String url) {
  final id = DriveLinks.fileId(url);
  if (id.isEmpty) return url;
  final key = Uri.parse(url.trim()).queryParameters['resourcekey'];
  return Uri.https('drive.google.com', '/thumbnail', {
    'id': id,
    'sz': 'w2048',
    if (key != null && key.isNotEmpty) 'resourcekey': key,
  }).toString();
}

class ImageNotice extends StatefulWidget {
  const ImageNotice({
    super.key,
    required this.url,
    required this.description,
    this.onShown,
    this.design,
    this.title = '',
    this.subtitle = '',
    this.closeTarget,
  });
  final String url, description, title, subtitle;
  final Map? design;
  final VoidCallback? onShown;
  final GlobalKey? closeTarget;
  @override
  State<ImageNotice> createState() => _ImageNoticeState();
}

class _ImageNoticeState extends State<ImageNotice> {
  final pictureKey = GlobalKey();
  Alignment closeAlignment = Alignment.center;
  int attempt = 0;
  bool closing = false, timedOut = false, loaded = false;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    start();
  }

  void start() {
    timer?.cancel();
    timer = Timer(const Duration(seconds: 20), () {
      if (mounted && !loaded) setState(() => timedOut = true);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void close() {
    if (closing) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      Navigator.pop(context);
      return;
    }
    final target = widget.closeTarget?.currentContext?.findRenderObject();
    final picture = pictureKey.currentContext?.findRenderObject();
    if (target is RenderBox &&
        target.hasSize &&
        picture is RenderBox &&
        picture.hasSize &&
        !picture.size.isEmpty) {
      final point = picture.globalToLocal(
        target.localToGlobal(target.size.center(Offset.zero)),
      );
      closeAlignment = Alignment(
        2 * point.dx / picture.size.width - 1,
        2 * point.dy / picture.size.height - 1,
      );
    }
    setState(() => closing = true);
  }

  double axis(String key) {
    final n = widget.design?[key];
    return n is num && n.isFinite ? n.clamp(-1, 1).toDouble() : 0;
  }

  Widget failure() => Material(
    borderRadius: BorderRadius.circular(24),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('This picture could not be loaded.'),
          Wrap(
            children: [
              TextButton(
                onPressed: () {
                  setState(() {
                    attempt++;
                    timedOut = false;
                  });
                  start();
                },
                child: const Text('Retry'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Dismiss'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => ClipRect(
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: AnimatedScale(
              key: pictureKey,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOutCubic,
              scale: closing ? 0 : 1,
              alignment: closeAlignment,
              onEnd: () {
                if (closing && mounted) Navigator.of(context).pop();
              },
              child: timedOut
                  ? failure()
                  : Image.network(
                      noticeSource(widget.url),
                      key: ValueKey(attempt),
                      fit: widget.design == null
                          ? BoxFit.contain
                          : BoxFit.cover,
                      alignment: Alignment(axis('x'), axis('y')),
                      semanticLabel: widget.description,
                      cacheWidth: 1440,
                      errorBuilder: (_, _, _) => failure(),
                      frameBuilder: (c, child, frame, sync) {
                        if (frame == null) {
                          return const SizedBox(
                            width: 172,
                            child: LinearProgressIndicator(
                              semanticsLabel: 'Loading announcement',
                            ),
                          );
                        }
                        if (!loaded) {
                          loaded = true;
                          timer?.cancel();
                          widget.onShown?.call();
                        }
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: widget.design == null
                                  ? child
                                  : NoticeCanvas(
                                      picture: child,
                                      design: widget.design!,
                                      title: widget.title,
                                      subtitle: widget.subtitle,
                                    ),
                            ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: IconButton.filled(
                                tooltip: 'Close announcement',
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.black87,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size.square(48),
                                ),
                                onPressed: close,
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
    ),
  );
}
