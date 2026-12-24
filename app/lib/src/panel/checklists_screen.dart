import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../design/motion.dart';
import '../design/palette.dart';
import '../design/stamp.dart';
import '../design/theme.dart';
import 'attempt.dart';
import 'catalog.dart';
import 'catalog_forms.dart';
import 'draft_editor.dart';
import 'draft_guard.dart';
import 'models.dart';
import 'panel_shell.dart';

class ChecklistsScreen extends ConsumerStatefulWidget {
  const ChecklistsScreen({super.key});

  @override
  ConsumerState<ChecklistsScreen> createState() => _ChecklistsScreenState();
}

class _ChecklistsScreenState extends ConsumerState<ChecklistsScreen> {
  late final _draft = ref.read(draftGuardProvider);
  final _sheet = GlobalKey();

  /// Keeps what was typed when the window changes from one layout to the other.
  final _editors = <String, GlobalKey>{};
  String? _selectedId;

  Future<void> _select(String id) async {
    if (id == _selectedId || !await _draft.mayLeave(context)) return;
    if (!mounted) return;
    setState(() => _selectedId = id);
    if (_isWide) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sheet = _sheet.currentContext;
      if (sheet == null || !sheet.mounted) return;
      Scrollable.ensureVisible(
        sheet,
        duration: Duration(milliseconds: reducesMotion(sheet) ? 0 : 420),
        curve: Curves.easeOutCubic,
      );
    });
  }

  bool get _isWide => MediaQuery.sizeOf(context).width >= 940;

  Future<void> _create() async {
    if (!await _draft.mayLeave(context) || !mounted) return;
    setState(() {});
    final created = await showHangingDialog<String>(
      context: context,
      builder: (_) => const _NewChecklistDialog(),
    );
    if (created != null && mounted) setState(() => _selectedId = created);
  }

  @override
  Widget build(BuildContext context) => CatalogView(
    builder: (context, catalog) {
      _selectedId ??= catalog.checklists.firstOrNull?.id;
      final selected =
          catalog.checklists
              .where((item) => item.id == _selectedId)
              .firstOrNull ??
          catalog.checklists.firstOrNull;
      final list = [
        for (final item in catalog.checklists)
          _ChecklistEntry(
            checklist: item,
            selected: item == selected,
            onTap: () => _select(item.id),
          ),
      ];
      final sheet = selected == null
          ? null
          : _ChecklistSheet(
              key: _editors.putIfAbsent(selected.id, GlobalKey.new),
              id: selected.id,
              draft: _draft,
            );

      final heading = PageHeading(
        title: 'Checklists',
        summary: catalog.checklists.isEmpty
            ? 'Create the first one to start registering equipment.'
            : 'Technicians always answer the latest published version.',
        actions: [
          FilledButton(onPressed: _create, child: const Text('New checklist')),
        ],
      );

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_isWide) heading,
          Expanded(
            child: _isWide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 286,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(28, 4, 20, 28),
                          children: list,
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(4, 4, 28, 40),
                          child: sheet,
                        ),
                      ),
                    ],
                  )
                : SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heading,
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ...list,
                              SizedBox(key: _sheet, height: 18),
                              ?sheet,
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      );
    },
  );
}

class _NewChecklistDialog extends ConsumerStatefulWidget {
  const _NewChecklistDialog();

  @override
  ConsumerState<_NewChecklistDialog> createState() =>
      _NewChecklistDialogState();
}

class _NewChecklistDialogState extends ConsumerState<_NewChecklistDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: 'New checklist',
    action: 'Create checklist',
    onSave: () async {
      String? id;
      await attempt(context, () async {
        final created = await ref
            .read(catalogProvider.notifier)
            .createChecklist(_name.text);
        id = created.id;
      });
      if (id != null && context.mounted) closeDialog(context, id);
      return false;
    },
    children: [
      TextFormField(
        controller: _name,
        autofocus: true,
        maxLength: 100,
        decoration: const InputDecoration(
          labelText: 'Name',
          hintText: 'Fire extinguisher',
        ),
        validator: (value) =>
            value!.trim().isEmpty ? 'Fill in this field.' : null,
      ),
    ],
  );
}

