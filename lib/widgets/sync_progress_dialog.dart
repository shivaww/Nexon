import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Blocking progress dialog for long-running sync work. Close it with
/// Navigator.pop from the caller once the operation finishes.
class SyncProgressDialog extends StatelessWidget {
  const SyncProgressDialog({
    super.key,
    required this.title,
    required this.status,
  });

  final String title;
  final ValueListenable<String> status;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: const Color(0xFFFFFBF2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Color(0xFF7B4E2E),
            fontWeight: FontWeight.bold,
            fontFamily: 'serif',
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ValueListenableBuilder<String>(
              valueListenable: status,
              builder: (_, text, __) => Text(
                text,
                style: const TextStyle(color: Color(0xFF2D241C), height: 1.4),
              ),
            ),
            const SizedBox(height: 16),
            const LinearProgressIndicator(
              color: Color(0xFF7B4E2E),
              backgroundColor: Color(0xFFE5DDD3),
            ),
            const SizedBox(height: 12),
            const Text(
              'Keep the app open until this finishes.',
              style: TextStyle(color: Color(0xFF6C5946), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
