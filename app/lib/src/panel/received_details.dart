import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../counting.dart';
import '../dates.dart';
import '../design/motion.dart';
import '../design/palette.dart';
import '../design/security_seal.dart';
import '../design/stamp.dart';
import '../design/tag.dart';
import '../design/theme.dart';
import '../today.dart';
import 'panel_shell.dart';
import 'received.dart';
import 'received_evidence.dart';
import 'received_review.dart';
import 'ticket_slip.dart';

class ReceivedDetails extends ConsumerWidget {
  const ReceivedDetails({
    required this.inspectionId,
    required this.onClose,
    required this.onOpen,
    super.key,
  });

  final String inspectionId;
  final VoidCallback onClose;

  /// Opens the other end of a correction.
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(receivedProvider.select((list) => list.value?.toReview), (
      before,
      now,
    ) {
      if (before != null && now != null) {
        ref.invalidate(receivedDetailsProvider(inspectionId));
      }
    });
    final close = Align(
      alignment: Alignment.centerRight,
      child: IconButton(
        tooltip: 'Close details',
        icon: const Icon(Icons.close_sharp),
        onPressed: onClose,
      ),
    );
    return switch (ref.watch(receivedDetailsProvider(inspectionId))) {
      AsyncValue(:final value?) => _Report(
        details: value,
        today: ref.watch(todayProvider),
        onClose: onClose,
        onOpen: onOpen,
      ),
      AsyncError(:final error) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          close,
          Flexible(
            child: LoadFailure(
              error: error,
              onRetry: () =>
                  ref.invalidate(receivedDetailsProvider(inspectionId)),
            ),
          ),
        ],
      ),
      _ => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          close,
          const Padding(
            padding: EdgeInsets.all(48),
            child: CircularProgressIndicator(semanticsLabel: 'Loading'),
          ),
        ],
      ),
    };
  }
}

class _Report extends StatelessWidget {
  const _Report({
    required this.details,
    required this.today,
    required this.onClose,
    required this.onOpen,
  });

  final InspectionDetails details;
  final DateTime today;
  final VoidCallback onClose;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final summary = details.summary;
    final minutes = summary.finishedAt.difference(summary.startedAt).inMinutes;
    final report = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: 'Close details',
              icon: const Icon(Icons.close_sharp),
              onPressed: onClose,
            ),
          ),
          Center(child: _SealedTag(details)),
          const SizedBox(height: 20),
          Text(
            [
              '${summary.technician} finished it '
                  '${clockTime(today, summary.finishedAt)}'
                  '${minutes > 0 ? ', after ${_length(minutes)}' : ''}.',
              'It arrived ${clockTime(today, summary.submittedAt)}.',
              if (details.checklistVersion case final version?)
                'Checklist version $version.',
            ].join('\n'),
            style: archivo(15, height: 1.45, color: palette.ink),
          ),
          for (final flag in summary.flags)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ColoredBox(
                color: Palette.tag,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 10,
                    children: [
                      const Icon(
                        Icons.flag_sharp,
                        size: 20,
                        color: Palette.tagStamp,
                      ),
                      Expanded(
                        child: Text(
                          flag.reason,
                          style: archivo(
                            14.5,
                            weight: 600,
                            height: 1.3,
                            color: Palette.tagInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 20),
          Revealing(
            child: ReviewNote(details: details, onOpen: onOpen),
          ),
          if (summary.review != null || summary.correctionOf != null)
            const SizedBox(height: 22),
          SealReport(details),
          const SizedBox(height: 18),
          if (details.answers == null)
            Text(
              'The sealed document was damaged on the server, so the answers '
              'cannot be shown.',
              style: archivo(15, height: 1.4, color: palette.ink),
            ),
          for (final (index, answer)
              in (details.answers ?? const <ReceivedAnswer>[]).indexed) ...[
            const Divider(),
            Arriving(
              index: index,
              child: _AnswerRow(
                inspectionId: summary.id,
                number: index + 1,
                answer: answer,
              ),
            ),
          ],
          if (details.answers != null) ...[
            const Divider(),
            const SizedBox(height: 12),
            ReceivedSignature(details),
          ],
        ],
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(child: report),
        Revealing(child: summary.review == null ? DecisionBar(details) : null),
      ],
    );
  }

  static String _length(int minutes) => switch (minutes) {
    < 120 => counted(minutes, 'minute'),
    < 2880 => counted(minutes ~/ 60, 'hour'),
    _ => counted(minutes ~/ 1440, 'day'),
  };
}

