import 'package:flutter/material.dart';

/// Decorative illustrations. The surrounding control provides its accessible name.
enum Spot {
  library,
  workspace,
  notes,
  special,
  books,
  papers,
  mcqs,
  links,
  scan,
  downloads,
  pdf,
  document,
  presentation,
  code,
  calendar,
  streak,
  progress,
  rank,
  medal,
  shop,
  bell,
  search,
  settings,
  user,
  shield,
  importFiles,
  cloud,
  folder,
  community,
  templates,
}

class SpotArt extends StatelessWidget {
  const SpotArt(this.art, {super.key, this.size = 48});
  final Spot art;
  final double size;
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/brand/np_${art.name}.webp',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );
}

enum PandaScene {
  wave,
  write,
  hold,
  win,
  flame,
  points,
  rank,
  celebrate,
  dusk,
  encourage,
  done,
  scan,
  present,
  organize,
  search,
  headphones,
}

class SceneArt extends StatelessWidget {
  const SceneArt(this.scene, {super.key, required this.size});
  final PandaScene scene;
  final double size;
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/mascot/np_${scene.name}.webp',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );
}
