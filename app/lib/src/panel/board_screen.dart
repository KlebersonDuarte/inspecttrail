import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../design/motion.dart';
import '../design/palette.dart';
import '../design/rail.dart';
import '../design/tag.dart';
import '../design/theme.dart';
import '../today.dart';
import 'assignment_dialog.dart';
import 'attempt.dart';
import 'catalog.dart';
import 'equipment_tag.dart';
import 'models.dart';
import 'panel_shell.dart';

const _nameWidth = 128.0;
const _minimumBoardWidth = 1130.0;
const _days = 7;

typedef _Dragged = ({Equipment equipment, Assignment? assignment});

sealed class _Slot {
  const _Slot();
}

class _Overdue extends _Slot {
  const _Overdue();
}

class _Day extends _Slot {
  const _Day(this.date);

  final DateTime date;
}

class _Later extends _Slot {
  const _Later();
}

class BoardScreen extends ConsumerWidget {
  const BoardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => CatalogView(
    builder: (context, catalog) {
      final today = ref.watch(todayProvider);
      final waiting = [
        for (final equipment in catalog.equipment)
          if (catalog.canAssign(equipment)) equipment,
      ];
      final tray = _Tray(catalog: catalog, waiting: waiting);
      return LayoutBuilder(
        builder: (context, page) {
          final short = page.maxHeight - _Tray.heightOf(context) < 240;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, area) => SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PageHeading(
                          title: 'Next seven days',
                          summary: _summary(catalog, today, waiting.length),
                          actions: [
                            OutlinedButton.icon(
                              onPressed: () => attempt(
                                context,
                                ref.read(catalogProvider.notifier).refresh,
                              ),
                              icon: const Icon(Icons.refresh_sharp),
                              label: const Text('Refresh'),
                            ),
                          ],
                        ),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SizedBox(
                            width: max(
                              area.maxWidth,
                              _minimumBoardWidth *
                                  MediaQuery.textScalerOf(context).scale(1),
                            ),
                            child: _Board(catalog: catalog, today: today),
                          ),
                        ),
                        if (short) tray,
                      ],
                    ),
                  ),
                ),
              ),
              if (!short) tray,
            ],
          );
        },
      );
    },
  );

  static String _summary(Catalog catalog, DateTime today, int waiting) {
    final overdue = catalog.assignments
        .where((item) => item.dueOn.isBefore(today))
        .length;
    final dueToday = catalog.assignments
        .where((item) => item.dueOn == today)
        .length;
    return '$overdue overdue, $dueToday due today, '
        '$waiting equipment not assigned';
  }
}

class _Board extends StatelessWidget {
  const _Board({required this.catalog, required this.today});

  final Catalog catalog;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final busy = {for (final item in catalog.assignments) item.technicianId};
    final rows = [
      for (final item in catalog.technicians)
        if (item.active || busy.contains(item.id)) item,
    ];
    final slots = <_Slot>[
      const _Overdue(),
      for (var i = 0; i < _days; i++) _Day(addDays(today, i)),
      const _Later(),
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(
        pageMargin(context),
        0,
        pageMargin(context),
        24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: _nameWidth * MediaQuery.textScalerOf(context).scale(1),
              ),
              for (final slot in slots)
                Expanded(child: _SlotTitle(slot, today)),
            ],
          ),
          const SizedBox(height: 6),
          if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'No active technician yet.',
                textAlign: TextAlign.center,
              ),
            ),
          for (final technician in rows)
            _TechnicianRow(
              technician: technician,
              slots: slots,
              today: today,
              catalog: catalog,
            ),
        ],
      ),
    );
  }
}

class _SlotTitle extends StatelessWidget {
  const _SlotTitle(this.slot, this.today);

  final _Slot slot;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (title, detail, color) = switch (slot) {
      _Overdue() => ('Overdue', 'before today', palette.stamp),
      _Day(:final date) when date == today => (
        'Today',
        shortDate(today, date),
        palette.ink,
      ),
      _Day(:final date) => (weekday(date), shortDate(today, date), palette.ink),
      _Later() => ('Later', 'pick a date', palette.ink),
    };
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: archivo(
              22,
              weight: 800,
              width: LetterWidth.condensed,
              height: 1.1,
              color: color,
            ),
          ),
          Text(
            detail,
            style: archivo(12.5, height: 1.2, color: palette.softInk),
          ),
        ],
      ),
    );
  }
}

