import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../notifications/notifications_screen.dart';
import '../home/presentation/home_background.dart';
import '../updates/update_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/surfaces.dart';
import '../../core/widgets/main_dock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../app/safe_nav.dart';

/// Authenticated shell: Material navigation with Android back handling.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final idx = navigationShell.currentIndex;
    final path = GoRouterState.of(context).uri.path;
    final account = path.startsWith('/profile') || path == '/settings';
    final reader = path.startsWith('/pdf-studio/viewer/');
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (FocusManager.instance.primaryFocus?.hasFocus == true &&
            MediaQuery.viewInsetsOf(context).bottom > 0) {
          FocusManager.instance.primaryFocus?.unfocus();
          return;
        }
        final router = GoRouter.of(context);
        if (router.canPop()) {
          router.pop();
          return;
        }
        if (idx != 0) {
          navigationShell.goBranch(0);
          return;
        }
        final leave = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Close NotePanda?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ProfileAvatar(
                  photoUrl: ProfileAvatar.resolveUrl(
                    ref.read(profileProvider).valueOrNull?.photoUrl,
                    ref.read(authStateProvider).valueOrNull?.photoURL,
                  ),
                  radius: 44,
                ),
                SizedBox(height: 16),
                Text(
                  'Ready to take a break? Your study progress and downloads are saved.',
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Keep studying'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Close app'),
              ),
            ],
          ),
        );
        if (leave == true) {
          ref.read(sessionRevisionProvider.notifier).state++;
          navigationShell.goBranch(0, initialLocation: true);
          await SystemNavigator.pop();
        }
      },
      child: HEntrance(
        child: Scaffold(
          extendBody: true,
          body: UpdateGate(
            child: _TabMotion(index: idx, child: navigationShell),
          ),
          bottomNavigationBar: reader || account
              ? null
              : MainDock(
                  path: path,
                  onSelected: (destination) => navigationShell.goBranch(
                    destination.branchIndex,
                    initialLocation: idx == destination.branchIndex,
                  ),
                ),
        ),
      ),
    );
  }
}

/// Standard tab page: persistent opaque top bar + background + bottom padding for nav.
class TabPage extends StatelessWidget {
  const TabPage({
    super.key,
    required this.title,
    required this.slivers,
    this.actions = const [],
    this.onRefresh,
    this.subtitle,
    this.drawer,
    this.homeBackground,
    this.integratedHeader = false,
    this.headerTheme,
    this.header,
    this.headerExtent,
  });
  final Widget Function(Widget child)? homeBackground;
  final bool integratedHeader;
  final ThemeData? headerTheme;
  final Widget? header;
  final double? headerExtent;
  final Widget? drawer;
  final String title;
  final String? subtitle;
  final List<Widget> slivers;
  final List<Widget> actions;
  final Future<void> Function()? onRefresh;
  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final headerHeight =
        headerExtent ??
        (header != null
            ? (scaler.scale(16) * 1.4 + scaler.scale(12) * 1.5 + 8).clamp(
                64.0,
                180.0,
              )
            : (scaler.scale(22) * 1.25 +
                      (subtitle != null ? scaler.scale(11) * 1.4 : 0) +
                      12)
                  .clamp(64.0, 160.0));
    final scroll = CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: SizedBox(
            height: MediaQuery.paddingOf(context).top + headerHeight + 8,
          ),
        ),
        ...slivers,
        if (homeBackground == null)
          SliverToBoxAdapter(
            child: SizedBox(height: MainDock.contentInset(context)),
          ),
      ],
    );
    return Scaffold(
      extendBodyBehindAppBar: true,
      drawer: drawer,
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(headerHeight),
        child: DecoratedBox(
          decoration: pageDecoration(context),
          child: Theme(
            data: headerTheme ?? Theme.of(context),
            child:
                header ??
                _Bar(
                  height: headerHeight,
                  integrated: integratedHeader,
                  onAccount: () => showAccountMenu(context),
                  title: title,
                  subtitle: subtitle,
                  actions: actions,
                  showMenu: drawer != null,
                ),
          ),
        ),
      ),
      body: homeBackground != null
          ? homeBackground!(
              onRefresh == null
                  ? scroll
                  : RefreshIndicator(
                      onRefresh: onRefresh!,
                      edgeOffset: headerHeight,
                      child: scroll,
                    ),
            )
          : HomeAtmosphere(
              content: true,
              child: onRefresh == null
                  ? scroll
                  : RefreshIndicator(
                      onRefresh: onRefresh!,
                      edgeOffset: headerHeight,
                      child: scroll,
                    ),
            ),
    );
  }
}

