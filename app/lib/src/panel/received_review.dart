import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../dates.dart';
import '../design/motion.dart';
import '../design/palette.dart';
import '../design/rail.dart';
import '../design/return_slip.dart';
import '../design/stamp.dart';
import '../design/theme.dart';
import '../today.dart';
import '../typed_text.dart';
import 'assignment_dialog.dart';
import 'attempt.dart';
import 'catalog.dart';
import 'catalog_forms.dart';
import 'models.dart';
import 'panel_shell.dart';
import 'received.dart';
import 'review.dart';

/// What was decided, and where the correction is.
class ReviewNote extends ConsumerWidget {
  const ReviewNote({required this.details, required this.onOpen, super.key});

  final InspectionDetails details;
  final ValueChanged<String> onOpen;

  Future<void> _askAgain(BuildContext context, WidgetRef ref) async {
    final summary = details.summary;
    await attempt(
      context,
      () => ref
          .read(catalogProvider.notifier)
          .askAgain(details.correction!.assignmentId),
      done: 'The correction of ${summary.code} is asked again.',
    );
    ref.invalidate(receivedDetailsProvider(summary.id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final summary = details.summary;
    final review = summary.review;
    final correction = details.correction;
    final today = ref.watch(todayProvider);
    final style = archivo(15, height: 1.4, color: palette.ink);
    final assignment = correction == null
        ? null
        : ref.watch(
            catalogProvider.select(
              (catalog) =>
                  catalog.value?.assignmentWith(correction.assignmentId),
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (summary.correctionOf case final returned?)
          _Linked(
            text: 'It answers an inspection that was returned.',
            label: 'Open the returned one',
            onPressed: () => onOpen(returned),
          ),
        if (review != null && review.approved)
          Row(
            spacing: 18,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Stamp(
                  key: const ValueKey('approved'),
                  label: review.label,
                  color: palette.pass,
                  size: 24,
                  slams: true,
                ),
              ),
              Expanded(child: Text(_by(review, today), style: style)),
            ],
          ),
        if (review != null && !review.approved)
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 14, 2, 4),
            child: ReturnSlip(
              title: 'Returned for correction',
              reason: review.reason ?? '',
              detail: _by(review, today),
            ),
          ),
        if (correction?.inspectionId case final answered?)
          _Linked(
            text: correction!.open
                ? 'A correction arrived late, from an earlier technician.'
                : 'The correction arrived.',
            label: 'Open the correction',
            onPressed: () => onOpen(answered),
          ),
        if (correction != null &&
            correction.cancelled &&
            correction.inspectionId == null)
          _Linked(
            text: 'The correction was cancelled.',
            label: 'Ask again',
            onPressed: () => unawaited(_askAgain(context, ref)),
          ),
        if (correction != null && correction.open)
          _Linked(
            text: correction.technicianLeft
                ? '${correction.technician} no longer has access. Choose who '
                      'corrects it.'
                : '${correction.technician} still has to correct it. '
                      '${dueText(today, correction.dueOn)}.',
            label: 'Change correction',
            onPressed: assignment == null
                ? null
                : () async {
                    final catalog = ref.read(catalogProvider).requireValue;
                    await showAssignmentDialog(
                      context,
                      catalog.equipmentOf(assignment),
                      assignment: assignment,
                    );
                    if (context.mounted) {
                      ref.invalidate(receivedDetailsProvider(summary.id));
                    }
                  },
          ),
      ],
    );
  }

  static String _by(Review review, DateTime today) =>
      '${review.supervisor}, ${clockTime(today, review.decidedAt)}.';
}

class _Linked extends StatelessWidget {
  const _Linked({
    required this.text,
    required this.label,
    required this.onPressed,
  });

  final String text;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: palette.action, width: 4)),
        color: palette.wallShade,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text, style: archivo(15, height: 1.35, color: palette.ink)),
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: onPressed,
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}

/// Stays in reach while the answers scroll.
class DecisionBar extends StatelessWidget {
  const DecisionBar(this.details, {super.key});

