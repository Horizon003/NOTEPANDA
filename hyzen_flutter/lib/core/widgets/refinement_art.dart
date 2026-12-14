import 'package:flutter/material.dart';
import 'glass_glyph.dart';
import 'panda_icon.dart';

enum RefinementGlyph { lecture, announcement, document, subject, panda, rank }

/// Theme-aware vectors for utilities; retain the original panda mascot only.
class RefinementArt extends StatelessWidget {
  const RefinementArt(this.glyph, {super.key, this.size = 40});
  final RefinementGlyph glyph;
  final double size;
  @override
  Widget build(BuildContext context) {
    if (glyph == RefinementGlyph.panda) {
      return ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: size * 2, maxWidth: size * 2,
              minHeight: size * 3, maxHeight: size * 3,
              child: Transform.translate(
                offset: Offset(0, -2 * size),
                child: Image.asset('assets/reference/refinement-atlas.png',
                  width: size * 2, height: size * 3, fit: BoxFit.fill,
                  cacheWidth: 1024),
              ),
            ),
          ),
        ),
      );
    }
    final (PandaMark? mark, IconData? icon, Color color) = switch (glyph) {
      RefinementGlyph.lecture => (PandaMark.play, null, const Color(0xFF8063C6)),
      RefinementGlyph.announcement => (null, Icons.campaign_outlined, const Color(0xFFBB7145)),
      RefinementGlyph.document => (PandaMark.word, null, const Color(0xFF517EBE)),
      RefinementGlyph.subject => (null, Icons.science_outlined, const Color(0xFF458B75)),
      RefinementGlyph.rank => (null, Icons.emoji_events_outlined, const Color(0xFFBB7145)),
      RefinementGlyph.panda => (PandaMark.home, null, const Color(0xFF64748B)),
    };
    return HGlassGlyph(mark: mark, icon: icon, color: color, size: size);
  }
}
