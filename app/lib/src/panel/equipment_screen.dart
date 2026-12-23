import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../counting.dart';
import '../dates.dart';
import '../design/motion.dart';
import '../design/palette.dart';
import '../design/rail.dart';
import '../design/tag.dart';
import '../design/theme.dart';
import '../today.dart';
import 'catalog.dart';
import 'catalog_forms.dart';
import 'equipment_details.dart';
import 'equipment_tag.dart';
import 'models.dart';
import 'panel_shell.dart';

class EquipmentScreen extends StatefulWidget {
  const EquipmentScreen({super.key});

  @override
  State<EquipmentScreen> createState() => _EquipmentScreenState();
}

class _EquipmentScreenState extends State<EquipmentScreen> {
  String _search = '';
  String? _selectedId;

  bool _matches(Catalog catalog, Equipment item) {
    final text = '${item.code} ${item.name} ${catalog.siteOf(item).name}'
        .toLowerCase();
    return _search
        .toLowerCase()
        .split(' ')
        .every((word) => text.contains(word));
  }

  void _select(BuildContext context, Equipment item, {required bool beside}) {
    if (beside) {
      setState(() => _selectedId = _selectedId == item.id ? null : item.id);
      return;
    }
    showHangingDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: SizedBox(
          width: 360,
          child: EquipmentDetails(
            equipmentId: item.id,
            onClose: () => Navigator.pop(context),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => CatalogView(
    builder: (context, catalog) {
      final beside = MediaQuery.sizeOf(context).width >= 1040;
      final palette = Palette.of(context);
      final found = [
        for (final item in catalog.equipment)
          if (_matches(catalog, item)) item,
      ];
      final selectedId = beside ? _selectedId : null;

      final wall = ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          PageHeading(
            title: 'Equipment',
            summary:
                '${counted(catalog.equipment.length, 'tag')} on '
                '${counted(catalog.sites.length, 'site')}',
            actions: [
              SizedBox(
                width: 250,
                child: TextField(
                  onChanged: (value) => setState(() => _search = value),
                  decoration: InputDecoration(
                    labelText: 'Code, name or site',
                    prefixIcon: const Icon(Icons.search_sharp),
                    isDense: true,
                    fillColor: palette.sheet,
                  ),
                ),
              ),
              OutlinedButton(
                onPressed: () => showSiteDialog(context),
                child: const Text('New site'),
              ),
              FilledButton(
                onPressed: catalog.sites.isEmpty || catalog.checklists.isEmpty
                    ? null
                    : () => showEquipmentDialog(context),
                child: const Text('New equipment'),
              ),
            ],
          ),
          if (catalog.sites.isEmpty)
            const _Hint('Create the first site to hang its equipment here.')
          else if (catalog.checklists.isEmpty)
            const _Hint('Create a checklist before adding equipment.')
          else if (found.isEmpty && _search.isNotEmpty)
            _Hint('No equipment matches “${_search.trim()}”.'),
          for (final site in catalog.sites)
            if (_search.isEmpty || found.any((item) => item.siteId == site.id))
              _SiteWall(
                site: site,
                catalog: catalog,
                equipment: [
                  for (final item in found)
                    if (item.siteId == site.id) item,
                ],
                selectedId: selectedId,
                onSelect: (item) => _select(context, item, beside: beside),
              ),
        ],
      );
      if (!beside) return wall;

      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: wall),
          Revealing(
            alignment: Alignment.topLeft,
            child: selectedId == null
                ? const SizedBox(width: 0, height: double.infinity)
                : ColoredBox(
                    color: palette.sheet,
                    child: SizedBox(
                      width: 340,
                      height: double.infinity,
                      child: EquipmentDetails(
                        key: ValueKey(selectedId),
                        equipmentId: selectedId,
                        onClose: () => setState(() => _selectedId = null),
                      ),
                    ),
                  ),
          ),
        ],
      );
    },
  );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      pageMargin(context),
      8,
      pageMargin(context),
      24,
    ),
    child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
  );
}

class _SiteWall extends ConsumerWidget {
  const _SiteWall({
    required this.site,
    required this.catalog,
    required this.equipment,
    required this.selectedId,
    required this.onSelect,
  });

  final Site site;
  final Catalog catalog;
  final List<Equipment> equipment;
  final String? selectedId;
  final ValueChanged<Equipment> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final today = ref.watch(todayProvider);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        pageMargin(context),
        6,
        pageMargin(context),
        22,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Tape(color: catalog.tapeOf(site), label: site.name),
              Text(site.address, style: archivo(14, color: palette.softInk)),
              TextButton(
                onPressed: () => showSiteDialog(context, site: site),
                child: const Text('Edit site'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Rail(),
          if (equipment.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 22),
              child: Text(
                'Nothing hangs here yet.',
                style: archivo(14.5, color: palette.softInk),
              ),
            )
          else
            Wrap(
              spacing: 18,
              runSpacing: 6,
              children: [
                for (final (index, item) in equipment.indexed)
                  SizedBox(
                    key: ValueKey(item.id),
                    width: wallTagWidth(context, 172),
                    child: Arriving(
                      index: index,
                      child: HangingTag(
                        stringLength: 20,
                        degrees: item.id.hashCode.isEven ? 5 : -4,
                        followsPointer: true,
                        child: EquipmentTag(
                          equipment: item,
                          tape: catalog.tapeOf(site),
                          color: item.active ? null : Palette.idleTag,
                          selected: item.id == selectedId,
                          onTap: () => onSelect(item),
                          note: _Due(
                            equipment: item,
                            assignment: catalog.assignmentOf(item),
                            today: today,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Due extends StatelessWidget {
  const _Due({
    required this.equipment,
    required this.assignment,
    required this.today,
  });

  final Equipment equipment;
  final Assignment? assignment;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final assignment = this.assignment;
    final late = assignment != null && assignment.dueOn.isBefore(today);
    return Row(
      children: [
        PunchHole(punched: assignment != null, size: 11),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            !equipment.active
                ? 'Inactive'
                : assignment == null
                ? 'Not assigned'
                : dueText(today, assignment.dueOn),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: archivo(
              12.5,
              weight: late ? 720 : 520,
              height: 1.2,
              color: late ? Palette.tagStamp : Palette.tagInk,
            ),
          ),
        ),
      ],
    );
  }
}
