import '../features/study_progress/live_pill.dart';
import '../features/content/data/content_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/brand.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/tokens.dart';
import '../features/notifications/push_binding.dart';
import '../features/study_progress/study_tracker.dart';
import 'router.dart';
import 'providers.dart';
import '../core/widgets/display_preferences.dart';
import '../features/study_progress/study_notifications.dart';
import '../features/viewer/external_files.dart';

class HyzenApp extends ConsumerWidget {
  const HyzenApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Warm shared providers without rebuilding the application on every update.
    if (ref.watch(authStateProvider.select((s) => s.valueOrNull != null))) {
      for (final key in liveLibraryKeys) {
        ref.listen(contentProvider(key), (_, __) {});
      }
    }
    final router = ref.watch(routerProvider);
    StudyNotificationScheduler.instance.bindOpenHandler((route) {
      WidgetsBinding.instance.addPostFrameCallback((_) => router.go(route));
    });
    final elementScale = ref.watch(displayScaleProvider('ui_element_scale'));
    final textScale = ref.watch(displayScaleProvider('ui_text_scale'));
    return PushBinding(
      child: MaterialApp.router(
        title: Brand.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light().copyWith(
          visualDensity: VisualDensity(
            horizontal: (elementScale - 1) * 12,
            vertical: (elementScale - 1) * 12,
          ),
        ),
        darkTheme: AppTheme.dark().copyWith(
          visualDensity: VisualDensity(
            horizontal: (elementScale - 1) * 12,
            vertical: (elementScale - 1) * 12,
          ),
        ),
        themeMode: ref.watch(themeModeProvider),
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: UserTextScaler(
              MediaQuery.textScalerOf(context),
              textScale,
            ),
          ),
          child: UiDensity(
            factor: elementScale,
            child: DecoratedBox(
              decoration: pageDecoration(context),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: HLayout.pageMaxWidth,
                  ),
                  child: Listener(
                    onPointerDown: (_) =>
                        ref.read(studyTrackerProvider).interaction(),
                    onPointerSignal: (_) =>
                        ref.read(studyTrackerProvider).interaction(),
                    child: ExternalOpenGate(
                      child: Column(
                        children: [
                          const ReadingActivity(),
                          Expanded(child: child ?? const SizedBox.shrink()),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
