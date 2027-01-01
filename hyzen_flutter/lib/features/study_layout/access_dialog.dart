import 'package:flutter/material.dart';
import 'layout_store.dart';

class LayoutAccessDialog extends StatefulWidget {
  const LayoutAccessDialog(this.request, {super.key});
  final LayoutRequest request;
  @override
  State<LayoutAccessDialog> createState() => _AccessState();
}

class _AccessState extends State<LayoutAccessDialog> {
  static const labels = {
    'reviewer': 'Reviewer · preview only',
    'designer': 'Designer · edit drafts',
    'publisher': 'Publisher · edit, publish and restore',
    'revoked': 'No layout access',
  };
  final uid = TextEditingController();
  String? original, role, error;
  int? version;
  bool busy = false;
  @override
  void dispose() {
    uid.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final target = uid.text.trim();
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(target)) {
      setState(() => error = 'Enter a valid Firebase UID.');
      return;
    }
    final applying = version != null;
    if (applying) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Change Study access?'),
          content: Text('$target\n\n${labels[role]}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final res = await widget.request('/v1/admin/study', {
        'uid': target,
        'operation': applying ? 'assign' : 'lookup',
        if (applying) ...{'base': version, 'role': role},
      });
      if (!mounted) return;
      if (res['schema'] != 1 ||
          !labels.containsKey(res['role']) ||
          res['version'] is! int) {
        throw const FormatException();
      }
      if (applying) {
        Navigator.pop(context, true);
        return;
      }
      setState(() {
        original = role = res['role'];
        version = res['version'];
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          version = null;
          original = role = null;
          error =
              'Check the UID, current access and connection, then look up the role again.';
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Study layout access'),
    content: SizedBox(
      width: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: uid,
            enabled: !busy,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(labelText: 'Firebase UID'),
            onChanged: (_) => setState(() {
              version = null;
              original = role = null;
              error = null;
            }),
          ),
          if (version != null)
            for (final entry in labels.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  role == entry.key
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                selected: role == entry.key,
                title: Text(entry.value),
                onTap: busy ? null : () => setState(() => role = entry.key),
              ),
          if (busy) const LinearProgressIndicator(),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Close'),
      ),
      FilledButton(
        onPressed: busy || version != null && role == original ? null : submit,
        child: Text(version == null ? 'Look up access' : 'Save access'),
      ),
    ],
  );
}
