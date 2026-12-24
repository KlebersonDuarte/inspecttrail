import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../design/motion.dart';
import '../design/palette.dart';
import '../design/theme.dart';
import 'attempt.dart';
import 'catalog.dart';
import 'draft_guard.dart';
import 'models.dart';

enum _Conflict { openNewer, replace }

class _EditedItem {
  _EditedItem(ChecklistItem item)
    : itemKey = item.itemKey,
      kind = item.kind,
      required = item.required,
      photoOnFailure = item.photoOnFailure,
      critical = item.critical,
      prompt = TextEditingController(text: item.prompt),
      minimum = TextEditingController(text: item.minimum?.toString()),
      maximum = TextEditingController(text: item.maximum?.toString()),
      unit = TextEditingController(text: item.unit);

  final Key key = UniqueKey();
  final String? itemKey;
  final TextEditingController prompt;
  final TextEditingController minimum;
  final TextEditingController maximum;
  final TextEditingController unit;
  ItemKind kind;
  bool required;
  bool photoOnFailure;
  bool critical;

  static num? number(TextEditingController field) =>
      num.tryParse(field.text.trim().replaceAll(',', '.'));

  ChecklistItem toItem() {
    final isNumber = kind == ItemKind.number;
    final canFail = kind != ItemKind.text;
    return ChecklistItem(
      itemKey: itemKey,
      prompt: prompt.text.trim(),
      kind: kind,
      required: required,
      minimum: isNumber ? number(minimum) : null,
      maximum: isNumber ? number(maximum) : null,
      unit: isNumber && unit.text.trim().isNotEmpty ? unit.text.trim() : null,
      photoOnFailure: canFail && photoOnFailure,
      critical: canFail && critical,
    );
  }

  void dispose() {
    prompt.dispose();
    minimum.dispose();
    maximum.dispose();
    unit.dispose();
  }
}

class DraftEditor extends ConsumerStatefulWidget {
  const DraftEditor({
    required this.checklist,
    required this.initial,
    required this.guard,
    required this.onPublished,
    super.key,
  });

  final Checklist checklist;
  final List<ChecklistItem> initial;
  final DraftGuard guard;
  final VoidCallback onPublished;

  @override
  ConsumerState<DraftEditor> createState() => _DraftEditorState();
}

class _DraftEditorState extends ConsumerState<DraftEditor> {
  final _form = GlobalKey<FormState>();
  late final List<_EditedItem> _items = widget.initial
      .map(_EditedItem.new)
      .toList();
  bool _busy = false;

  int get _version => widget.checklist.nextVersion;

  @override
  void dispose() {
    for (final item in _items) {
      item.dispose();
    }
    widget.guard.changed = false;
    super.dispose();
  }

  void _change([VoidCallback? change]) => setState(() {
    change?.call();
    widget.guard.changed = true;
  });

  ChecklistController get _controller =>
      ref.read(checklistProvider(widget.checklist.id).notifier);

  Future<bool> _save({String? done, bool replaces = false}) async {
    if (!_form.currentState!.validate()) return false;
    setState(() => _busy = true);
    var conflict = false;
    final saved = await attempt(context, () async {
      try {
        await _controller.saveDraft(_version, [
          for (final item in _items) item.toItem(),
        ], replaces: replaces);
      } on RefusedException catch (refusal) {
        conflict = refusal.code == 'draft_changed';
        rethrow;
      }
    }, done: done);
    if (!mounted) return false;
    if (saved) widget.guard.changed = false;
    setState(() => _busy = false);
    return conflict ? _resolve(done) : saved;
  }