class _SealedTag extends StatelessWidget {
  const _SealedTag(this.details);

  static const _holeRadius = 8.0;

  final InspectionDetails details;

  @override
  Widget build(BuildContext context) {
    final summary = details.summary;
    return HangingTag(
      stringLength: SecuritySeal.height,
      seal: SecuritySeal(
        text: sealText(details.seal.receipt),
        holeRadius: _holeRadius,
        closes: true,
        broken: details.seal.state == SealState.broken,
      ),
      holeRadius: _holeRadius,
      degrees: 5,
      child: MergeSemantics(
        child: TagCard(
          cut: 24,
          holeRadius: _holeRadius,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
          child: SizedBox(
            width: 280,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    summary.code,
                    style: archivo(
                      50,
                      weight: 850,
                      width: LetterWidth.condensed,
                      height: 1.05,
                    ),
                  ),
                ),
                Text(
                  summary.name,
                  style: archivo(17, weight: 700, height: 1.25),
                ),
                Text(summary.site, style: archivo(15, height: 1.35)),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: Stamp(
                    label: summary.failed ? 'Failed' : 'Passed',
                    color: summary.failed ? Palette.tagStamp : Palette.tagPass,
                    degrees: -6,
                    size: 26,
                    slams: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AnswerRow extends StatelessWidget {
  const _AnswerRow({
    required this.inspectionId,
    required this.number,
    required this.answer,
  });

  final String inspectionId;
  final int number;
  final ReceivedAnswer answer;

  String get _result {
    if (answer.empty) return 'Left empty';
    if (answer.notApplicable) return 'Not applicable';
    final unit = answer.unit == null ? '' : ' ${answer.unit}';
    return switch (answer.value) {
      _ when answer.isCheck => answer.failed ? 'Fail' : 'Pass',
      final value => '$value$unit',
    };
  }

  String? get _limits {
    final unit = answer.unit == null ? '' : ' ${answer.unit}';
    return switch ((answer.minimum, answer.maximum)) {
      (final minimum?, final maximum?) =>
        'Accepted from $minimum to $maximum$unit',
      (final minimum?, null) => 'Accepted from $minimum$unit',
      (null, final maximum?) => 'Accepted up to $maximum$unit',
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final row = MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 14,
          children: [
            Text(
              '$number',
              style: archivo(
                22,
                weight: 820,
                width: LetterWidth.condensed,
                height: 1,
                color: palette.ink,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    answer.prompt,
                    style: archivo(14.5, height: 1.3, color: palette.ink),
                  ),
                  Text(
                    _result,
                    style: archivo(
                      16,
                      weight: 720,
                      height: 1.3,
                      color: answer.failed ? palette.stamp : palette.ink,
                    ),
                  ),
                  if (_limits case final limits?)
                    Text(limits, style: archivo(13.5, color: palette.softInk)),
                  if (answer.note.isNotEmpty)
                    Text(
                      answer.note,
                      style: archivo(14.5, height: 1.3, color: palette.softInk),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (answer.photos.isEmpty && answer.ticket == null) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        if (answer.photos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 28, bottom: 14),
            child: ReceivedPhotos(
              inspectionId: inspectionId,
              fileIds: answer.photos,
            ),
          ),
        if (answer.ticket case final ticket?)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: TicketSlip(ticket),
          ),
      ],
    );
  }
}
