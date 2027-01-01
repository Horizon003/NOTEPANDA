import 'brand_glyph.dart';
import 'panda_icon.dart';
import 'package:flutter/material.dart';

enum RefinementGlyph { lecture, announcement, document, subject, panda, rank }

class RefinementArt extends StatelessWidget {
  const RefinementArt(this.glyph, {super.key, this.size = 40});
  final RefinementGlyph glyph;
  final double size;
  @override
  Widget build(BuildContext context) => BrandGlyph(
    const [
      PandaMark.play,
      PandaMark.note,
      PandaMark.files,
      PandaMark.books,
      PandaMark.study,
      PandaMark.chart,
    ][glyph.index],
    size: size,
  );
}
