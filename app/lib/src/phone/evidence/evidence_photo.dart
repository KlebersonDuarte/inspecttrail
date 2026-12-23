import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/motion.dart';
import '../../design/palette.dart';
import '../../design/photo_print.dart';
import '../../design/theme.dart';
import '../store/phone_database.dart';
import '../work.dart';

const _tilts = [-2.5, 1.8, -1.2, 2.6, -1.8];

class EvidencePhoto extends ConsumerWidget {
  const EvidencePhoto({
    required this.file,
    required this.index,
    this.size = 104,
    this.develops = false,
    this.onRemove,
    super.key,
  });

  final EvidenceFile file;
  final int index;
  final double size;
  final bool develops;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = ref.watch(evidenceProvider(file.id));
    final bytes = content.value;
    final delivered = content.hasValue && bytes == null;
    return PhotoPrint(
      label: delivered
          ? 'Photo ${index + 1}, on the server'
          : 'Photo ${index + 1}',
      image: bytes == null ? null : MemoryImage(bytes),
      placeholder: delivered
          ? Icons.cloud_done_sharp
          : content.hasError
          ? Icons.broken_image_sharp
          : null,
      size: size,
      degrees: _tilts[index % _tilts.length],
      develops: develops,
      onTap: bytes == null
          ? null
          : () => showHangingDialog<void>(
              context: context,
              builder: (_) =>
                  _PhotoDialog(image: MemoryImage(bytes), onRemove: onRemove),
            ),
    );
  }
}

class _PhotoDialog extends StatefulWidget {
  const _PhotoDialog({required this.image, required this.onRemove});

  final ImageProvider image;
  final VoidCallback? onRemove;

  @override
  State<_PhotoDialog> createState() => _PhotoDialogState();
}

class _PhotoDialogState extends State<_PhotoDialog> {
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
