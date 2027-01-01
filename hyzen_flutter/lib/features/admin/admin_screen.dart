import 'package:hyzen_pharmd/core/widgets/spot.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/ui_kit.dart';
import '../content/data/content_source.dart';
import '../profile/presentation/profile_screens.dart';
import '../shell/app_shell.dart';
import 'data/admin_repository.dart';

const adminGroups = <String, List<(String, IconData, String)>>{
  'Overview': [('Statistics', Iconsax.chart_2_copy, 'stats')],
  'Content': [
    ('Visual page builder', Iconsax.element_3_copy, 'study-designer'),
    ('Collaborations', Iconsax.people_copy, 'collaborations'),
    ('Import Center', Iconsax.document_upload_copy, 'import-center'),
    ('Notes', Iconsax.book_1_copy, 'content/notes'),
    ('Special Books & Notes', Iconsax.book_1_copy, 'content/special'),
    ('Lectures', Iconsax.play_circle_copy, 'manage/lectures'),
    ('MCQs', Iconsax.task_square_copy, 'content/mcqs'),
    ('Past Papers', Iconsax.teacher_copy, 'content/papers'),
    ('Bulk Import', Iconsax.document_upload_copy, 'import'),
    ('Data Manager', Iconsax.driver_copy, 'manage/data'),
  ],
  'Store': [
    ('Products', Iconsax.box_copy, 'manage/products'),
    ('Orders', Iconsax.receipt_item_copy, 'manage/orders'),
    ('Catalog', Iconsax.element_3_copy, 'manage/catalog'),
    ('Delivery', Iconsax.truck_copy, 'manage/delivery'),
  ],
  'Alerts': [
    ('Notifications', Iconsax.notification_bing_copy, 'push'),
    ('Student verification', Iconsax.people_copy, 'manage/rank-verification'),
  ],
  'Inbox': [('Messages', Iconsax.message_copy, 'manage/messages')],
  'Platform': [
    ('Theme logos', Iconsax.color_swatch_copy, 'manage/theme'),
    (
      'Home announcement',
      Iconsax.notification_bing_copy,
      'manage/announcement',
    ),
    ('In-app notices', Iconsax.notification_copy, 'manage/notice'),
    ('About & Blog', Iconsax.people_copy, 'manage/about'),
    ('Blog posts', Iconsax.note_text_copy, 'manage/blogs'),
    ('Section visibility', Iconsax.toggle_on_copy, 'sections'),
    ('Settings', Iconsax.setting_4_copy, 'manage/settings'),
  ],
  'Services': [('Connection', Iconsax.cloud_copy, 'manage/connection')],
};

class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});
  @override
  ConsumerState<AdminScreen> createState() => _AdminState();
}

