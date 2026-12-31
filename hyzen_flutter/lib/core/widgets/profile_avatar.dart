import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../theme/tokens.dart';
import 'package:flutter/material.dart';

/// Use the student photo when available, otherwise show initials.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.photoUrl,
    this.radius = 32,
    this.fallback = 'H',
  });

  final String? photoUrl;
  final double radius;
  final String fallback;

  static String? resolveUrl(String? profile, [String? account]) {
    for (final value in [profile, account]) {
      final trimmed = value?.trim();
      final uri = Uri.tryParse(trimmed ?? '');
      if (uri?.scheme == 'https' && uri!.host.isNotEmpty) return trimmed;
    }
    return null;
  }

  static ImageProvider? imageFor(String? value) {
    final url = resolveUrl(value);
    return url == null ? null : NetworkImage(url);
  }

  @override
  Widget build(BuildContext context) {
    final image = imageFor(photoUrl);
    return CircleAvatar(
      radius: radius,
      foregroundImage: image,
      onForegroundImageError: image == null ? null : (_, __) {},
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Text(
        fallback.isEmpty ? 'H' : fallback[0].toUpperCase(),
        style: TextStyle(
          fontSize: radius * .8,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }
}

final ringKeyProvider = Provider<String>(
  (ref) =>
      'profile_ring_${ref.watch(authStateProvider).valueOrNull?.uid ?? 'guest'}',
);

class AvatarRing extends ConsumerWidget {
  const AvatarRing({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(boolPrefProvider(ref.watch(ringKeyProvider)));
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: enabled ? HColors.notebookYellow : Colors.transparent,
      ),
      child: Padding(padding: const EdgeInsets.all(3), child: child),
    );
  }
}
