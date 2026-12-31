import 'package:hyzen_pharmd/core/widgets/spot.dart';
import '../../../core/widgets/notebook.dart';
import '../../../core/widgets/streak_art.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/panda_icon.dart';

enum WorkspaceAction {
  word('Word Document', PandaMark.word),
  slides('PowerPoint Presentation', PandaMark.slides),
  open('Open a file', PandaMark.import),
  split('Split PDF', PandaMark.split),
  merge('Merge PDFs', PandaMark.merge),
  organize('Organize pages', PandaMark.organize),
  reorder('Reorder pages', PandaMark.reorder),
  rotate('Rotate pages', PandaMark.rotate),
  extract('Extract pages', PandaMark.extract),
  delete('Delete pages', PandaMark.trash),
  crop('Crop pages', PandaMark.crop),
  annotate('Annotate PDF', PandaMark.annotate),
  highlight('Highlight PDF', PandaMark.highlight),
  addText('Add text annotations', PandaMark.addText),
  compress('Compress PDF', PandaMark.compress),
  protect('Protect PDF', PandaMark.protect),
  images('Images to PDF', PandaMark.images),
  toImages('PDF to images', PandaMark.toImages),
  ocr('Recognize text', PandaMark.ocr),
  convert('PDF to text or Word', PandaMark.word),
  gallery('Scan from gallery', PandaMark.scan);

  const WorkspaceAction(this.label, this.icon);
  final String label;
  final PandaMark icon;
  IconData get symbol => switch (this) {
    WorkspaceAction.word => Iconsax.document_text_copy,
    WorkspaceAction.slides => Iconsax.presention_chart_copy,
    WorkspaceAction.open => Iconsax.folder_open_copy,
    WorkspaceAction.split => Iconsax.scissor_copy,
    WorkspaceAction.merge => Iconsax.layer_copy,
    WorkspaceAction.organize => Iconsax.category_2_copy,
    WorkspaceAction.reorder => Iconsax.arrange_square_copy,
    WorkspaceAction.rotate => Iconsax.rotate_right_copy,
    WorkspaceAction.extract => Iconsax.document_forward_copy,
    WorkspaceAction.delete => Iconsax.trash_copy,
    WorkspaceAction.crop => Iconsax.crop_copy,
    WorkspaceAction.annotate => Iconsax.pen_tool_2_copy,
    WorkspaceAction.highlight => Iconsax.brush_2_copy,
    WorkspaceAction.addText => Iconsax.text_copy,
    WorkspaceAction.compress => Iconsax.arrow_swap_horizontal_copy,
    WorkspaceAction.protect => Iconsax.shield_tick_copy,
    WorkspaceAction.images => Iconsax.gallery_import_copy,
    WorkspaceAction.toImages => Iconsax.gallery_export_copy,
    WorkspaceAction.ocr => Iconsax.scan_copy,
    WorkspaceAction.convert => Iconsax.convert_copy,
    WorkspaceAction.gallery => Iconsax.gallery_add_copy,
  };
  bool get isCreation => this == word || this == slides;
}

/// The gap is measured radially, so it stays constant from top to bottom.
/// A small tangent arc joins each inner cutout to the straight top and bottom.
class WorkspaceWing extends CustomClipper<Path> {
  const WorkspaceWing(this.right, this.angle, {this.expansion = 0});
  final bool right;
  final double angle, expansion;

  @override
  Path getClip(Size size) {
    final w = size.width, h = size.height;
    final outer = math.min(
      math.min(h / 2, w / 3),
      lerpDouble(23, 28, expansion)!,
    );
    final theta = angle * (1 - expansion);
    if (theta < .001) {
      return Path()..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(outer)),
      );
    }
    final fillet = lerpDouble(10, outer, expansion)!;
    final radius = (h / 2 - fillet) / math.sin(theta);
    final inset = fillet * math.cos(theta);
    final curve = Path()
      ..moveTo(outer, 0)
      ..lineTo(w - inset, 0)
      ..arcTo(
        Rect.fromCircle(center: Offset(w - inset, fillet), radius: fillet),
        -math.pi / 2,
        math.pi / 2 - theta,
        false,
      )
      ..arcTo(
        Rect.fromCircle(
          center: Offset(w + radius * math.cos(theta), h / 2),
          radius: radius,
        ),
        -math.pi + theta,
        -2 * theta,
        false,
      )
      ..arcTo(
        Rect.fromCircle(center: Offset(w - inset, h - fillet), radius: fillet),
        theta,
        math.pi / 2 - theta,
        false,
      )
      ..lineTo(outer, h)
      ..arcToPoint(Offset(0, h - outer), radius: Radius.circular(outer))
      ..lineTo(0, outer)
      ..arcToPoint(Offset(outer, 0), radius: Radius.circular(outer))
      ..close();
    if (!right) return curve;
    return curve.transform(
      (Matrix4.diagonal3Values(-1, 1, 1)..setTranslationRaw(w, 0, 0)).storage,
    );
  }

  @override
  bool shouldReclip(WorkspaceWing oldClipper) =>
      right != oldClipper.right ||
      angle != oldClipper.angle ||
      expansion != oldClipper.expansion;
}

