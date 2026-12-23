import 'package:material_ui/material_ui.dart';

import '../../design/motion.dart';
import '../../design/palette.dart';
import '../../design/theme.dart';
import '../store/phone_database.dart';
import 'evidence_photo.dart';

/// The photos of one question.
class PhotoTray extends StatelessWidget {
  const PhotoTray({
    required this.photos,
    required this.needed,
    required this.problem,
    required this.onTake,
    required this.onRemove,
    super.key,
  });

  final List<EvidenceFile> photos;
  final bool needed;
  final String? problem;
  final VoidCallback onTake;
  final ValueChanged<EvidenceFile> onRemove;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Revealing(
          child: needed
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'This failure needs a photo.',
                    style: archivo(16.5, weight: 700, color: palette.stamp),
                  ),
                )
              : null,
        ),
        Revealing(
          child: photos.isEmpty
              ? null
              : Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 14,
                      runSpacing: 12,
                      children: [
                        for (final (index, photo) in photos.indexed)
                          EvidencePhoto(
                            key: ValueKey(photo.id),
                            file: photo,
                            index: index,
                            onRemove: () => onRemove(photo),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
        if (problem case final problem?)
          Text(problem, style: archivo(15, color: palette.softInk))
        else
          OutlinedButton.icon(
            onPressed: onTake,
            icon: const Icon(Icons.photo_camera_sharp),
            label: Text(photos.isEmpty ? 'Take a photo' : 'Take another photo'),
          ),
      ],
    );
  }
}
