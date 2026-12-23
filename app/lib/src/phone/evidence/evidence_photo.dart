import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/motion.dart';
import '../../design/photo_dialog.dart';
import '../../design/photo_print.dart';
import '../store/phone_database.dart';
import '../work.dart';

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
      degrees: photoTilt(index),
      develops: develops,
      onTap: bytes == null
          ? null
          : () => showHangingDialog<void>(
              context: context,
              builder: (_) =>
                  PhotoDialog(image: MemoryImage(bytes), onRemove: onRemove),
            ),
    );
  }
}