class _Bar extends StatelessWidget implements PreferredSizeWidget {
  const _Bar({
    required this.title,
    this.height = 64,
    this.subtitle,
    this.actions = const [],
    this.showMenu = false,
    this.integrated = false,
    this.onAccount,
  });
  final bool integrated;
  final VoidCallback? onAccount;
  final bool showMenu;
  final double height;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  @override
  Size get preferredSize => Size.fromHeight(height);
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final header = SafeArea(
      bottom: false,
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            if (showMenu)
              IconButton(
                tooltip: 'Admin menu',
                icon: const Icon(Iconsax.menu_1_copy),
                onPressed: () => Scaffold.of(context).openDrawer(),
              )
            // The root Home page can appear poppable when another tab has a
            // nested route in its retained navigator. Never show a dead
            // back arrow on the Home header.
            else if (!const [
                  'NotePanda',
                  'Study',
                  'Search',
                  'Office Workspace',
                  'Downloads',
                  'Profile',
                  'Settings',
                  'Shop',
                ].contains(title) &&
                Navigator.of(context).canPop())
              IconButton(
                tooltip: 'Back',
                icon: const Icon(Iconsax.arrow_left_2_copy),
                onPressed: () => context.pop(),
              )
            else
              const SizedBox(width: HSpace.screen),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title == 'NotePanda')
                    Row(
                      children: [
                        HyzenBrandIcon(size: integrated ? 26 : 32),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: 'NOTE',
                                  style: TextStyle(
                                    color: t.colorScheme.onSurface,
                                  ),
                                ),
                                TextSpan(
                                  text: 'PANDA',
                                  style: TextStyle(
                                    color: t.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontSize: integrated ? 13 : 16,
                              letterSpacing: -.2,
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        letterSpacing: -.2,
                      ),
                    ),
                  if (subtitle != null && title != 'NotePanda')
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            ...actions,
            const NotificationBell(),
            Consumer(
              builder: (context, ref, _) {
                final profile = ref.watch(profileProvider).valueOrNull;
                return Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Tooltip(
                    message: 'Profile & settings',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onAccount ?? () => showAccountMenu(context),
                      child: Padding(
                        padding: EdgeInsets.all(integrated ? 6 : 0),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: t.colorScheme.primary,
                              width: 1.6,
                            ),
                          ),
                          child: ProfileAvatar(
                            photoUrl: ProfileAvatar.resolveUrl(
                              profile?.photoUrl,
                              ref
                                  .watch(authStateProvider)
                                  .valueOrNull
                                  ?.photoURL,
                            ),
                            radius: 16,
                            fallback: profile?.firstName ?? 'H',
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(width: 12),
          ],
        ),
      ),
    );
    return SurfacePanel(radius: 0, tint: Colors.transparent, child: header);
  }
}

/// Small "offline copy" hint shown when content came from cache.
class OfflineHint extends StatelessWidget {
  const OfflineHint({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      HSpace.screen,
      0,
      HSpace.screen,
      HSpace.sm,
    ),
    child: Row(
      children: [
        Icon(
          Iconsax.cloud_cross_copy,
          size: 16,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 6),
        Text(
          'Showing saved copy \u00b7 pull to refresh',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );
}

void showAccountMenu(BuildContext context) => context.open('/profile');

/// Reuse the shell's navigator elements so tab histories and scroll offsets
/// survive rapid changes. Animate only the newly visible branch.
class _TabMotion extends StatefulWidget {
  const _TabMotion({required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  State<_TabMotion> createState() => _TabMotionState();
}

class _TabMotionState extends State<_TabMotion>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    value: 1,
    duration: HMotion.medium,
  );
  @override
  void didUpdateWidget(_TabMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (_, child) {
        final t = reduced ? 1.0 : HMotion.curve.transform(_controller.value);
        return Transform.translate(
          offset: Offset(0, 10 * (1 - t)),
          child: Opacity(opacity: .72 + .28 * t, child: child),
        );
      },
    );
  }
}
