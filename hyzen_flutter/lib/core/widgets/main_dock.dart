import 'panda_icon.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/content/data/content_providers.dart';
import '../theme/tokens.dart';
import 'soft_pill_bar.dart';

enum DockDestination {
  home('Home', '/home', 0, Iconsax.home_2_copy),
  study('Study', '/study', 1, Iconsax.element_3_copy),
  office('Office Workspace', '/pdf-studio', 3, Iconsax.document_text_copy),
  shop('Shop', '/shop', 6, Iconsax.bag_2_copy),
  downloads('Downloads', '/downloads', 4, Iconsax.document_download_copy);

  const DockDestination(this.label, this.route, this.branchIndex, this.icon);
  final String label, route;
  final int branchIndex;
  final IconData icon;
  bool matches(String path) => path == route || path.startsWith('$route/');
}

/// Floating, expanding destination dock. Navigation stacks stay in the shell.
class MainDock extends ConsumerWidget {
  const MainDock({super.key, required this.path, required this.onSelected});
  final String path;
  final ValueChanged<DockDestination> onSelected;
  static double height(BuildContext context) =>
      SoftPillBar.expandingHeight(context) + 12;
  static double contentInset(BuildContext context) =>
      height(context) +
      16 +
      math.max(HLayout.dockBottomGap, MediaQuery.viewPaddingOf(context).bottom);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      return const SizedBox.shrink();
    }
    final shop = ref.watch(sectionEnabledProvider('shop'));
    final destinations = DockDestination.values
        .where((d) => shop || d != DockDestination.shop)
        .toList();
    final selected = destinations.indexWhere((d) => d.matches(path));
    return SafeArea(
      top: false,
      minimum: EdgeInsets.fromLTRB(
        MediaQuery.sizeOf(context).width < HLayout.narrowPhone
            ? HSpace.xs
            : HSpace.md,
        0,
        MediaQuery.sizeOf(context).width < HLayout.narrowPhone
            ? HSpace.xs
            : HSpace.md,
        HLayout.dockBottomGap,
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: HLayout.dockMaxWidth),
          child: SoftPillBar(
            key: const ValueKey('main-dock'),
            selectedIndex: selected,
            expandSelected: true,
            items: [
              for (final d in destinations)
                SoftPillItem(
                  icon: PandaIcon(switch (d) {
                    DockDestination.home => PandaMark.home,
                    DockDestination.study => PandaMark.study,
                    DockDestination.office => PandaMark.workspace,
                    DockDestination.shop => PandaMark.shop,
                    DockDestination.downloads => PandaMark.downloads,
                  }, selected: d.matches(path)),
                  shortLabel: d == DockDestination.office ? 'Workspace' : null,
                  onTap: () => onSelected(d),
                  key: ValueKey('dock-${d.name}'),
                  label: d.label,
                  compactLabel: switch (d) {
                    DockDestination.office => 'Office',
                    DockDestination.downloads => 'Saved',
                    _ => null,
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showStudyMenu(BuildContext context) {
  final router = GoRouter.of(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close study menu',
    barrierColor: Colors.black12,
    transitionDuration: HMotion.duration(context),
    transitionBuilder: (_, animation, __, child) => FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, .05),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    ),
    pageBuilder: (c, _, __) => Consumer(
      builder: (c, ref, _) {
        final settings = ref.watch(siteSettingsProvider);
        final t = Theme.of(c);
        var expanded = true;
        return SafeArea(
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: EdgeInsets.only(
                left: (MediaQuery.sizeOf(c).width * .16).clamp(12, 150),
                bottom: MainDock.contentInset(c) + 6,
                right: 16,
              ),
              child: StatefulBuilder(
                builder: (c, setState) => SizedBox(
                  width: 216,
                  child: Material(
                    color: t.colorScheme.surface,
                    elevation: 10,
                    shadowColor: Colors.black26,
                    borderRadius: BorderRadius.circular(22),
                    clipBehavior: Clip.antiAlias,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: math.max(
                          180,
                          MediaQuery.sizeOf(c).height - 150,
                        ),
                      ),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (settings.sectionEnabled('notes')) ...[
                              _StudyRow(
                                'Notes',
                                Iconsax.book_1_copy,
                                Theme.of(context).colorScheme.primary,
                                () => setState(() => expanded = !expanded),
                                expanded: expanded,
                              ),
                              if (expanded)
                                Container(
                                  margin: const EdgeInsets.only(
                                    left: 25,
                                    bottom: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: t.colorScheme.primary.withValues(
                                      alpha: .07,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    children: [
                                      _StudyRow(
                                        'Regular',
                                        Iconsax.document_text_copy,
                                        t.colorScheme.onSurfaceVariant,
                                        () {
                                          Navigator.pop(c);
                                          router.go('/study/notes');
                                        },
                                        small: true,
                                      ),
                                      if (settings.sectionEnabled('special'))
                                        _StudyRow(
                                          'Special',
                                          Iconsax.book_1_copy,
                                          t.colorScheme.onSurfaceVariant,
                                          () {
                                            Navigator.pop(c);
                                            router.go('/study/special');
                                          },
                                          small: true,
                                        ),
                                    ],
                                  ),
                                ),
                              const Divider(height: 9),
                            ],
                            if (settings.sectionEnabled('mcqs'))
                              _StudyRow(
                                'MCQs',
                                Iconsax.task_square_copy,
                                HColors.mcqs,
                                () {
                                  Navigator.pop(c);
                                  router.go('/study/mcqs');
                                },
                              ),
                            if (settings.sectionEnabled('papers'))
                              _StudyRow(
                                'PPS',
                                Iconsax.clipboard_text_copy,
                                HColors.special,
                                () {
                                  Navigator.pop(c);
                                  router.go('/study/papers');
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _StudyRow extends StatelessWidget {
  const _StudyRow(
    this.label,
    this.icon,
    this.color,
    this.onTap, {
    this.small = false,
    this.expanded,
  });
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool small;
  final bool? expanded;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: small ? 8 : 10),
      child: Row(
        children: [
          Icon(icon, color: color, size: small ? 20 : 23),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: HType.caption,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (!small)
            Icon(
              expanded == true
                  ? Iconsax.arrow_down_1_copy
                  : Iconsax.arrow_right_3_copy,
              size: 18,
            ),
        ],
      ),
    ),
  );
}