  Future<bool> _resolve(String? done) async {
    final choice = await showHangingDialog<_Conflict>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Someone else changed this draft'),
        content: const SizedBox(
          width: 400,
          child: Text(
            'Another supervisor saved it after you opened it. Your text is '
            'still here. Choose which one stays.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(context, _Conflict.replace),
            child: const Text('Replace it with mine'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, _Conflict.openNewer),
            child: const Text('Open the newer one'),
          ),
        ],
      ),
    );
    if (!mounted) return false;
    switch (choice) {
      case _Conflict.replace:
        return _save(done: done, replaces: true);
      case _Conflict.openNewer:
        await attempt(
          context,
          () => _controller.reload(before: widget.guard.discard),
        );
      case null:
        break;
    }
    return false;
  }

  Future<void> _publish() async {
    if (!_form.currentState!.validate()) return;
    final confirmed = await showHangingDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Publish version $_version?'),
        content: const SizedBox(
          width: 400,
          child: Text(
            'Technicians start using it in new inspections. '
            'A published version can never be changed.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Publish version $_version'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (!await _save() || !mounted) return;
    setState(() => _busy = true);
    final onPublished = widget.onPublished;
    final published = await attempt(
      context,
      () => _controller.publish(_version),
      done: 'Version $_version published.',
    );
    if (published) {
      onPublished();
    } else if (mounted) {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Form(
      key: _form,
      child: ExcludeFocus(
        excluding: _busy,
        child: AbsorbPointer(
          absorbing: _busy,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.checklist.name,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                _version == 1
                    ? 'Write what the technician checks, in the order of the visit.'
                    : 'Version ${_version - 1} stays in use until you publish.',
                style: archivo(14.5, color: palette.softInk),
              ),
              const SizedBox(height: 14),
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: _items.length,
                onReorderItem: (from, to) =>
                    _change(() => _items.insert(to, _items.removeAt(from))),
                proxyDecorator: (child, _, _) =>
                    Material(color: palette.sheet, elevation: 6, child: child),
                itemBuilder: (_, index) => Arriving(
                  key: _items[index].key,
                  child: _ItemEditor(
                    index: index,
                    item: _items[index],
                    onChanged: _change,
                    onRemove: () => _change(() {
                      final removed = _items.removeAt(index);
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => removed.dispose(),
                      );
                    }),
                  ),
                ),
              ),
              const Divider(),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.add_sharp),
                  label: const Text('Add item'),
                  onPressed: () => _change(
                    () => _items.add(
                      _EditedItem(
                        const ChecklistItem(
                          prompt: '',
                          kind: ItemKind.passFail,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton(
                    onPressed: _busy || _items.isEmpty ? null : _publish,
                    child: Text('Publish version $_version'),
                  ),
                  OutlinedButton(
                    onPressed: _busy ? null : () => _save(done: 'Draft saved.'),
                    child: const Text('Save draft'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemEditor extends StatelessWidget {
  const _ItemEditor({
    required this.index,
    required this.item,
    required this.onChanged,
    required this.onRemove,
  });

  final int index;
  final _EditedItem item;
  final void Function([VoidCallback? change]) onChanged;
  final VoidCallback onRemove;

  static String? _limit(String? text) {
    final value = text!.trim().replaceAll(',', '.');
    if (value.isEmpty) return null;
    return num.tryParse(value) == null ? 'Use a number.' : null;
  }

  String? _maximum(String? text) {
    final minimum = _EditedItem.number(item.minimum);
    final maximum = _EditedItem.number(item.maximum);
    return minimum != null && maximum != null && minimum > maximum
        ? 'Lower than the minimum.'
        : _limit(text);
  }

  Widget _check(String label, bool value, ValueChanged<bool> change) =>
      MergeSemantics(
        child: InkWell(
          onTap: () => onChanged(() => change(!value)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeFocus(
                child: Checkbox(
                  value: value,
                  onChanged: (checked) => onChanged(() => change(checked!)),
                ),
              ),
              Flexible(child: Text(label)),
              const SizedBox(width: 10),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    Widget field(
      TextEditingController controller,
      String label,
      double width,
    ) => SizedBox(
      width: width,
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(labelText: label),
        maxLength: 20,
        buildCounter: (
          _, {
          required currentLength,
          required isFocused,
          maxLength,
        }) => null,
        validator: controller == item.unit
            ? null
            : controller == item.maximum
            ? _maximum
            : _limit,
        onChanged: (_) => onChanged(),
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReorderableDragStartListener(
              index: index,
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: Tooltip(
                  message: 'Drag to change the order',
                  child: SizedBox(
                    width: 44,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 10),
                        Text(
                          '${index + 1}',
                          style: archivo(
                            27,
                            weight: 820,
                            width: LetterWidth.condensed,
                            height: 1,
                            color: palette.ink,
                          ),
                        ),
                        Icon(
                          Icons.drag_handle_sharp,
                          size: 20,
                          color: palette.softInk,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: item.prompt,
                    maxLength: 200,
                    minLines: 1,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'What to check',
                      counterText: '',
                    ),
                    validator: (value) =>
                        value!.trim().isEmpty ? 'Fill in this field.' : null,
                    onChanged: (_) => onChanged(),
                  ),
                  const SizedBox(height: 10),
                  Revealing(
                    alignment: Alignment.topLeft,
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 168,
                          child: DropdownButtonFormField<ItemKind>(
                            initialValue: item.kind,
                            isExpanded: true,
                            style: Theme.of(context).textTheme.bodyLarge,
                            decoration: const InputDecoration(
                              labelText: 'Answer',
                            ),
                            items: [
                              for (final kind in ItemKind.values)
                                DropdownMenuItem(
                                  value: kind,
                                  child: Text(kind.label),
                                ),
                            ],
                            onChanged: (kind) =>
                                onChanged(() => item.kind = kind!),
                          ),
                        ),
                        if (item.kind == ItemKind.number) ...[
                          field(item.minimum, 'Minimum', 112),
                          field(item.maximum, 'Maximum', 112),
                          field(item.unit, 'Unit', 88),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    children: [
                      _check(
                        'Required',
                        item.required,
                        (value) => item.required = value,
                      ),
                      if (item.kind != ItemKind.text) ...[
                        _check(
                          'Photo when it fails',
                          item.photoOnFailure,
                          (value) => item.photoOnFailure = value,
                        ),
                        _check(
                          'Critical, opens a ticket',
                          item.critical,
                          (value) => item.critical = value,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Remove item ${index + 1}',
              icon: const Icon(Icons.close_sharp),
              onPressed: onRemove,
            ),
          ],
        ),
      ),
    );
  }
}
