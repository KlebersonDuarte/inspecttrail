import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../design/motion.dart';
import '../today.dart';
import 'attempt.dart';
import 'catalog.dart';
import 'missing_equipment.dart';
import 'models.dart';

Future<DateTime?> pickDueDate(
  BuildContext context,
  DateTime today, {
  DateTime? initial,
}) => showDatePicker(
  context: context,
  firstDate: today,
  lastDate: addDays(today, 730),
  initialDate: initial == null || initial.isBefore(today) ? today : initial,
  helpText: 'Inspection due on',
  builder: (_, child) => SettlingDialog(child: child!),
);

Future<bool> assignEquipment(
  BuildContext context,
  WidgetRef ref,
  Equipment equipment,
  Technician technician,
  DateTime dueOn,
) => attempt(
  context,
  () => ref
      .read(catalogProvider.notifier)
      .assign(equipment, technician.id, dueOn),
  done: '${equipment.code} assigned to ${technician.name}.',
);

Future<bool> moveAssignment(
  BuildContext context,
  WidgetRef ref,
  Assignment assignment,
  Technician technician,
  DateTime dueOn,
) async {
  if (technician.id == assignment.technicianId && dueOn == assignment.dueOn) {
    return true;
  }
  final controller = ref.read(catalogProvider.notifier);
  final equipment = ref
      .read(catalogProvider)
      .requireValue
      .equipmentOf(assignment);
  final today = ref.read(todayProvider);
  final canGoBack =
      dueOn == assignment.dueOn || !assignment.dueOn.isBefore(today);
  final messenger = ScaffoldMessenger.of(context);
  Future<void> move(Assignment from, String technicianId, DateTime day) async {
    if (await controller.move(from, technicianId, day)) {
      _tellArrived(messenger, equipment);
    }
  }

  return attempt(
    context,
    () => move(assignment, technician.id, dueOn),
    done:
        '${equipment.code} is with ${technician.name}. '
        '${dueText(today, dueOn)}.',
    undo: canGoBack
        ? () => move(
            assignment.moveTo(technician.id, dueOn),
            assignment.technicianId,
            assignment.dueOn,
          )
        : null,
  );
}

Future<bool> cancelAssignment(
  BuildContext context,
  WidgetRef ref,
  Assignment assignment,
) {
  final controller = ref.read(catalogProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);
  final equipment = ref
      .read(catalogProvider)
      .requireValue
      .equipmentOf(assignment);
  return attempt(
    context,
    () => controller.cancel(assignment),
    done: assignment.isCorrection
        ? 'Correction of ${equipment.code} cancelled.'
        : 'Inspection of ${equipment.code} cancelled.',
    undo: () async {
      if (await controller.reopen(assignment)) {
        _tellArrived(messenger, equipment);
      }
    },
  );
}

/// After the message of the change itself, which is shown meanwhile.
void _tellArrived(ScaffoldMessengerState messenger, Equipment equipment) =>
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!messenger.mounted) return;
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'The inspection of ${equipment.code} had already arrived.',
            ),
          ),
        );
    });

Future<void> showAssignmentDialog(
  BuildContext context,
  Equipment equipment, {
  Assignment? assignment,
}) => showHangingDialog(
  context: context,
  builder: (_) => _AssignmentDialog(equipment, assignment),
);

class _AssignmentDialog extends ConsumerStatefulWidget {
  const _AssignmentDialog(this.equipment, this.assignment);

  final Equipment equipment;
  final Assignment? assignment;

  @override
  ConsumerState<_AssignmentDialog> createState() => _AssignmentDialogState();
}

class _AssignmentDialogState extends ConsumerState<_AssignmentDialog> {
  DateTime? _picked;
  late String? _technicianId = _technicians
      .where((item) => item.id == widget.assignment?.technicianId)
      .firstOrNull
      ?.id;
  bool _busy = false;

  List<Technician> get _technicians => [
    for (final item in ref.read(catalogProvider).requireValue.technicians)
      if (item.active) item,
  ];

  Future<void> _run(Future<bool> Function() change) async {
    setState(() => _busy = true);
    final done = await change();
    if (!mounted) return;
    if (done) {
      Navigator.pop(context);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final assignment = widget.assignment;
    final catalog = ref.watch(catalogProvider).requireValue;
    final equipment = catalog.equipmentWith(widget.equipment.id);
    if (equipment == null) {
      return Dialog(
        child: SizedBox(
          width: 360,
          child: MissingEquipment(
            code: widget.equipment.code,
            onClose: () => Navigator.pop(context),
          ),
        ),
      );
    }
    final site = catalog.siteOf(equipment);
    final today = ref.watch(todayProvider);
    final dueOn = _picked ?? assignment?.dueOn ?? today;
    final technicians = _technicians;
    final technician = technicians
        .where((item) => item.id == _technicianId)
        .firstOrNull;

    return AlertDialog(
      scrollable: true,
      title: Text(
        assignment == null
            ? 'Assign ${equipment.code}'
            : assignment.isCorrection
            ? 'Correction of ${equipment.code}'
            : 'Inspection of ${equipment.code}',
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(equipment.name),
            Text(
              '${site.name}, ${site.address}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              initialValue: technician?.id,
              isExpanded: true,
              style: Theme.of(context).textTheme.bodyLarge,
              decoration: const InputDecoration(labelText: 'Technician'),
              items: [
                for (final item in technicians)
                  DropdownMenuItem(value: item.id, child: Text(item.name)),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _technicianId = value),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              icon: const Icon(Icons.event_sharp),
              label: Text(dueText(today, dueOn)),
              onPressed: _busy
                  ? null
                  : () async {
                      final date = await pickDueDate(
                        context,
                        ref.read(todayProvider),
                        initial: dueOn,
                      );
                      if (date != null) setState(() => _picked = date);
                    },
            ),
          ],
        ),
      ),
      actions: [
        if (assignment != null)
          TextButton(
            onPressed: _busy
                ? null
                : () => _run(() => cancelAssignment(context, ref, assignment)),
            child: Text(
              assignment.isCorrection
                  ? 'Cancel correction'
                  : 'Cancel inspection',
            ),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: _busy || technician == null
              ? null
              : () => _run(
                  () => assignment == null
                      ? assignEquipment(
                          context,
                          ref,
                          equipment,
                          technician,
                          dueOn,
                        )
                      : moveAssignment(
                          context,
                          ref,
                          assignment,
                          technician,
                          dueOn,
                        ),
                ),
          child: Text(assignment == null ? 'Assign' : 'Save changes'),
        ),
      ],
    );
  }
}
