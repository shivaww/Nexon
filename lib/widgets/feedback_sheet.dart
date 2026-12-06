import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:nexon/services/feedback_service.dart';

Future<void> showFeedbackSheet(BuildContext context) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFFFFFBF2),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _FeedbackSheet(),
  );
  if (sent == true && context.mounted) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFFFBF2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text(
          'Feedback sent',
          style: TextStyle(
            color: Color(0xFF7B4E2E),
            fontWeight: FontWeight.bold,
            fontFamily: 'serif',
          ),
        ),
        content: const Text(
          "Thank you, I'll do my best to give you a better user experience.",
          style: TextStyle(color: Color(0xFF2D241C), height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'OK',
              style: TextStyle(
                color: Color(0xFF7B4E2E),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedbackSheet extends StatefulWidget {
  const _FeedbackSheet();
  @override
  State<_FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends State<_FeedbackSheet> {
  final _text = TextEditingController();
  final _images = <FeedbackImage>[];
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (_sending || _images.length >= FeedbackService.maxImages) return;
    try {
      final f = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 2048,
        maxHeight: 2048,
      );
      if (f == null) return;
      final bytes = await f.readAsBytes();
      if (!mounted) return;
      setState(() => _images.add(FeedbackImage(bytes, 'shot${_images.length + 1}.jpg')));
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open the gallery.');
    }
  }

  Future<void> _send() async {
    final msg = _text.text.trim();
    if (msg.isEmpty) {
      setState(() => _error = 'Write a message first.');
      return;
    }
    final nav = Navigator.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    final err = await FeedbackService.send(msg, List.of(_images));
    if (!mounted) return;
    if (err == null) {
      nav.pop(true);
    } else {
      setState(() {
        _sending = false;
        _error = err;
      });
    }
  }

  Widget _thumb(int i) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.memory(_images[i].bytes, width: 72, height: 72, fit: BoxFit.cover),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: GestureDetector(
            onTap: _sending ? null : () => setState(() => _images.removeAt(i)),
            child: const CircleAvatar(
              radius: 10,
              backgroundColor: Colors.black54,
              child: Icon(Icons.close, size: 12, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2D241C);
    const brown = Color(0xFF7B4E2E);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Send feedback', style: TextStyle(color: brown, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text(
              'Describe the problem or idea. You can attach up to 3 screenshots of UI glitches, error messages or anything that looks wrong. Your message and screenshots are sent to the developer on Telegram, so do not include passwords or private data.',
              style: TextStyle(color: ink, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              enabled: !_sending,
              minLines: 4,
              maxLines: 6,
              maxLength: FeedbackService.maxChars,
              decoration: const InputDecoration(
                hintText: 'What happened, or what should change?',
                border: OutlineInputBorder(),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _images.length; i++) _thumb(i),
                if (_images.length < FeedbackService.maxImages)
                  InkWell(
                    onTap: _sending ? null : _pick,
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        border: Border.all(color: brown),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_photo_alternate_outlined, color: brown),
                          SizedBox(height: 4),
                          Text('Screenshot', style: TextStyle(color: brown, fontSize: 10)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 12)),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _sending ? null : _send,
                style: ElevatedButton.styleFrom(backgroundColor: brown, foregroundColor: Colors.white),
                child: Text(_sending ? 'Sending...' : 'Send'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
