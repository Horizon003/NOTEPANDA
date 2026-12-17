import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../data/studio_pdf_engine.dart';

class StudioPageThumbnail extends StatefulWidget {
  const StudioPageThumbnail({super.key, required this.page});
  final StudioPage page;
  @override
  State<StudioPageThumbnail> createState() => _StudioPageThumbnailState();
}

class _StudioPageThumbnailState extends State<StudioPageThumbnail> {
  late Future<({Uint8List bytes, int width, int height})> _image;
  @override
  void initState() {
    super.initState();
    _image = StudioPdfEngine.renderPage(
      widget.page.path,
      widget.page.index,
      maxDimension: 420,
    );
  }

  @override
  void didUpdateWidget(covariant StudioPageThumbnail old) {
    super.didUpdateWidget(old);
    if (old.page.path != widget.page.path ||
        old.page.index != widget.page.index) {
      _image = StudioPdfEngine.renderPage(
        widget.page.path,
        widget.page.index,
        maxDimension: 420,
      );
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _image,
    builder: (_, snapshot) {
      final data = snapshot.data;
      if (data == null) {
        return const Center(child: Icon(Iconsax.document_text_copy));
      }
      final crop = widget.page.crop ?? const Rect.fromLTWH(0, 0, 1, 1);
      return RotatedBox(
        quarterTurns: widget.page.rotation ~/ 90,
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: data.width * crop.width,
            height: data.height * crop.height,
            child: Stack(
              children: [
                Positioned(
                  left: -data.width * crop.left,
                  top: -data.height * crop.top,
                  width: data.width.toDouble(),
                  height: data.height.toDouble(),
                  child: Image.memory(
                    data.bytes,
                    cacheWidth: 220,
                    fit: BoxFit.fill,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
