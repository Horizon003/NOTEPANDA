import 'package:flutter/material.dart';
import '../theme/tokens.dart';
import 'panda_icon.dart';

class BrandGlyph extends StatelessWidget {
  const BrandGlyph(this.mark, {required this.size, super.key});
  final PandaMark mark;
  final double size;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: dark ? HColors.darkSurfaceAlt : HColors.primarySoft,
            borderRadius: BorderRadius.circular(size * .32),
          ),
          child: Center(
            child: PandaIcon(
              mark,
              size: size * .59,
              color: dark ? HColors.notebookYellow : HColors.primary,
            ),
          ),
        ),
      ),
    );
  }
}