class WorkspaceActions extends StatefulWidget {
  const WorkspaceActions({
    super.key,
    required this.onScan,
    required this.onAction,
  });
  final VoidCallback onScan;
  final ValueChanged<WorkspaceAction> onAction;
  @override
  State<WorkspaceActions> createState() => _WorkspaceActionsState();
}

class _WorkspaceActionsState extends State<WorkspaceActions> {
  bool _opening = false;
  Future<void> _panel(
    BuildContext anchor,
    bool files,
    double angle,
    Color fill,
  ) async {
    if (_opening) return;
    _opening = true;
    FocusManager.instance.primaryFocus?.unfocus();
    final navigator = Navigator.of(context, rootNavigator: true);
    final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
    final box = anchor.findRenderObject()! as RenderBox;
    final start = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final route = RawDialogRoute<WorkspaceAction>(
      barrierColor: Colors.transparent,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: reduce
          ? Duration.zero
          : const Duration(milliseconds: 360),
      pageBuilder: (context, animation, _) => _PanelContents(files: files),
      transitionBuilder: (context, animation, _, child) {
        final t = reduce
            ? 1.0
            : Curves.easeInOutCubicEmphasized.transform(animation.value);
        final scheme = Theme.of(context).colorScheme;
        final safe = MediaQuery.paddingOf(context);
        final view = MediaQuery.sizeOf(context);
        final available = Rect.fromLTRB(
          safe.left + 12,
          safe.top + 12,
          view.width - safe.right - 12,
          view.height - safe.bottom - 12,
        );
        final width = math.min(available.width, 480.0);
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final height = math.min(
          available.height,
          files ? 210.0 * scale.clamp(1.0, 2.4) + 30.0 : 680.0,
        );
        final end = Rect.fromLTWH(
          available.center.dx - width / 2,
          start.top.clamp(
            available.top,
            math.max(available.top, available.bottom - height),
          ),
          width,
          height,
        );
        final rect = Rect.lerp(start, end, t)!;
        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: BackdropFilter(
                  enabled: !reduce && t > 0,
                  filter: ImageFilter.blur(sigmaX: 5 * t, sigmaY: 5 * t),
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: .24 * t),
                  ),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: rect,
              child: PhysicalShape(
                clipper: WorkspaceWing(files, angle, expansion: t),
                clipBehavior: Clip.antiAlias,
                color: Color.lerp(fill, scheme.surface, t)!,
                shadowColor: Colors.black38,
                elevation: 14 * t,
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth: width,
                  maxWidth: width,
                  minHeight: height,
                  maxHeight: height,
                  child: Opacity(
                    opacity: ((t - .48) / .52).clamp(0.0, 1.0),
                    child: IgnorePointer(ignoring: t < .75, child: child),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    try {
      final result = await navigator.push(route);
      await route.completed;
      if (mounted && result != null) widget.onAction(result);
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 540),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final scheme = Theme.of(context).colorScheme;
          final font = MediaQuery.textScalerOf(context).scale(14);
          final short = MediaQuery.sizeOf(context).height < 525 && width >= 420;
          final diameter = math
              .max(short ? 62.0 : width * .22, font * 1.25 + 36)
              .clamp(56.0, 84.0);
          final band = diameter - 6;
          final radius = diameter / 2 + 5;
          final theta = math.asin((band / 2 - 10) / (radius + 10));
          final wing = width / 2 - radius * math.cos(theta);
          final indent = radius * (1 - math.cos(theta));
          const fill = HColors.notebookYellow;
          Widget side(bool files) {
            final label = files ? 'Create' : 'Tools';

            const ink = HColors.ink;
            final space = wing - indent - 12;
            final labelStyle = Theme.of(context).textTheme.titleMedium!
                .copyWith(
                  fontSize: HType.body,
                  fontWeight: FontWeight.w600,
                  color: ink,
                  height: 1.2,
                );
            final measure = TextPainter(
              text: TextSpan(text: label, style: labelStyle),
              textScaler: TextScaler.linear(font / 14),
              textDirection: Directionality.of(context),
            )..layout();
            final compact = space < measure.width.ceil() + 38;
            measure.dispose();
            final icon = NotebookMark(
              files ? Iconsax.document_upload_copy : Iconsax.setting_4_copy,
              size: compact ? 22 : 30,
            );
            final text = Text(
              label,
              maxLines: 1,
              textScaler: TextScaler.linear(
                math.max(1.0, math.min(font, space / 2.6)) / 14,
              ),
              style: labelStyle,
            );
            return SizedBox(
              width: wing,
              height: band,
              child: Builder(
                builder: (anchor) => ClipPath(
                  clipper: WorkspaceWing(files, theta),
                  child: Material(
                    color: fill,
                    child: CustomPaint(
                      painter: const StreakGrid(),
                      child: InkWell(
                        key: ValueKey(
                          files ? 'workspace-files' : 'workspace-tools',
                        ),
                        onTap: () => _panel(anchor, files, theta, fill),
                        child: Semantics(
                          button: true,
                          label: label,
                          excludeSemantics: true,
                          child: Padding(
                            padding: EdgeInsets.only(
                              left: files ? indent : 0,
                              right: files ? 0 : indent,
                            ),
                            child: Center(
                              child: !compact
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        icon,
                                        const SizedBox(width: 8),
                                        text,
                                      ],
                                    )
                                  : space >= 42 && font * 1.25 + 28 <= band
                                  ? Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        icon,
                                        const SizedBox(height: 2),
                                        text,
                                      ],
                                    )
                                  : Tooltip(message: label, child: icon),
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

          return SizedBox(
            width: width,
            height: diameter,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(left: 0, child: side(false)),
                Positioned(right: 0, child: side(true)),
                SizedBox.square(
                  dimension: diameter,
                  child: Tooltip(
                    message: 'Scan document',
                    child: Material(
                      elevation: 3,
                      shadowColor: scheme.shadow.withValues(alpha: .32),
                      color: scheme.primaryFixed,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        key: const ValueKey('workspace-scan'),
                        onTap: () {
                          HapticFeedback.lightImpact();
                          widget.onScan();
                        },
                        child: Center(
                          child: PandaIcon(
                            PandaMark.plus,
                            size: diameter * .48,
                            color: scheme.onPrimaryFixed,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _PanelContents extends StatelessWidget {
  const _PanelContents({required this.files});
  final bool files;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final items = WorkspaceAction.values
        .where((item) => item.isCreation == files)
        .toList();
    return Material(
      color: Colors.transparent,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 8, 10, 4),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      files ? 'Create a file' : 'Document tools',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  constraints: const BoxConstraints(
                    minHeight: 48,
                    minWidth: 48,
                  ),
                  onPressed: () => Navigator.pop(context),
                  icon: const PandaIcon(PandaMark.close, size: 20),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: c.outlineVariant),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 14),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final action = items[index];
                return ListTile(
                  key: ValueKey('workspace-action-${action.name}'),
                  minTileHeight: files ? 70 : 54,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  leading: Notebook(
                    radius: 14,
                    padding: const EdgeInsets.all(8),
                    child: switch (action) {
                      WorkspaceAction.word => const SpotArt(
                        Spot.document,
                        size: 32,
                      ),
                      WorkspaceAction.slides => const SpotArt(
                        Spot.presentation,
                        size: 32,
                      ),
                      WorkspaceAction.open => const SpotArt(
                        Spot.folder,
                        size: 32,
                      ),
                      WorkspaceAction.ocr => const SpotArt(Spot.scan, size: 32),
                      _ => Icon(action.symbol, color: HColors.ink, size: 22),
                    },
                  ),
                  title: Text(action.label, style: theme.textTheme.titleMedium),
                  trailing: files
                      ? const Icon(Iconsax.arrow_right_3_copy)
                      : null,
                  onTap: () => Navigator.pop(context, action),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
