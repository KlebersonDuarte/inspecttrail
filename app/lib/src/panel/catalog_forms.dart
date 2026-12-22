import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/motion.dart';
import 'attempt.dart';
import 'catalog.dart';
import 'models.dart';

String? _requiredText(String? value) =>
    value!.trim().isEmpty ? 'Fill in this field.' : null;

class FormDialog extends StatefulWidget {
  const FormDialog({
    required this.title,
    required this.action,
    required this.onSave,
    required this.children,
    super.key,
  });

  final String title;
  final String action;
  final Future<bool> Function() onSave;
  final List<Widget> children;

  @override
  State<FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<FormDialog> {
  final _form = GlobalKey<FormState>();
  bool _busy = false;

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final saved = await widget.onSave();
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, true);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.title),
    content: SizedBox(
      width: 400,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: widget.children,
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
      FilledButton(onPressed: _busy ? null : _save, child: Text(widget.action)),
    ],
  );
}

Future<void> showSiteDialog(BuildContext context, {Site? site}) =>
    showHangingDialog(context: context, builder: (_) => _SiteDialog(site));

class _SiteDialog extends ConsumerStatefulWidget {
  const _SiteDialog(this.site);

  final Site? site;

  @override
  ConsumerState<_SiteDialog> createState() => _SiteDialogState();
}

class _SiteDialogState extends ConsumerState<_SiteDialog> {
  late final _name = TextEditingController(text: widget.site?.name);
  late final _address = TextEditingController(text: widget.site?.address);

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: widget.site == null ? 'New site' : 'Edit site',
    action: widget.site == null ? 'Create site' : 'Save changes',
    onSave: () => attempt(
      context,
      () => ref
          .read(catalogProvider.notifier)
          .saveSite(widget.site?.id, name: _name.text, address: _address.text),
      done: '${_name.text.trim()} saved.',
    ),
    children: [
      TextFormField(
        controller: _name,
        autofocus: true,
        maxLength: 100,
        decoration: const InputDecoration(labelText: 'Name'),
        validator: _requiredText,
      ),
      TextFormField(
        controller: _address,
        maxLength: 200,
        decoration: const InputDecoration(labelText: 'Address'),
        validator: _requiredText,
      ),
    ],
  );
}

Future<void> showEquipmentDialog(
  BuildContext context, {
  Equipment? equipment,
}) => showHangingDialog(
  context: context,
  builder: (_) => _EquipmentDialog(equipment),
);

class _EquipmentDialog extends ConsumerStatefulWidget {
  const _EquipmentDialog(this.equipment);

  final Equipment? equipment;

  @override
  ConsumerState<_EquipmentDialog> createState() => _EquipmentDialogState();
}

class _EquipmentDialogState extends ConsumerState<_EquipmentDialog> {
  late final _name = TextEditingController(text: widget.equipment?.name);
  late String? _siteId = widget.equipment?.siteId;
  late String? _checklistId = widget.equipment?.checklistId;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider).requireValue;
    final equipment = widget.equipment;
    return FormDialog(
      title: equipment == null ? 'New equipment' : 'Edit ${equipment.code}',
      action: equipment == null ? 'Create equipment' : 'Save changes',
      onSave: () => attempt(
        context,
        () => ref
            .read(catalogProvider.notifier)
            .saveEquipment(
              equipment?.id,
              name: _name.text,
              siteId: _siteId!,
              checklistId: _checklistId!,
            ),
        done: '${_name.text.trim()} saved.',
      ),
      children: [
        TextFormField(
          controller: _name,
          autofocus: true,
          maxLength: 100,
          decoration: const InputDecoration(labelText: 'Name'),
          validator: _requiredText,
        ),
        DropdownButtonFormField<String>(
          initialValue: catalog.sites.any((item) => item.id == _siteId)
              ? _siteId
              : null,
          isExpanded: true,
          style: Theme.of(context).textTheme.bodyLarge,
          decoration: const InputDecoration(labelText: 'Site'),
          validator: (value) => value == null ? 'Choose the site.' : null,
          items: [
            for (final site in catalog.sites)
              DropdownMenuItem(value: site.id, child: Text(site.name)),
          ],
          onChanged: (value) => _siteId = value,
        ),
        DropdownButtonFormField<String>(
          initialValue:
              catalog.checklists.any((item) => item.id == _checklistId)
              ? _checklistId
              : null,
          isExpanded: true,
          style: Theme.of(context).textTheme.bodyLarge,
          decoration: const InputDecoration(labelText: 'Checklist'),
          validator: (value) => value == null ? 'Choose the checklist.' : null,
          items: [
            for (final checklist in catalog.checklists)
              DropdownMenuItem(
                value: checklist.id,
                child: Text(checklist.name),
              ),
          ],
          onChanged: (value) => _checklistId = value,
        ),
      ],
    );
  }
}