class _AdminState extends ConsumerState<AdminScreen> {
  bool busy = false;
  Future<void> sync() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final count = await ref.read(adminRepositoryProvider).syncInboxes();
      if (mounted) {
        showHSnack(context, 'Inbox refreshed · $count items processed');
      }
      ref.invalidate(contentProvider('pw_products'));
    } catch (_) {
      if (mounted) {
        showHSnack(
          context,
          'Could not refresh inbox. Check your connection and admin permissions.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(isAdminProvider)) {
      return const Scaffold(
        body: EmptyState(
          icon: Iconsax.lock_copy,
          title: 'Administrator access required',
        ),
      );
    }
    final orders = asMapList(
          ref.watch(adminValueProvider('pw_orders')).valueOrNull,
        ),
        messages = asMapList(
          ref.watch(adminValueProvider('pw_messages')).valueOrNull,
        );
    return TabPage(
      title: 'NotePanda Admin',
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            children: [
              const Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HyzenLogo(size: 52, glow: false),
                    Gap(12),
                    Text(
                      'NotePanda',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text('Admin control centre'),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Iconsax.element_3_copy),
                title: const Text('Dashboard'),
                selected: true,
                onTap: () => Navigator.of(context).pop(),
              ),
              for (final group in adminGroups.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                  child: Text(
                    group.key.toUpperCase(),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
                for (final item in group.value)
                  ListTile(
                    leading: Icon(item.$2),
                    title: Text(item.$1),
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push(
                        item.$3 == 'stats'
                            ? '/admin/stats'
                            : '/admin/${item.$3}',
                      );
                    },
                  ),
              ],
              const Divider(),
              ListTile(
                leading: const Icon(Iconsax.mobile_copy),
                title: const Text('Student view'),
                onTap: () {
                  Navigator.of(context).pop();
                  context.go('/home');
                },
              ),
              ListTile(
                leading: const Icon(Iconsax.logout_copy),
                title: const Text('Log out'),
                onTap: () {
                  Navigator.of(context).pop();
                  logout(context, ref);
                },
              ),
            ],
          ),
        ),
      ),
      subtitle: 'NotePanda · Admin console',
      actions: [
        IconButton(
          tooltip: 'Student view',
          onPressed: () => context.go('/home'),
          icon: const Icon(Iconsax.mobile_copy),
        ),
      ],
      onRefresh: sync,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverList.list(
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  color: Theme.of(
                    context,
                  ).colorScheme.primaryContainer.withValues(alpha: .45),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        SpotArt(Spot.shield, size: 42),
                        SizedBox(width: 10),
                        Expanded(child: Text('Secure admin')),
                      ],
                    ),
                    const Gap(12),
                    Text(
                      'Admin dashboard',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const Gap(6),
                    const Text('Content, orders and your platform'),
                    const Gap(18),
                    Row(
                      children: [
                        Expanded(
                          child: _AdminMetric(
                            '${orders.length}',
                            'Orders',
                            Iconsax.bag_2_copy,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _AdminMetric(
                            '${messages.where((m) => m['read'] != true).length}',
                            'Unread messages',
                            Iconsax.message_copy,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Gap(16),
              HButton(
                label: 'Import Center',
                icon: Iconsax.document_upload_copy,
                onPressed: () => context.push('/admin/import-center'),
              ),
              const Gap(10),
              HButton(
                label: 'Visual page builder',
                icon: Iconsax.element_3_copy,
                outlined: true,
                onPressed: () => context.push('/admin/study-designer'),
              ),
              const Gap(20),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Quick actions',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh inbox',
                    onPressed: busy ? null : sync,
                    icon: const Icon(Iconsax.refresh_copy),
                  ),
                ],
              ),
              const Gap(10),
              LayoutBuilder(
                builder: (context, box) => GridView(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  primary: false,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount:
                        box.maxWidth < 320 ||
                            MediaQuery.textScalerOf(context).scale(1) > 1.5
                        ? 1
                        : box.maxWidth >= 800
                        ? 3
                        : 2,
                    mainAxisExtent:
                        116 *
                        MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.7),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                  ),
                  children: [
                    for (final action in <(String, IconData, String)>[
                      (
                        'Manage content',
                        Iconsax.document_text_copy,
                        'content/notes',
                      ),
                      ('Notifications', Iconsax.notification_bing_copy, 'push'),
                      ('Import content', Iconsax.cloud_add_copy, 'import'),
                      ('Section visibility', Iconsax.eye_copy, 'sections'),
                      (
                        'Products & shop',
                        Iconsax.bag_2_copy,
                        'manage/products',
                      ),
                      (
                        'Announcements',
                        Iconsax.notification_bing_copy,
                        'manage/announcement',
                      ),
                      (
                        'Theme logos',
                        Iconsax.color_swatch_copy,
                        'manage/theme',
                      ),
                    ])
                      InkWell(
                        onTap: () => context.push('/admin/${action.$3}'),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: Theme.of(
                                context,
                              ).colorScheme.outlineVariant,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                action.$2,
                                color: Theme.of(context).colorScheme.primary,
                                size: 26,
                              ),
                              const Gap(12),
                              Text(
                                action.$1,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Gap(22),
              Text(
                'All controls',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const Gap(10),
              for (final group in adminGroups.entries)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    expansionAnimationStyle: AnimationStyle(
                      duration: HMotion.duration(context, HMotion.medium),
                    ),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    title: Text(group.key),
                    leading: switch (group.key) {
                      'Overview' => const SpotArt(Spot.progress, size: 32),
                      'Content' => const SpotArt(Spot.library, size: 32),
                      'Services' => const SpotArt(Spot.cloud, size: 32),
                      'Inbox' => const SpotArt(Spot.bell, size: 32),
                      _ => Icon(group.value.first.$2),
                    },
                    children: [
                      const Divider(height: 1),
                      for (final item in group.value)
                        ListTile(
                          title: Text(item.$1),
                          leading: Icon(item.$2, size: 21),
                          trailing: const Icon(Iconsax.arrow_right_3_copy),
                          onTap: () => context.push('/admin/${item.$3}'),
                        ),
                    ],
                  ),
                ),
              const Gap(16),
              HButton(
                label: 'Log out',
                outlined: true,
                icon: Iconsax.logout_copy,
                onPressed: () => logout(context, ref),
              ),
              const Gap(20),
            ],
          ),
        ),
      ],
    );
  }
}

class _AdminMetric extends StatelessWidget {
  const _AdminMetric(this.value, this.label, this.icon);
  final String value, label;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        const Gap(8),
        Text(value, style: Theme.of(context).textTheme.headlineSmall),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
}
