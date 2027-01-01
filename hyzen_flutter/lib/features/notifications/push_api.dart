import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

const pushApiBase = String.fromEnvironment('PUSH_API_BASE');

Uri pushEndpoint(String base, String path) {
  const origin = 'https://hyzen-onesignal-sender.harisaslam003.workers.dev';
  if ((base != origin && base != '$origin/') ||
      !RegExp(
        r'^/(v1/(?:admin/)?study|v1/admin/collaborations|send|audiences|history|inbox|(?:inbox|status)/[a-zA-Z0-9_-]{1,128})$',
      ).hasMatch(path)) {
    throw StateError('Untrusted push server or destination.');
  }
  return Uri.parse('$origin$path');
}

class PushApi {
  static final _pending = <(String, String), Future<Map<String, dynamic>>>{};
  static Future<Map<String, dynamic>> read(User user, String path) {
    final key = (user.uid, path);
    return _pending.putIfAbsent(
      key,
      () => call(user, path).whenComplete(() {
        _pending.remove(key);
      }),
    );
  }

  static Future<Map<String, dynamic>> call(
    User user,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    if (pushApiBase.isEmpty) {
      throw StateError(
        'Push server is not deployed. Configure PUSH_API_BASE after owner setup.',
      );
    }
    final uri = pushEndpoint(pushApiBase, path);
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) throw StateError("Sign in again.");
    final client = http.Client();
    try {
      final headers = {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
        if (path == '/v1/study') 'Accept': 'application/json; sizes=1',
      };
      final request = http.Request(body == null ? 'GET' : 'POST', uri)
        ..followRedirects = false
        ..headers.addAll(headers);
      if (body != null) request.bodyBytes = utf8.encode(jsonEncode(body));
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 30));
      if (response.statusCode >= 300 && response.statusCode < 400) {
        throw StateError('Push redirect blocked.');
      }
      final data = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(response.bodyBytes)),
      );
      if (response.statusCode >= 400) {
        throw StateError(data['error']?.toString() ?? 'Push request failed.');
      }
      return data;
    } finally {
      client.close();
    }
  }
}
