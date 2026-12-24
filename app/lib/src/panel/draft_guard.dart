import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/motion.dart';
import 'page_closing.dart';

final draftGuardProvider = Provider((ref) => DraftGuard());

/// Asks before unsaved changes are lost.
class DraftGuard {
  bool _changed = false;
  int _discards = 0;

  bool get changed => _changed;

  set changed(bool value) {
    if (value == _changed) return;
    _changed = value;
    askBeforeClosing(ask: value);
  }

  /// Different after each discard, so that the editor starts again from what
  /// is saved.
  int get discards => _discards;

  void discard() {
    changed = false;
    _discards++;
  }

  Future<bool> mayLeave(BuildContext context) async {
    if (!changed) return true;
    final leave = await showHangingDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard your changes?'),
        content: const Text('The draft has changes that were not saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard changes'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
        ],
      ),
    );
    if (leave ?? false) discard();
    return leave ?? false;
  }
}
