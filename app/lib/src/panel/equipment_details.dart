import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../dates.dart';
import '../design/motion.dart';
import '../design/palette.dart';
import '../design/theme.dart';
import '../session/session.dart';
import '../today.dart';
import 'assignment_dialog.dart';
import 'attempt.dart';
import 'catalog.dart';
import 'catalog_forms.dart';
import 'missing_equipment.dart';
import 'models.dart';
import 'print_label.dart';

final _labelProvider = FutureProvider.autoDispose.family<String, String>((
  ref,
  equipmentId,
) {
  ref.watch(
    catalogProvider.select(
      (catalog) => switch (catalog.value) {
        final catalog? => switch (catalog.equipmentWith(equipmentId)) {
          final item? => (item.name, catalog.siteOf(item).name),
          null => null,
        },
        null => null,
      },
    ),
  );
  return guardSession(
    ref,
    () => ref.read(apiClientProvider).text('/equipment/$equipmentId/label'),
  );
}, retry: (_, _) => null);

class EquipmentDetails extends ConsumerWidget {
  const EquipmentDetails({
    required this.equipmentId,
    required this.onClose,
    super.key,
  });

  final String equipmentId;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final catalog = ref.watch(catalogProvider).requireValue;
    final equipment = catalog.equipmentWith(equipmentId);
    if (equipment == null) return MissingEquipment(onClose: onClose);
    final assignment = catalog.assignmentOf(equipment);
    final checklist = catalog.checklistOf(equipment);
    final label = ref.watch(_labelProvider(equipmentId));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  equipment.code,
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
          Text(equipment.name, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            '${catalog.siteOf(equipment).name}\n${checklist.name} checklist',
            style: archivo(14.5, color: palette.softInk),
          ),
          const SizedBox(height: 16),
          Text(
            _status(equipment, assignment, catalog, ref.watch(todayProvider)),
            style: archivo(15, weight: 580, color: palette.ink),
          ),
          const SizedBox(height: 14),
          if (assignment != null || catalog.canAssign(equipment))
            FilledButton(
              onPressed: () => showAssignmentDialog(
                context,
                equipment,
                assignment: assignment,
              ),
              child: Text(
                assignment == null ? 'Assign inspection' : 'Change inspection',
              ),
            ),
          for (final correction in catalog.correctionsOf(equipment))
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${catalog.technicianOf(correction).name} has to correct the '
                    'last inspection. '
                    '${dueText(ref.watch(todayProvider), correction.dueOn)}.',
                    style: archivo(15, weight: 580, color: palette.ink),
                  ),
                  TextButton(
                    onPressed: () => showAssignmentDialog(
                      context,
                      equipment,
                      assignment: correction,
                    ),
                    child: const Text('Change correction'),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () =>
                      showEquipmentDialog(context, equipment: equipment),
                  child: const Text('Edit'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => attempt(
                    context,
                    () => ref
                        .read(catalogProvider.notifier)
                        .setActive(equipment, active: !equipment.active),
                    done: equipment.active
                        ? '${equipment.code} deactivated.'
                        : '${equipment.code} activated.',
                  ),
                  child: Text(equipment.active ? 'Deactivate' : 'Activate'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          DecoratedBox(
            decoration: BoxDecoration(color: palette.wallShade),
            child: SizedBox(
              height: 330,
              child: switch (label) {
                AsyncData(:final value) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: Swinging(
                    followsPointer: true,
                    child: SvgPicture.string(
                      value,
                      semanticsLabel: 'Label of ${equipment.code}',
                    ),
                  ),
                ),
                AsyncError(:final error) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      failureMessage(error),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                _ => const Center(child: CircularProgressIndicator()),
              },
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: const Icon(Icons.print_sharp),
            label: const Text('Print label'),
            onPressed: switch (label) {
              AsyncData(:final value) => () async {
                final messenger = ScaffoldMessenger.of(context);
                if (await printLabel(value)) return;
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Open the panel in a browser to print.'),
                  ),
                );
              },
              _ => null,
            },
          ),
        ],
      ),
    );
  }

  static String _status(
    Equipment equipment,
    Assignment? assignment,
    Catalog catalog,
    DateTime today,
  ) {
    if (assignment != null) {
      return '${dueText(today, assignment.dueOn)}, '
          'with ${catalog.technicianOf(assignment).name}.';
    }
    if (!equipment.active) return 'Inactive. It cannot be assigned.';
    if (catalog.checklistOf(equipment).publishedVersion == null) {
      return 'Publish its checklist before assigning.';
    }
    return 'No open inspection.';
  }
}
