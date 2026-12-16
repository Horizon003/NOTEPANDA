import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../features/content/data/content_providers.dart';

class SectionsButton extends ConsumerWidget {
  const SectionsButton({super.key});
  @override
  Widget build(
    BuildContext context,
    WidgetRef ref,
  ) => FloatingActionButton.small(
    heroTag: null,
    tooltip: 'Sections',
    child: const Icon(Iconsax.arrow_left_2_copy),
    onPressed: () {
      final router = GoRouter.of(context);
      final settings = ref.read(siteSettingsProvider);
      final entries = <(String, IconData, String, String?)>[
        ('Home', Iconsax.home_2_copy, '/home', null),
        ('Study', Iconsax.teacher_copy, '/study', null),
        ('Search', Iconsax.search_normal_1_copy, '/search', null),
        ('Notes', Iconsax.book_1_copy, '/study/notes', 'notes'),
        ('MCQs', Iconsax.task_square_copy, '/study/mcqs', 'mcqs'),
        ('Books', Iconsax.book_1_copy, '/study/special', 'special'),
        ('Past papers', Iconsax.clipboard_text_copy, '/study/papers', 'papers'),
        ('Lectures', Iconsax.play_circle_copy, '/lectures', 'lectures'),
        ('Office Workspace', Iconsax.document_1_copy, '/pdf-studio', null),
        ('Downloads', Iconsax.archive_tick_copy, '/downloads', null),
        ('Shop', Iconsax.bag_2_copy, '/shop', 'shop'),
        ('Profile', Iconsax.user_copy, '/profile', null),
        if (ref.read(isAdminProvider))
          ('Admin', Iconsax.element_3_copy, '/admin', null),
        ('Settings', Iconsax.setting_2_copy, '/settings', null),
      ].where((d) => d.$4 == null || settings.sectionEnabled(d.$4!)).toList();
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Close sections',
        barrierColor: Colors.black45,
        transitionDuration: const Duration(milliseconds: 220),
        transitionBuilder: (_, animation, __, child) => SlideTransition(
          position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          ),
          child: child,
        ),
        pageBuilder: (c, _, __) => SafeArea(
          child: Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: (MediaQuery.sizeOf(c).width * .87).clamp(220, 360),
                child: Material(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(28),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        title: const Text('Sections'),
                        trailing: IconButton(
                          tooltip: 'Close',
                          icon: const Icon(Iconsax.close_circle_copy),
                          onPressed: () => Navigator.pop(c),
                        ),
                      ),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: entries.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 5),
                          itemBuilder: (_, i) {
                            final d = entries[i];
                            return ListTile(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                              selected:
                                  router
                                      .routeInformationProvider
                                      .value
                                      .uri
                                      .path ==
                                  d.$3,
                              selectedTileColor: Theme.of(
                                context,
                              ).colorScheme.primaryContainer,
                              leading: Icon(d.$2),
                              title: Text(
                                d.$1,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: const Icon(
                                Iconsax.arrow_right_3_copy,
                                size: 18,
                              ),
                              onTap: () {
                                Navigator.pop(c);
                                router.go(d.$3);
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
