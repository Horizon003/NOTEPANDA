import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../academics/domain/drive.dart';

String noticeSource(String url) {
  final id = DriveLinks.fileId(url);
  return id.isEmpty
      ? url
      : 'https://drive.google.com/thumbnail?id=$id&sz=w2048';
}

class ImageNotice extends StatefulWidget {
  const ImageNotice({
    super.key,
    required this.url,
    required this.description,
    this.onShown,
  });
  final String url, description;
  final VoidCallback? onShown;
  @override
  State<ImageNotice> createState() => _ImageNoticeState();
}

class _ImageNoticeState extends State<ImageNotice> {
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
    setState(() => closing = true);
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
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOutCubic,
              scale: closing ? 0 : 1,
              alignment: Alignment.topRight,
              onEnd: () {
                if (closing && mounted) Navigator.of(context).pop();
              },
              child: timedOut
                  ? failure()
                  : Image.network(
                      noticeSource(widget.url),
                      key: ValueKey(attempt),
                      fit: BoxFit.contain,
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
                              child: child,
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
