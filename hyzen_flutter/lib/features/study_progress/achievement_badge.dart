import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/widgets/reward_art.dart';
import 'reward_controller.dart';

final equippedBadgeProvider = StreamProvider.autoDispose.family<int?, String>((
  ref,
  uid,
) {
  final viewer = ref.watch(authStateProvider).valueOrNull;
  if (uid.isEmpty || viewer == null || !ref.watch(firebaseReadyProvider)) {
    return Stream.value(null);
  }
  return ref
      .watch(firestoreProvider)
      .collection('rankBadges')
      .doc(uid)
      .snapshots()
      .map((snapshot) {
        final day = snapshot.data()?['days'];
        return day is int && rewardMilestones.contains(day) ? day : null;
      });
});

class AchievementBadge extends ConsumerWidget {
  const AchievementBadge({super.key, this.uid, this.size = 22});
  final String? uid;
  final double size;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = uid ?? ref.watch(authStateProvider).valueOrNull?.uid;
    if (account == null) return const SizedBox.shrink();
    final days = ref.watch(equippedBadgeProvider(account)).valueOrNull;
    if (days == null) return const SizedBox.shrink();
    return Tooltip(
      message: '$days day streak',
      child: Padding(
        padding: const EdgeInsets.only(left: 5),
        child: RewardArt(10 + rewardMilestones.indexOf(days), size: size),
      ),
    );
  }
}

class BadgePicker extends ConsumerWidget {
  const BadgePicker({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final badges = ref
        .watch(rewardProvider)
        .badges
        .where(rewardMilestones.contains);
    if (uid == null || badges.isEmpty || !ref.watch(firebaseReadyProvider)) {
      return const SizedBox.shrink();
    }
    final selected = ref.watch(equippedBadgeProvider(uid)).valueOrNull;
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Achievement badge',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Text(
            'Shown on your profile and next to your name in public rankings.',
          ),
          Wrap(
            spacing: 6,
            children: [
              for (final day in [0, ...badges])
                ChoiceChip(
                  selected: (selected ?? 0) == day,
                  avatar: day > 0
                      ? RewardArt(10 + rewardMilestones.indexOf(day), size: 20)
                      : null,
                  label: Text(day == 0 ? 'None' : '$day days'),
                  onSelected: (_) async {
                    final doc = ref
                        .read(firestoreProvider)
                        .collection('rankBadges')
                        .doc(uid);
                    try {
                      if (day == 0) {
                        await doc.delete();
                      } else {
                        await doc.set({'days': day});
                      }
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Could not sync your badge. Try again later.',
                            ),
                          ),
                        );
                      }
                    }
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