class _TechnicianRow extends StatelessWidget {
  const _TechnicianRow({
    required this.technician,
    required this.slots,
    required this.today,
    required this.catalog,
  });

  final Technician technician;
  final List<_Slot> slots;
  final DateTime today;
  final Catalog catalog;

  bool _belongs(Assignment assignment, _Slot slot) => switch (slot) {
    _Overdue() => assignment.dueOn.isBefore(today),
    _Day(:final date) => assignment.dueOn == date,
    _Later() => daysBetween(today, assignment.dueOn) >= _days,
  };

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final own = [
      for (final item in catalog.assignments)
        if (item.technicianId == technician.id) item,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: _nameWidth * MediaQuery.textScalerOf(context).scale(1),
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      technician.name,
                      style: archivo(
                        16,
                        weight: 720,
                        width: 108,
                        height: 1.2,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      technician.active ? '${own.length} open' : 'Deactivated',
                      style: archivo(
                        13,
                        color: technician.active
                            ? palette.softInk
                            : palette.stamp,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Rail(),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final slot in slots)
                          Expanded(
                            child: _Cell(
                              slot: slot,
                              technician: technician,
                              today: today,
                              catalog: catalog,
                              assignments: [
                                for (final item in own)
                                  if (_belongs(item, slot)) item,
                              ],
                            ),
                          ),
                      ],
                    ),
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

class _Cell extends ConsumerWidget {
  const _Cell({
    required this.slot,
    required this.technician,
    required this.today,
    required this.catalog,
    required this.assignments,
  });

  final _Slot slot;
  final Technician technician;
  final DateTime today;
  final Catalog catalog;
  final List<Assignment> assignments;

  bool _accepts(_Dragged dragged) {
    if (!technician.active) return false;
    final assignment = dragged.assignment;
    final sameTechnician = assignment?.technicianId == technician.id;
    return switch (slot) {
      _Overdue() =>
        assignment != null &&
            !sameTechnician &&
            assignment.dueOn.isBefore(today),
      _Day(:final date) => !sameTechnician || assignment?.dueOn != date,
      _Later() => true,
    };
  }

