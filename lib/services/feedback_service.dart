import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:nexon/services/update_service.dart';

class FeedbackImage {
  const FeedbackImage(this.bytes, this.name);
  final Uint8List bytes;
  final String name;
}

class FeedbackService {
  static const String _base = UpdateService.defaultBackendUrl;
  static const int maxImages = 3;
  static const int maxChars = 3800;
  static const int maxTags = 4;

  /// Topic chips shown in the sheet. Must match _TAG_OK in backend/main.py.
  static const List<String> tagOptions = <String>[
    'Bug',
    'Slow / stuck',
    'Confusing',
    'Feature idea',
    'Billing',
    'Other',
  ];

  /// Returns null on success, otherwise a user-facing error message.
  static Future<String?> send({
    required int rating,
    required List<FeedbackImage> images,
    List<String> tags = const <String>[],
    String message = '',
    String? screen,
  }) async {
    if (rating < 1 || rating > 5) return 'Pick a rating from 1 to 5.';
    final jwt = Supabase.instance.client.auth.currentSession?.accessToken;
    if (jwt == null || jwt.isEmpty) return 'Sign in to send feedback.';
    final client = http.Client();
    try {
      // Wake Render first so a cold start does not time out the upload.
      try {
        await client
            .get(Uri.parse('$_base/api/version'))
            .timeout(const Duration(seconds: 60));
      } catch (_) {}
      final req = http.MultipartRequest('POST', Uri.parse('$_base/api/feedback'))
        ..headers['Authorization'] = 'Bearer $jwt'
        ..fields['rating'] = '$rating'
        ..fields['tags'] = tags.take(maxTags).join(',')
        ..fields['message'] = message.trim()
        ..fields['app_version'] = UpdateService.currentVersion
        ..fields['platform'] = _platform()
        ..fields['screen'] = (screen ?? '').trim();
      for (final img in images.take(maxImages)) {
        req.files.add(
          http.MultipartFile.fromBytes('images', img.bytes, filename: img.name),
        );
      }
      final streamed =
          await client.send(req).timeout(const Duration(seconds: 60));
      final res = await http.Response.fromStream(streamed)
          .timeout(const Duration(seconds: 30));
      final code = res.statusCode;
      if (code == 200) return null;
      if (code == 401) return 'Session expired. Sign in again.';
      if (code == 429) return 'Too many submissions. Try again later.';
      if (code == 413) return 'Screenshots too large. Remove one and retry.';
      if (code == 503) return 'Feedback is not available right now.';
      return 'Could not deliver feedback (error $code).';
    } on TimeoutException {
      return 'Timed out. Check your connection and try again.';
    } catch (_) {
      return 'Could not send feedback. Check your connection.';
    } finally {
      client.close();
    }
  }

  /// "android 13" style string; falls back to the OS name if no version.
  static String _platform() {
    try {
      final os = Platform.operatingSystem;
      final ver = Platform.operatingSystemVersion;
      final short = ver.length > 20 ? ver.substring(0, 20) : ver;
      return short.isEmpty ? os : '$os $short';
    } catch (_) {
      return 'unknown';
    }
  }
}