  final InspectionDetails details;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final whole = details.seal.state == SealState.whole;
    return ColoredBox(
      color: palette.structure,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Rail(height: 8),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                if (!whole)
                  Text(
                    'The server cannot prove this inspection, so it can only '
                    'be returned.',
                    style: archivo(
                      14.5,
                      height: 1.3,
                      color: palette.onStructure,
                    ),
                  ),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.end,
                  children: [
                    OutlinedButton.icon(
                      style:
                          OutlinedButton.styleFrom(
                            foregroundColor: palette.onStructure,
                          ).copyWith(
                            side: focusRing(
                              Palette.tag,
                              idle: BorderSide(
                                color: palette.onStructure,
                                width: 1.4,
                              ),
                            ),
                          ),
                      onPressed: () => showHangingDialog<void>(
                        context: context,
                        builder: (_) => _ReturnDialog(details.summary),
                      ),
                      icon: const Icon(Icons.undo_sharp),
                      label: const Text('Return'),
                    ),
                    if (whole)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Palette.tag,
                          foregroundColor: Palette.tagInk,
                        ).copyWith(side: focusRing(Palette.tagInk)),
                        onPressed: () => showHangingDialog<void>(
                          context: context,
                          builder: (_) => _ApproveDialog(details.summary),
                        ),
                        icon: const Icon(Icons.approval_sharp),
                        label: const Text('Approve'),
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

/// Closes the dialog also when someone else decided before.
Future<bool> _decide(
  BuildContext context,
  Future<void> Function() decision, {
  required String done,
}) async {
  var late = false;
  final decided = await attempt(context, () async {
    try {
      await decision();
    } on RefusedException catch (refusal) {
      late = refusal.code == 'already_reviewed';
      rethrow;
    }
  }, done: done);
  return decided || late;
}

class _ApproveDialog extends ConsumerStatefulWidget {
  const _ApproveDialog(this.inspection);

  final ReceivedInspection inspection;

  @override
  ConsumerState<_ApproveDialog> createState() => _ApproveDialogState();
}

class _ApproveDialogState extends ConsumerState<_ApproveDialog> {
  bool _busy = false;

  Future<void> _approve() async {
    if (_busy) return;
    setState(() => _busy = true);
    final inspection = widget.inspection;
    final decided = await _decide(
      context,
      () => ref.read(receivedProvider.notifier).approve(inspection.id),
      done: '${inspection.code} approved.',
    );
    if (!mounted) return;
    if (decided) return closeDialog(context);
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text('Approve ${widget.inspection.code}?'),
    content: SizedBox(
      width: 380,
      child: Text(
        widget.inspection.failed
            ? 'This accepts the record of the inspection. The equipment '
                  'failed, and still needs to be repaired. The decision is '
                  'final.'
            : 'This accepts the record of the inspection. The decision is '
                  'final.',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Keep reviewing'),
      ),
      FilledButton(
        onPressed: _busy ? null : _approve,
        child: const Text('Approve inspection'),
      ),
    ],
  );
}

class _ReturnDialog extends ConsumerStatefulWidget {
  const _ReturnDialog(this.inspection);

  final ReceivedInspection inspection;

  @override
  ConsumerState<_ReturnDialog> createState() => _ReturnDialogState();
}

class _ReturnDialogState extends ConsumerState<_ReturnDialog> {
  static final _lines = RegExp(r'\s*[\r\n\t]+\s*');

  final _reason = TextEditingController();
  late String? _technicianId = widget.inspection.technicianId;
  DateTime? _picked;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      switch (ref.watch(catalogProvider).value) {
        final catalog? => _form(context, catalog),
        null => AlertDialog(
          content: SizedBox(
            width: 400,
            height: 200,
            child: CatalogView(builder: (_, _) => const SizedBox()),
          ),
        ),
      };

  Widget _form(BuildContext context, Catalog catalog) {
    final inspection = widget.inspection;
    final today = ref.watch(todayProvider);
    final dueOn = switch (_picked) {
      final picked? when !picked.isBefore(today) => picked,
      _ => today,
    };
    final technicians = [
      for (final item in catalog.technicians)
        if (item.active) item,
    ];
    final technician = technicians
        .where((item) => item.id == _technicianId)
        .firstOrNull;
    return FormDialog(
      title: 'Return ${inspection.code}',
      action: 'Return inspection',
      onSave: () => _decide(
        context,
        () => ref
            .read(receivedProvider.notifier)
            .giveBack(
              inspection.id,
              reason: _reason.text.trim(),
              technicianId: _technicianId!,
              dueOn: dueOn,
            ),
        done: '${inspection.code} returned to ${technician?.name}.',
      ),
      children: [
        const Text(
          'The technician inspects the equipment again and answers your '
          'reason. The decision is final.',
        ),
        TextFormField(
          controller: _reason,
          autofocus: true,
          minLines: 2,
          maxLines: 6,
          maxLength: 500,
          maxLengthEnforcement: MaxLengthEnforcement.none,
          buildCounter: (
            _, {
            required currentLength,
            required isFocused,
            maxLength,
          }) => Text('${_reason.text.length}/$maxLength'),
          inputFormatters: [
            FilteringTextInputFormatter.deny(_lines, replacementString: ' '),
            const TextLimit(500),
          ],
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'What to correct'),
          validator: (value) => value!.trim().isEmpty
              ? 'Say what the technician has to correct.'
              : null,
        ),
        DropdownButtonFormField<String>(
          initialValue: technician?.id,
          isExpanded: true,
          style: Theme.of(context).textTheme.bodyLarge,
          decoration: const InputDecoration(labelText: 'Technician'),
          validator: (value) => value == null ? 'Choose a technician.' : null,
          items: [
            for (final Technician item in technicians)
              DropdownMenuItem(value: item.id, child: Text(item.name)),
          ],
          onChanged: (value) => setState(() => _technicianId = value),
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.event_sharp),
          label: Text(dueText(today, dueOn)),
          onPressed: () async {
            final date = await pickDueDate(context, today, initial: dueOn);
            if (date != null && mounted) setState(() => _picked = date);
          },
        ),
      ],
    );
  }
}