class _ChecklistEntry extends StatelessWidget {
  const _ChecklistEntry({
    required this.checklist,
    required this.selected,
    required this.onTap,
  });

  final ChecklistSummary checklist;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final version = checklist.publishedVersion;
    final equipment = checklist.equipmentCount;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: selected,
        child: AnimatedContainer(
          duration: Duration(milliseconds: reducesMotion(context) ? 0 : 240),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: selected ? palette.sheet : palette.wallShade,
            border: Border(
              left: BorderSide(
                color: selected ? Palette.tag : palette.line,
                width: selected ? 12 : 6,
              ),
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      checklist.name,
                      style: archivo(
                        16,
                        weight: 700,
                        height: 1.25,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (version == null)
                          'Never published'
                        else
                          'Version $version',
                        if (checklist.hasDraft && version != null)
                          'with a draft',
                      ].join(' '),
                      style: archivo(13.5, color: palette.softInk),
                    ),
                    Text(
                      equipment == 1 ? '1 equipment' : '$equipment equipment',
                      style: archivo(13.5, color: palette.softInk),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChecklistSheet extends ConsumerStatefulWidget {
  const _ChecklistSheet({required this.id, required this.draft, super.key});

  final String id;
  final DraftGuard draft;

  @override
  ConsumerState<_ChecklistSheet> createState() => _ChecklistSheetState();
}

class _ChecklistSheetState extends ConsumerState<_ChecklistSheet> {
  int? _number;
  int? _justPublished;

  Future<void> _show(int number, {required int instead}) async {
    if (number == instead || !await widget.draft.mayLeave(context)) return;
    if (mounted) setState(() => _number = number);
  }

  void _published(int number) {
    if (!mounted) return;
    setState(() {
      _number = number;
      _justPublished = number;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(checklistProvider(widget.id));
    final checklist = state.value;
    if (checklist == null) {
      return SizedBox(
        height: 320,
        child: state.hasError
            ? LoadFailure(
                error: state.error!,
                onRetry: () => ref.invalidate(checklistProvider(widget.id)),
              )
            : const Center(child: CircularProgressIndicator()),
      );
    }

    final draft = checklist.versions.where((item) => item.isDraft).firstOrNull;
    final latest = checklist.versions
        .where((item) => !item.isDraft)
        .firstOrNull;
    final draftNumber = checklist.nextVersion;
    final hasDraftTab =
        draft != null || latest == null || _number == draftNumber;
    final number = _number ?? draft?.number ?? latest?.number ?? draftNumber;
    final shown = checklist.versions
        .where((item) => item.number == number && !item.isDraft)
        .firstOrNull;

    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 18),
              child: Wrap(
                spacing: 6,
                children: [
                  for (final version in checklist.versions.reversed)
                    if (!version.isDraft)
                      _VersionTab(
                        label: 'Version ${version.number}',
                        selected: version.number == number,
                        onTap: () => _show(version.number, instead: number),
                      ),
                  if (hasDraftTab)
                    _VersionTab(
                      label: 'Draft of version $draftNumber',
                      selected: number == draftNumber,
                      onTap: () => _show(draftNumber, instead: number),
                    ),
                ],
              ),
            ),
            Arriving(
              key: ValueKey(number),
              child: _Paper(
                child: shown == null
                    ? DraftEditor(
                        key: ValueKey((draftNumber, widget.draft.discards)),
                        checklist: checklist,
                        initial: draft?.items ?? latest?.items ?? const [],
                        guard: widget.draft,
                        onPublished: () => _published(draftNumber),
                      )
                    : _PublishedVersion(
                        checklist: checklist,
                        version: shown,
                        slams: _justPublished == shown.number,
                        onEdit: shown.number == latest?.number
                            ? () => _show(draftNumber, instead: number)
                            : null,
                        hasDraft: draft != null,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VersionTab extends StatelessWidget {
  const _VersionTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? palette.sheet : palette.wallShade,
        shape: const BeveledRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            child: Text(
              label,
              style: archivo(
                14,
                weight: selected ? 720 : 520,
                height: 1.2,
                color: palette.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Paper extends StatelessWidget {
  const _Paper({required this.child});

  final Widget child;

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
        padding: const EdgeInsets.fromLTRB(30, 28, 30, 30),
        child: child,
      ),
    );
  }
}

class _PublishedVersion extends StatelessWidget {
  const _PublishedVersion({
    required this.checklist,
    required this.version,
    required this.slams,
    required this.hasDraft,
    this.onEdit,
  });

  final Checklist checklist;
  final ChecklistVersion version;
  final bool slams;
  final bool hasDraft;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 20,
          runSpacing: 14,
          children: [
            Text(
              checklist.name,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Stamp(
              label: 'Published ${fullDate(version.publishedAt!)}',
              color: palette.pass,
              degrees: -5,
              slams: slams,
            ),
          ],
        ),
        const SizedBox(height: 14),
        for (final (index, item) in version.items.indexed) ...[
          const Divider(),
          Arriving(
            index: index + 2,
            child: _PrintedItem(number: index + 1, item: item),
          ),
        ],
        const Divider(),
        if (onEdit case final onEdit?) ...[
          const SizedBox(height: 22),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: onEdit,
              child: Text(
                hasDraft
                    ? 'Continue the draft of version ${checklist.nextVersion}'
                    : 'Edit into version ${checklist.nextVersion}',
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _PrintedItem extends StatelessWidget {
  const _PrintedItem({required this.number, required this.item});

  final int number;
  final ChecklistItem item;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final rules = [
      ?limitsText(item),
      if (item.photoOnFailure) 'Photo when it fails.',
      if (!item.required) 'Optional.',
    ];
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final answer = _AnswerSpace(item: item);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: LayoutBuilder(
        builder: (_, area) {
          final beside =
              area.maxWidth - 60 - _AnswerSpace.width * scale >= 140 * scale;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 44,
                child: Text(
                  '$number',
                  style: archivo(
                    27,
                    weight: 820,
                    width: LetterWidth.condensed,
                    height: 1,
                    color: palette.ink,
                  ),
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
                    if (rules.isNotEmpty)
                      Text(
                        rules.join(' '),
                        style: archivo(13.5, color: palette.softInk),
                      ),
                    if (item.critical)
                      Text(
                        'Critical: a failure opens a ticket.',
                        style: archivo(13.5, weight: 650, color: palette.stamp),
                      ),
                    if (!beside)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: answer,
                      ),
                  ],
                ),
              ),
              if (beside) ...[const SizedBox(width: 16), answer],
            ],
          );
        },
      ),
    );
  }
}

String? limitsText(ChecklistItem item) {
  if (item.kind != ItemKind.number) return null;
  final unit = item.unit == null ? '' : ' ${item.unit}';
  return switch ((item.minimum, item.maximum)) {
    (final minimum?, final maximum?) => 'From $minimum to $maximum$unit.',
    (final minimum?, null) => 'At least $minimum$unit.',
    (null, final maximum?) => 'At most $maximum$unit.',
    _ => null,
  };
}

/// How the answer looks on the technician's side.
class _AnswerSpace extends StatelessWidget {
  const _AnswerSpace({required this.item});

  static const width = 92.0;

  final ChecklistItem item;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final style = archivo(13, height: 1.2, color: palette.softInk);
    Widget hole(String label) => Column(
      children: [
        Container(
          width: 17,
          height: 17,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: palette.softInk, width: 1.3),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: style),
      ],
    );
    return SizedBox(
      width: width * MediaQuery.textScalerOf(context).scale(1),
      child: switch (item.kind) {
        ItemKind.passFail => Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: 20,
          children: [hole('Pass'), hole('Fail')],
        ),
        ItemKind.number || ItemKind.text => Container(
          height: 26,
          alignment: Alignment.bottomRight,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: palette.softInk)),
          ),
          child: Text(item.unit ?? '', style: style),
        ),
      },
    );
  }
}
