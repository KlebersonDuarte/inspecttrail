import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../design/motion.dart';
import '../design/palette.dart';
import '../design/theme.dart';
import '../session/session.dart';
import '../today.dart';
import 'correction.dart';
import 'equipment_label.dart';
import 'inspection/limits.dart';
import 'phone_page.dart';
import 'store/inspection_store.dart';
import 'store/phone_database.dart';
import 'work.dart';

class EquipmentScreen extends ConsumerStatefulWidget {
  const EquipmentScreen(this.id, {this.assignmentId, super.key});

  final String id;

  /// Chosen on the list. A tag that was scanned opens the most urgent work.
  final String? assignmentId;

  @override
  ConsumerState<EquipmentScreen> createState() => _EquipmentScreenState();
}

class _EquipmentScreenState extends ConsumerState<EquipmentScreen> {
  bool _starting = false;

  Future<void> _start(WorkItem work) async {
    setState(() => _starting = true);
    try {
      final id = await ref
          .read(inspectionStoreProvider)
          .start(
            widget.id,
            ref.read(signedInUserProvider)!,
            ref.read(clockProvider)(),
            assignmentId: work.assignment?.id,
          );
      if (mounted) context.pushReplacement('/inspection/$id');
    } on Object {
      if (!mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'The inspection did not start. Check the phone storage and '
              'try again.',
            ),
          ),
        );
    }
  }

  static String _finishedText(Inspection inspection, DateTime today) {
    final when = clockTime(today, inspection.finishedAt!.toLocal());
    return switch (inspection.delivery) {
      Delivery.waiting => 'You finished it $when. It is waiting to be sent.',
      Delivery.sent => 'You finished it $when, and it was sent.',
      Delivery.refused =>
        'You finished it $when, but the server did not accept it.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      equipmentProvider((id: widget.id, assignmentId: widget.assignmentId)),
    );
    final work = state.value;
    if (work == null) {
      return PhonePage(
        title: 'Equipment',
        body: Center(
          child: state.isLoading
              ? const CircularProgressIndicator(semanticsLabel: 'Loading')
              : const Padding(
                  padding: EdgeInsets.all(28),
                  child: Text('This equipment is no longer on this phone.'),
                ),
        ),
      );
    }

    final started = work.inspection != null;
    final previous = work.previous;
    final done = previous != null && work.assignment == null;
    final start = _starting || !(started || work.canStart)
        ? null
        : () => _start(work);
    final reason = work.returnReason;
    final task = work.correctionOf == null ? 'inspection' : 'correction';
    final today = ref.watch(todayProvider);
    void openPrevious() => context.push('/inspection/${previous!.id}');
    return PhonePage(
      title: 'Equipment',
      bottom: done
          ? ShelfButton(
              label: 'See the finished inspection',
              onPressed: openPrevious,
            )
          : ShelfButton(
              label: started ? 'Continue $task' : 'Start $task',
              onPressed: start,
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: LargeTag(
                work: work,
                children: [
                  WorkStatus(work: work, today: today),
                  if (previous != null && reason == null)
                    Text(
                      _finishedText(previous, today),
                      style: archivo(15.5, weight: 600, height: 1.3),
                    )
                  else if (work.dueOn == null && !started)
                    Text(
                      'Not assigned to you. You can inspect it anyway.',
                      style: archivo(15.5, weight: 600, height: 1.3),
                    ),
                ],
              ),
            ),
          ),
          if (reason != null) CorrectionSlip(reason: reason),
          if (previous != null)
            Padding(
              padding: const EdgeInsets.only(top: 22),
              child: Center(
                child: done
                    ? OutlinedButton(
                        onPressed: start,
                        child: const Text('Inspect again'),
                      )
                    : TextButton(
                        onPressed: openPrevious,
                        child: Text(
                          reason == null
                              ? 'See the finished inspection'
                              : 'See the returned inspection',
                        ),
                      ),
              ),
            ),
          const SizedBox(height: 28),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: work.items.isEmpty
                  ? Text(
                      'The checklist of this equipment is not ready. '
                      'Ask your supervisor to publish it.',
                      style: Theme.of(context).textTheme.titleMedium,
                    )
                  : _WhatToCheck(work),
            ),
          ),
        ],
      ),
    );
  }
}

class _WhatToCheck extends StatelessWidget {
  const _WhatToCheck(this.work);

  final WorkItem work;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.sheet,
        boxShadow: [
          BoxShadow(color: palette.shadow, offset: const Offset(3, 4)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                'What to check',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Text(
              '${work.version!.name}, version ${work.version!.number}',
              style: archivo(14.5, color: palette.softInk),
            ),
            const SizedBox(height: 10),
            for (final (index, item) in work.items.indexed) ...[
              const Divider(),
              Arriving(index: index + 2, child: _Item(index + 1, item)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item(this.number, this.item);

  final int number;
  final ChecklistItem item;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          Text(
            '$number',
            style: archivo(
              24,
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
                  item.prompt,
                  style: archivo(
                    16,
                    weight: 560,
                    height: 1.3,
                    color: palette.ink,
                  ),
                ),
                if (limitsOf(item) case final limits?)
                  Text(limits, style: archivo(14, color: palette.softInk)),
                if (item.critical)
                  Text(
                    'Critical',
                    style: archivo(14, weight: 700, color: palette.stamp),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
