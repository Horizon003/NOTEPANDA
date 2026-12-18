import 'package:hyzen_pharmd/core/widgets/glass_sheet.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/workspace_icons.dart';

class ReaderTools {
  VoidCallback? search, zoomIn, zoomOut, pages;
  void run(String action, BuildContext context) {
    final callback = switch (action) {
      'search' => search,
      'pages' => pages,
      'in' => zoomIn,
      _ => zoomOut,
    };
    if (callback != null) {
      callback();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'This tool is available after a native PDF opens. Save offline for full PDF tools.',
        ),
      ),
    );
  }
}

class ReaderAction {
  const ReaderAction(
    this.label,
    this.icon,
    this.run, {
    this.group = 'File options',
  });
  final String label, group;
  final IconData icon;
  final VoidCallback run;
}

Future<void> showReaderActions(
  BuildContext context,
  List<ReaderAction> actions,
) => showGlassSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: Theme.of(context).colorScheme.surface,
  builder: (c) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * .85),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
        children: [
          for (var i = 0; i < actions.length; i++) ...[
            if (i == 0 || actions[i].group != actions[i - 1].group)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                child: Text(
                  actions[i].group,
                  style: Theme.of(c).textTheme.titleSmall,
                ),
              ),
            ListTile(
              leading: switch (controlGlyphForIcon(actions[i].icon)) {
                final glyph? => ControlIcon(glyph),
                null => Icon(actions[i].icon),
              },
              title: Text(actions[i].label),
              onTap: () {
                Navigator.pop(c);
                actions[i].run();
              },
            ),
          ],
        ],
      ),
    ),
  ),
);

/// Observes taps without joining the gesture arena, leaving native PDF pinch,
/// scrolling and long-press text selection intact.
class ReaderScaffold extends StatefulWidget {
  const ReaderScaffold({
    super.key,
    required this.title,
    required this.child,
    required this.actions,
    this.onShare,
    this.onDownload,
    this.downloadLabel = 'Download',
    this.downloadVerified = false,
    this.banner,
  });
  final String title;
  final Widget child;
  final List<ReaderAction> actions;
  final VoidCallback? onShare;
  final VoidCallback? onDownload;
  final String downloadLabel;
  final bool downloadVerified;
  final Widget? banner;
  @override
  State<ReaderScaffold> createState() => _ReaderScaffoldState();
}

class _ReaderScaffoldState extends State<ReaderScaffold> {
  bool _visible = true, _moved = false;
  final _pointers = <int>{};
  Offset? _down;
  Duration? _time;
  bool _asking = false;
  Future<void> _back() async {
    if (!_visible) {
      setState(() => _visible = true);
      return;
    }
    if (_asking) return;
    _asking = true;
    final close = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Close file?'),
        content: Text(
          widget.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep reading'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Close file'),
          ),
        ],
      ),
    );
    _asking = false;
    if (!mounted || close != true) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/pdf-studio');
    }
  }

  Widget _header(BuildContext context) {
    final theme = Theme.of(context);
    final back = _ReaderButton(
      label: 'Close preview',
      glyph: ControlGlyph.back,
      onTap: _back,
      showCircle: true,
    );
    final actions = DecoratedBox(
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        color: theme.colorScheme.surface.withValues(alpha: .74),
        shadows: const [
          BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ReaderButton(
            label: 'Share',
            glyph: ControlGlyph.share,
            onTap: widget.onShare,
          ),
          _ReaderButton(
            label: widget.downloadLabel,
            glyph: widget.downloadVerified ? null : ControlGlyph.download,
            icon: widget.downloadVerified ? Icons.check_rounded : null,
            onTap: widget.onDownload,
          ),
          _ReaderButton(
            label: 'File options',
            glyph: ControlGlyph.more,
            onTap: () => showReaderActions(context, widget.actions),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(6),
      child: LayoutBuilder(
        builder: (context, box) {
          final narrow =
              box.maxWidth < 190 + MediaQuery.textScalerOf(context).scale(80);
          final title = Tooltip(
            message: widget.title,
            child: Text(
              widget.title,
              maxLines: 1,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          );
          if (narrow) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [back, actions],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                  child: title,
                ),
              ],
            );
          }
          return Row(
            children: [
              back,
              const SizedBox(width: 8),
              Expanded(child: title),
              const SizedBox(width: 8),
              actions,
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _back();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: theme.brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: theme.colorScheme.surfaceContainerHighest,
          body: SafeArea(
            child: Stack(
              children: [
                Positioned.fill(
                  child: Listener(
                    key: const ValueKey('reader-page-surface'),
                    behavior: HitTestBehavior.translucent,
                    onPointerDown: (e) {
                      _pointers.add(e.pointer);
                      if (_pointers.length == 1) {
                        _down = e.position;
                        _time = e.timeStamp;
                        _moved = false;
                      } else {
                        _moved = true;
                      }
                    },
                    onPointerMove: (e) {
                      if (_down != null && (e.position - _down!).distance > 9) {
                        _moved = true;
                      }
                    },
                    onPointerCancel: (e) {
                      _pointers.remove(e.pointer);
                      _moved = true;
                    },
                    onPointerUp: (e) {
                      _pointers.remove(e.pointer);
                      if (!_moved &&
                          _pointers.isEmpty &&
                          _time != null &&
                          e.timeStamp - _time! <
                              const Duration(milliseconds: 220)) {
                        setState(() => _visible = !_visible);
                      }
                    },
                    child: RepaintBoundary(child: widget.child),
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    ignoring: !_visible,
                    child: AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 240),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) => SlideTransition(
                        position: Tween(
                          begin: const Offset(0, -1.05),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                      child: !_visible
                          ? null
                          : Padding(
                              padding: EdgeInsets.zero,
                              child: ClipRect(
                                child: BackdropFilter(
                                  filter: ui.ImageFilter.blur(
                                    sigmaX: 7,
                                    sigmaY: 7,
                                  ),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          theme.colorScheme.surface.withValues(
                                            alpha: .77,
                                          ),
                                          theme.colorScheme.surface.withValues(
                                            alpha: .54,
                                          ),
                                          theme.colorScheme.surface.withValues(
                                            alpha: .18,
                                          ),
                                        ],
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _header(context),
                                        if (widget.banner != null)
                                          widget.banner!,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReaderButton extends StatelessWidget {
  const _ReaderButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.glyph,
    this.showCircle = false,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final ControlGlyph? glyph;
  final bool showCircle;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: SizedBox.square(
      dimension: 48,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Center(
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: showCircle
                    ? Theme.of(context).colorScheme.surfaceContainerHigh
                    : Colors.transparent,
                shape: BoxShape.circle,
                boxShadow: showCircle
                    ? const [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: Opacity(
                  opacity: onTap == null ? .35 : 1,
                  child: glyph != null
                      ? ControlIcon(
                          glyph!,
                          size: 22,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Theme.of(context).colorScheme.onSurface
                              : const Color(0xFF25242A),
                        )
                      : Icon(
                          icon,
                          size: 18,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
