import 'dart:convert';

import 'package:flutter/material.dart';

/// PDF 2.0 passwords are limited to 127 bytes after SASLprep. Catch the
/// common bidirectional case before the user leaves the confirmation form.
/// PDFBox also validates and reopens the finished copy on Android.
String? validatePdfPassword(String? input) {
  final password = input ?? '';
  if (password.runes.length < 6 || password.trim().isEmpty) {
    return 'Use at least 6 characters';
  }
  if (utf8.encode(password).length > 127) {
    return 'Shorten to 127 UTF-8 bytes or less';
  }
  final rtl = RegExp(r'[\u0590-\u08ff\ufb1d-\ufdff\ufe70-\ufefc]');
  final letter = RegExp(r'\p{L}', unicode: true);
  bool isRtlLetter(String s) => rtl.hasMatch(s) && letter.hasMatch(s);
  final chars = password.runes.map(String.fromCharCode);
  if (chars.any(isRtlLetter) &&
      (!isRtlLetter(chars.first) ||
          !isRtlLetter(chars.last) ||
          chars.any((c) => letter.hasMatch(c) && !isRtlLetter(c)))) {
    return 'Use one writing direction. For Urdu or Arabic, start and end with a letter.';
  }
  return null;
}

Future<String?> askPdfPassword(
  BuildContext context, {
  bool exporting = false,
}) async {
  final password = TextEditingController();
  final confirm = TextEditingController();
  final form = GlobalKey<FormState>();
  final result = await showDialog<String>(
    context: context,
    useRootNavigator: true,
    builder: (c) => AlertDialog(
      title: Text(exporting ? 'Protect this PDF' : 'Set password'),
      scrollable: true,
      content: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: password,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                labelText: 'Password',
                errorMaxLines: 4,
              ),
              validator: validatePdfPassword,
              maxLines: 1,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: confirm,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(labelText: 'Confirm password'),
              validator: (v) =>
                  v != password.text ? 'Passwords do not match' : null,
            ),
            const SizedBox(height: 12),
            const Text(
              'A protected copy is saved. The password cannot be recovered.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) Navigator.pop(c, password.text);
          },
          child: Text(exporting ? 'Continue' : 'Protect'),
        ),
      ],
    ),
  );
  password.dispose();
  confirm.dispose();
  return result;
}
