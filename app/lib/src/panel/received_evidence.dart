import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../design/motion.dart';
import '../design/palette.dart';
import '../design/photo_dialog.dart';
import '../design/photo_print.dart';
import '../design/signature_sheet.dart';
import '../design/theme.dart';
import 'attempt.dart';
import 'evidence_package.dart';
import 'received.dart';

class ReceivedPhotos extends ConsumerWidget {
  const ReceivedPhotos({
    required this.inspectionId,
    required this.fileIds,
    super.key,
  });

  final String inspectionId;
  final List<String> fileIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final files = [
      for (final id in fileIds)
        receivedFileProvider((inspectionId: inspectionId, fileId: id)),
    ];
    final contents = [for (final file in files) ref.watch(file)];
    final failure = contents
        .where((content) => content.hasError)
        .firstOrNull
        ?.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            for (final (index, content) in contents.indexed)
              PhotoPrint(
                label: content.hasError
                    ? 'Photo ${index + 1} did not load. Try again'
                    : 'Photo ${index + 1}',
                image: switch (content.value) {
                  null => null,
                  final bytes => MemoryImage(bytes),
                },
                placeholder: content.hasError && !content.isLoading
                    ? Icons.broken_image_sharp
                    : null,
                size: 92,
                degrees: photoTilt(index),
                onTap: switch (content) {
                  AsyncValue(:final value?) => () => showHangingDialog<void>(
                    context: context,
                    builder: (_) => PhotoDialog(image: MemoryImage(value)),
                  ),
                  AsyncError() => () => ref.invalidate(files[index]),
                  _ => null,
                },
              ),
          ],
        ),
        if (failure != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              failure is RefusedException
                  ? failure.message
                  : 'A photo did not load. Select it to try again.',
              style: archivo(
                14.5,
                weight: 620,
                color: Palette.of(context).stamp,
              ),
            ),
          ),
      ],
    );
  }
}

class ReceivedSignature extends ConsumerWidget {
  const ReceivedSignature(this.details, {super.key});

  final InspectionDetails details;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = switch (details.signatureId) {
      null => null,
      final id => receivedFileProvider((
        inspectionId: details.summary.id,
        fileId: id,
      )),
    };
    final content = file == null ? null : ref.watch(file);
    final name = details.signer;
    return SignatureSheet(
      drawing: content?.value,
      text: [
        ?name,
        if (details.signatureAbsence case final reason?)
          'Nobody signed. $reason',
        if (content?.error case final error?) failureMessage(error),
      ].join('\n'),
      action: content != null && content.hasError
          ? TextButton(
              onPressed: () => ref.invalidate(file!),
              child: const Text('Try again'),
            )
          : null,
    );
  }
}

/// What the seal says, and the package that proves it outside of the panel.
class SealReport extends ConsumerStatefulWidget {
  const SealReport(this.details, {super.key});

  final InspectionDetails details;

  @override
  ConsumerState<SealReport> createState() => _SealReportState();
}

class _SealReportState extends ConsumerState<SealReport> {
  String? _downloading;

  Future<void> _download(String path, String name, String type) async {
    final summary = widget.details.summary;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _downloading = name);
    await attempt(context, () async {
      final file = await ref
          .read(apiClientProvider)
          .bytes('/inspections/${summary.id}/$path');
      final id = summary.id.substring(0, min(8, summary.id.length));
      final ending = type.split('/').last;
      if (!saveFile('$name-${summary.code}-$id.$ending', type, file)) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Open the panel in a browser to save the file.'),
          ),
        );
      }
    });
    if (mounted) setState(() => _downloading = null);
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final seal = widget.details.seal;
    final broken = seal.state == SealState.broken;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            broken ? 'The seal is broken' : 'The seal is whole',
            style: archivo(
              18,
              weight: 740,
              color: broken ? palette.stamp : palette.ink,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(switch (seal.state) {
          SealState.whole =>
            'The answers did not change since the phone sealed them, and '
                'each photo is checked when it opens. The proof has '
                'everything, and anyone can check it without this panel.',
          SealState.copyDiffers =>
            'The answers and the proof are the ones that the phone sealed. '
                'Only the copy that the server uses for its lists is '
                'different, so the result or the times above can be wrong. '
                'Tell who takes care of the server.',
          SealState.broken =>
            '${seal.problem} Do not rely on it, and tell who takes care of '
                'the server.',
        }, style: archivo(15, height: 1.4, color: palette.ink)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (path, name, type, icon, shown) in [
              (
                'report?${Uri(queryParameters: {'timeZone': ?localTimeZone()}).query}',
                'report',
                'application/pdf',
                Icons.description_sharp,
                seal.state == SealState.whole,
              ),
              (
                'package',
                'evidence',
                'application/zip',
                Icons.download_sharp,
                !broken,
              ),
            ])
              if (shown)
                OutlinedButton.icon(
                  onPressed: _downloading != null
                      ? null
                      : () => _download(path, name, type),
                  icon: Icon(icon),
                  label: Text(
                    _downloading == name
                        ? 'Preparing'
                        : name == 'report'
                        ? 'Download report'
                        : 'Download proof',
                  ),
                ),
            const TextButton(
              onPressed: openVerifier,
              child: Text('Open the verifier'),
            ),
          ],
        ),
      ],
    );
  }
}
