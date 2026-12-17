import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../../../core/widgets/glass_sheet.dart';

Future<void> showPrivacyPolicy(BuildContext context) => showGlassSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
  ),
  builder: (context) => SafeArea(
    top: false,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .72,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Privacy Policy',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Close privacy policy',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Iconsax.close_circle_copy),
                ),
              ],
            ),
          ),
          const Flexible(child: PrivacyDetails()),
        ],
      ),
    ),
  ),
);

class PrivacyDetails extends StatelessWidget {
  const PrivacyDetails({super.key});
  static const sections = [
    (
      'Your account and password',
      'Firebase Authentication handles sign-in and password resets. NotePanda does not save your password in your student profile or show it to other students. Never share your password or reset link.',
    ),
    (
      'Profile and study activity',
      'We use Firebase to store your account details, study time, points and progress. Your student profile can include your name, email, mobile number, city and academic details. Firestore rules restrict access to these records.',
    ),
    (
      'What others can see',
      'Rankings can show your display name, picture and score to other learners. Review your ranking visibility in Campus Rank. Your password, phone number and email are not part of the leaderboard.',
    ),
    (
      'Documents and photos',
      'Workspace documents, scans and downloaded copies are stored on your device. Opening online material connects to its host, such as Google Drive. If you upload a profile photo, Cloudinary processes and hosts it. Files you share are handled by the app or person you choose.',
    ),
    (
      'Notifications',
      'OneSignal uses a device subscription identifier to deliver notifications. You can turn off notifications in your phone settings.',
    ),
    (
      'Your choices',
      'You can edit your profile, remove local files and reset your password. To ask about your information or request its removal, use Contact in the app. Security controls reduce risk, but no online service can guarantee complete security.',
    ),
  ];
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        for (final (heading, body) in sections) ...[
          Text(
            heading,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(body, style: text.bodyLarge?.copyWith(height: 1.45)),
          const SizedBox(height: 20),
        ],
      ],
    );
  }
}