  Future<void> _drop(
    BuildContext context,
    WidgetRef ref,
    _Dragged dragged,
  ) async {
    final (:equipment, :assignment) = dragged;
    final dueOn = switch (slot) {
      _Overdue() => assignment!.dueOn,
      _Day(:final date) => date,
      _Later() => await pickDueDate(
        context,
        today,
        initial: addDays(today, _days),
      ),
    };
    if (dueOn == null || !context.mounted) return;
    if (assignment == null) {
      await assignEquipment(context, ref, equipment, technician, dueOn);
    } else {
      await moveAssignment(context, ref, assignment, technician, dueOn);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final isToday = switch (slot) {
      _Day(:final date) => date == today,
      _ => false,
    };
    return DragTarget<_Dragged>(
      onWillAcceptWithDetails: (details) => _accepts(details.data),
      onAcceptWithDetails: (details) => _drop(context, ref, details.data),
      builder: (context, hovering, _) => AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        constraints: const BoxConstraints(minHeight: 128),
        padding: const EdgeInsets.fromLTRB(5, 0, 5, 12),
        decoration: BoxDecoration(
          color: hovering.isNotEmpty
              ? Palette.tag.withValues(alpha: 0.5)
              : isToday
              ? palette.sheet.withValues(alpha: 0.75)
              : null,
          border: Border(right: BorderSide(color: palette.line)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final assignment in assignments)
              Arriving(
                key: ValueKey(assignment.id),
                index: switch (slot) {
                  _Overdue() => 0,
                  _Day(:final date) => 1 + daysBetween(today, date),
                  _Later() => 1 + _days,
                },
                child: _BoardTag(
                  catalog: catalog,
                  equipment: catalog.equipmentOf(assignment),
                  assignment: assignment,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BoardTag extends StatelessWidget {
  const _BoardTag({
    required this.catalog,
    required this.equipment,
    this.assignment,
  });

  final Catalog catalog;
  final Equipment equipment;
  final Assignment? assignment;

  @override
  Widget build(BuildContext context) {
    final tape = catalog.tapeOf(catalog.siteOf(equipment));
    final color = assignment == null ? const Color(0xFFE9F0EE) : null;
    final note = assignment?.isCorrection ?? false
        ? Row(
            spacing: 5,
            children: [
              const Icon(
                Icons.published_with_changes_sharp,
                size: 15,
                color: Palette.tagStamp,
              ),
              Expanded(
                child: Text(
                  'Correction',
                  style: archivo(
                    12,
                    weight: 740,
                    height: 1.2,
                    color: Palette.tagStamp,
                  ),
                ),
              ),
            ],
          )
        : null;
    final tag = Tooltip(
      message: '${equipment.name}\n${catalog.siteOf(equipment).name}',
      waitDuration: const Duration(milliseconds: 600),
      triggerMode: TooltipTriggerMode.manual,
      child: EquipmentTag(
        equipment: equipment,
        tape: tape,
        color: color,
        compact: true,
        note: note,
        onTap: () =>
            showAssignmentDialog(context, equipment, assignment: assignment),
      ),
    );
    final feedback = Transform.rotate(
      angle: 0.07,
      child: SizedBox(
        width: 124,
        child: EquipmentTag(
          equipment: equipment,
          tape: tape,
          color: color,
          compact: true,
          note: note,
          lifted: true,
        ),
      ),
    );
    final data = (equipment: equipment, assignment: assignment);
    final ghost = Opacity(opacity: 0.3, child: tag);
    final touch = switch (defaultTargetPlatform) {
      TargetPlatform.android || TargetPlatform.iOS => true,
      _ => false,
    };

    return HangingTag(
      stringLength: 14,
      stringColor: assignment == null ? Palette.metal : null,
      holeRadius: 4.5,
      degrees: (assignment?.id ?? equipment.id).hashCode.isEven ? 5 : -4,
      followsPointer: true,
      child: touch
          ? LongPressDraggable<_Dragged>(
              data: data,
              feedback: feedback,
              childWhenDragging: ghost,
              child: tag,
            )
          : MouseRegion(
              cursor: SystemMouseCursors.grab,
              child: Draggable<_Dragged>(
                data: data,
                feedback: feedback,
                childWhenDragging: ghost,
                child: tag,
              ),
            ),
    );
  }
}

class _Tray extends ConsumerWidget {
  const _Tray({required this.catalog, required this.waiting});

  static const _railHeight = 8.0;

  static double _rowHeight(BuildContext context) =>
      58 + 90 * MediaQuery.textScalerOf(context).scale(1);

  static double heightOf(BuildContext context) =>
      _railHeight + _rowHeight(context);

  final Catalog catalog;
  final List<Equipment> waiting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return DragTarget<_Dragged>(
      onWillAcceptWithDetails: (details) => details.data.assignment != null,
      onAcceptWithDetails: (details) =>
          cancelAssignment(context, ref, details.data.assignment!),
      builder: (context, hovering, _) => ColoredBox(
        color: palette.structure,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Rail(height: _railHeight),
            SizedBox(
              height: _rowHeight(context),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 172 * min(scale, 1.4),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        pageMargin(context),
                        18,
                        14,
                        0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Not assigned',
                            style: archivo(
                              22,
                              weight: 800,
                              width: LetterWidth.condensed,
                              height: 1.1,
                              color: palette.onStructure,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            hovering.isNotEmpty
                                ? 'Drop here to cancel the inspection'
                                : 'Drag a tag to a technician and a day',
                            style: archivo(
                              13,
                              height: 1.3,
                              color: palette.onStructure,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: waiting.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.only(top: 22),
                            child: Text(
                              catalog.equipment.isEmpty
                                  ? 'No equipment registered yet.'
                                  : 'Every active equipment has an inspection.',
                              style: archivo(14.5, color: palette.onStructure),
                            ),
                          )
                        : ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.only(right: 28),
                            itemCount: waiting.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 12),
                            itemBuilder: (_, index) => Align(
                              alignment: Alignment.topCenter,
                              child: SizedBox(
                                width: 124 * min(scale, 1.6),
                                child: Arriving(
                                  key: ValueKey(waiting[index].id),
                                  index: index,
                                  child: _BoardTag(
                                    catalog: catalog,
                                    equipment: waiting[index],
                                  ),
                                ),
                              ),
                            ),
                          ),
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
