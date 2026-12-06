import 'dart:async';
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

  /// Returns null on success, otherwise a user-facing error message.
  static Future<String?> send(
    String message,
    List<FeedbackImage> images,
  ) async {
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
        ..fields['message'] = message
        ..fields['app_version'] = UpdateService.currentVersion;
      for (final img in images) {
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
}
