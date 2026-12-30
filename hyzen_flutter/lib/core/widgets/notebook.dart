import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../theme/lumen.dart';
import '../theme/tokens.dart';
import 'streak_art.dart';

/// Local ink on yellow stays legible even against an OLED page.
class Notebook extends StatelessWidget {
  const Notebook({
    super.key,
    required this.child,
    this.onTap,
    this.radius = 24,
    this.padding = EdgeInsets.zero,
  });
  final Widget child;
  final VoidCallback? onTap;
  final double radius;
  final EdgeInsets padding;
  static final _ink = AppTheme.light();
  @override
  Widget build(BuildContext context) {
    final body = Padding(padding: padding, child: child);
    return Theme(
      data: _ink,
      child: Material(
        color: HColors.notebookYellow,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          painter: const StreakGrid(),
          child: onTap == null ? body : InkWell(onTap: onTap, child: body),
        ),
      ),
    );
  }
}

class NotebookMark extends StatelessWidget {
  const NotebookMark(this.icon, {super.key, this.size = 48});
  final IconData icon;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: glassLayer(HColors.background, size / 3),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          right: size * .14,
          bottom: size * .16,
          child: Container(
            width: size * .42,
            height: size * .42,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: HColors.notebookYellow,
            ),
          ),
        ),
        Icon(icon, color: HColors.ink, size: size * .61),
      ],
    ),
  );
}

AppBar notebookBar(
  BuildContext context, {
  required Widget title,
  Widget? leading,
  List<Widget>? actions,
}) => AppBar(
  title: title,
  leading: leading,
  actions: actions,
  backgroundColor: HColors.notebookYellow,
  surfaceTintColor: Colors.transparent,
  foregroundColor: HColors.ink,
  titleTextStyle: Theme.of(
    context,
  ).textTheme.titleLarge?.copyWith(color: HColors.ink),
  flexibleSpace: const CustomPaint(
    painter: StreakGrid(),
    child: SizedBox.expand(),
  ),
  iconTheme: const IconThemeData(color: HColors.ink),
  actionsIconTheme: const IconThemeData(color: HColors.ink),
);
