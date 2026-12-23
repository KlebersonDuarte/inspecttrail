import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'palette.dart';
import 'theme.dart';

class PhotoDialog extends StatefulWidget {
  const PhotoDialog({required this.image, this.onRemove, super.key});

  final ImageProvider image;
  final VoidCallback? onRemove;

  @override
  State<PhotoDialog> createState() => _PhotoDialogState();
}

class _PhotoDialogState extends State<PhotoDialog> {
  bool _removing = false;

  @override
  Widget build(BuildContext context) {
    final onRemove = widget.onRemove;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: InteractiveViewer(
              maxScale: 6,
              child: Image(
                image: widget.image,
                fit: BoxFit.contain,
                semanticLabel: 'Photo',
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Revealing(
                  child: _removing
                      ? Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            'The photo is deleted from this phone and cannot '
                            'be recovered.',
                            style: archivo(15, color: Palette.of(context).ink),
                          ),
                        )
                      : null,
                ),
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  overflowAlignment: OverflowBarAlignment.end,
                  spacing: 8,
                  overflowSpacing: 4,
                  children: [
                    if (onRemove != null)
                      TextButton(
                        onPressed: () {
                          if (!_removing) {
                            setState(() => _removing = true);
                            return;
                          }
                          Navigator.pop(context);
                          onRemove();
                        },
                        child: Text(
                          _removing ? 'Delete photo' : 'Remove photo',
                        ),
                      ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(_removing ? 'Keep photo' : 'Close'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
