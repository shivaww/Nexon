/// Shows a one-time "what is new" dialog after an update.
///
/// Notes are bundled in the app and keyed by version. The dialog only
/// appears when the current version has an entry and has not been seen yet.
library;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nexon/services/update_service.dart';

const Map<String, List<String>> _releaseNotes = {
  '1.0.29': [
    'Update dialog added. Future updates will be listed here.',
    "Kaggle has been removed from providers, so Qwen 4 is no longer available through it. I added Kaggle to give people who can't afford an API a free LLM. But many people started using it as a general LLM interface, which pushed Kaggle's startup queue past 200 and hurt genuine users, such as students working on AI/ML projects. Kaggle was never made for this. It did not work out the way I planned, and I sincerely apologize. Please do not use Kaggle for this anymore.",
    'Feedback is improved, and I am waiting for your honest feedback.',
    'Mind maps rebuilt: tap a mind map to open it full screen, then hold and drag any node anywhere. The lines stay attached and follow the node like threads. Pinch to zoom, drag empty space to pan, double tap to reset the view.',
    'Big mind maps are no longer cramped. Nodes size to their text, and the map can be zoomed and moved so every node is reachable.',
    'UI fixes: long descriptions in the model sheet toggles (Agentic File Access, Web Search, Artifacts, SVG Visuals) no longer collide with their switches, and the Deep Research and Study Mode cards now have even spacing.',
    'Study Mode: stopping a reply mid-way no longer hides the answer inside the Thought Process block. The text the model already wrote stays in the chat, an empty reply bubble is cleaned up instead of left behind, and quiz results no longer show up as thinking steps.',
    'Fixed other minor bugs.',
  ],
};

const String _seenVersionKey = 'nexon_seen_version';

/// Wraps the app and shows the release notes dialog once per version.
///
/// [navigatorKey] must be the router's navigator key, because the builder
/// context sits above the Navigator and cannot open dialogs itself.
class WhatsNewGate extends StatefulWidget {
  const WhatsNewGate({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<WhatsNewGate> createState() => _WhatsNewGateState();
}

class _WhatsNewGateState extends State<WhatsNewGate> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShow(0));
  }

  Future<void> _maybeShow(int attempt) async {
    if (_started || !mounted) return;
    try {
      final version = UpdateService.currentVersion;
      final notes = _releaseNotes[version];
      if (notes == null) return;

      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_seenVersionKey) == version) return;

      if (widget.navigatorKey.currentContext == null) {
        if (attempt < 10) {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          return _maybeShow(attempt + 1);
        }
        return;
      }

      _started = true;
      if (!mounted) return;

      final dialogContext = widget.navigatorKey.currentContext;
      if (dialogContext == null || !dialogContext.mounted) {
        _started = false;
        return;
      }
      final acknowledged = await showDialog<bool>(
        context: dialogContext,
        barrierDismissible: false,
        builder: (_) => _WhatsNewDialog(version: version, notes: notes),
      );
      if (acknowledged == true) {
        await prefs.setString(_seenVersionKey, version);
      }
    } catch (_) {
      // Never let release notes break app startup.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _WhatsNewDialog extends StatelessWidget {
  const _WhatsNewDialog({required this.version, required this.notes});

  final String version;
  final List<String> notes;

  static const Color _brown = Color(0xFF7B4E2E);
  static const Color _ink = Color(0xFF2D241C);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
      backgroundColor: const Color(0xFFFFFBF2),
      title: Row(
        children: [
          const Icon(Icons.auto_awesome, color: _brown),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'New in $version',
              style: const TextStyle(
                color: _brown,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final n in notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '\u2022  $n',
                  style: const TextStyle(color: _ink, height: 1.35),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Got it', style: TextStyle(color: _brown)),
        ),
      ],
      ),
    );
  }
}
