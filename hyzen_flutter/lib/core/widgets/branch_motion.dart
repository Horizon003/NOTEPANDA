import 'package:flutter/material.dart';
import '../theme/tokens.dart';

class HBranchMotion extends StatelessWidget {
  const HBranchMotion({super.key, required this.index, required this.children});
  final int index;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (var i = 0; i < children.length; i++)
        _BranchLayer(key: ValueKey(i), active: i == index, child: children[i]),
    ],
  );
}

class _BranchLayer extends StatefulWidget {
  const _BranchLayer({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;
  @override
  State<_BranchLayer> createState() => _BranchLayerState();
}

class _BranchLayerState extends State<_BranchLayer> {
  late bool _offstage = !widget.active;
  @override
  void didUpdateWidget(covariant _BranchLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active) _offstage = false;
  }
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Offstage(
      offstage: !widget.active && (_offstage || reduced),
      child: IgnorePointer(
        ignoring: !widget.active,
        child: ExcludeSemantics(
          excluding: !widget.active,
          child: ExcludeFocus(
            excluding: !widget.active,
            child: AnimatedOpacity(
              opacity: widget.active ? 1 : 0,
              duration: HMotion.duration(context, HMotion.medium),
              curve: HMotion.curve,
              onEnd: () {
                if (mounted && !widget.active && !_offstage) setState(() => _offstage = true);
              },
              child: TickerMode(enabled: widget.active, child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}
