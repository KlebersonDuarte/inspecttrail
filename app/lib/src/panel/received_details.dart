import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../design/motion.dart';
import '../design/palette.dart';
import '../design/stamp.dart';
import '../design/theme.dart';
import '../today.dart';
import 'panel_shell.dart';
import 'received.dart';

class ReceivedDetails extends ConsumerWidget {
  const ReceivedDetails({
    required this.inspectionId,
    required this.onClose,
    super.key,
  });

  final String inspectionId;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
  });

  final InspectionDetails details;
  final DateTime today;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final summary = details.summary;
    final minutes = summary.finishedAt.difference(summary.startedAt).inMinutes;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  summary.code,
                  style: archivo(
                    38,
                    weight: 850,
                    width: LetterWidth.condensed,
                    height: 1,
                    color: palette.ink,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close details',
                icon: const Icon(Icons.close_sharp),
                onPressed: onClose,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(summary.name, style: Theme.of(context).textTheme.titleMedium),
          Text(summary.site, style: archivo(14.5, color: palette.softInk)),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: Stamp(
              label: summary.failed ? 'Failed' : 'Passed',
              color: summary.failed ? palette.stamp : palette.pass,
              degrees: -4,
              size: 26,
              slams: true,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            [
              '${summary.technician} finished it '
                  '${clockTime(today, summary.finishedAt)}'
                  '${minutes > 0 ? ', after ${_length(minutes)}' : ''}.',
              'It arrived ${clockTime(today, summary.submittedAt)}.',
              'Checklist version ${details.checklistVersion}.',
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
          for (final (index, answer) in details.answers.indexed) ...[
            const Divider(),
            Arriving(
              index: index,
              child: _AnswerRow(number: index + 1, answer: answer),
            ),
          ],
        ],
      ),
    );
  }

  static String _length(int minutes) => switch (minutes) {
    1 => '1 minute',
    < 120 => '$minutes minutes',
    < 2880 => '${minutes ~/ 60} hours',
    _ => '${minutes ~/ 1440} days',
  };
}

class _AnswerRow extends StatelessWidget {
  const _AnswerRow({required this.number, required this.answer});

  final int number;
  final ReceivedAnswer answer;

  String get _result {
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
    return MergeSemantics(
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
  }
}
