import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/motion.dart';
import '../../design/palette.dart';
import '../../design/theme.dart';
import '../../today.dart';
import '../../typed_text.dart';
import '../phone_page.dart';
import '../store/inspection_store.dart';
import '../work.dart';
import 'signature_pad.dart';

/// The only screen that someone who is not the technician uses.
class SignatureScreen extends ConsumerStatefulWidget {
  const SignatureScreen(this.inspectionId, {super.key});

  final String inspectionId;

  @override
  ConsumerState<SignatureScreen> createState() => _SignatureScreenState();
}

class _SignatureScreenState extends ConsumerState<SignatureScreen> {
  final _drawing = SignatureDrawing();
  final _name = TextEditingController();
  bool _checked = false;
  bool _saving = false;

  InspectionStore get _store => ref.read(inspectionStoreProvider);

  @override
  void dispose() {
    _drawing.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final name = readable(_name.text).trim();
    setState(() => _checked = true);
    if (name.isEmpty || !_drawing.isEnough) return;
    await _save(
      () async => _store.sign(
        widget.inspectionId,
        name,
        await ref.read(signatureImageProvider)(_drawing),
        ref.read(clockProvider)(),
      ),
    );
  }

  Future<void> _explain() async {
    final reason = await showHangingDialog<String>(
      context: context,
      builder: (_) => const _AbsenceDialog(),
    );
    if (reason == null) return;
    await _save(() => _store.explainAbsence(widget.inspectionId, reason));
  }

  Future<void> _save(Future<void> Function() save) async {
    setState(() => _saving = true);
    try {
      await save();
      unawaited(HapticFeedback.mediumImpact());
      if (mounted) Navigator.pop(context);
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('It was not saved. Check the phone storage.'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final work = ref.watch(inspectionProvider(widget.inspectionId)).value;
    return PopScope(
      canPop: !_saving,
      child: PhonePage(
        title: 'Site signature',
        bottom: ShelfButton(
          label: 'Confirm signature',
          icon: Icons.draw_sharp,
          onPressed: _saving || work == null ? null : _confirm,
        ),
        body: LayoutBuilder(
          builder: (_, area) {
            final wide = area.maxWidth >= 680;
            final person = _person(work);
            final paper = _paper();
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 980 : 560),
                  child: Container(
                    color: Palette.of(context).sheet,
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 24,
                            children: [
                              Expanded(flex: 4, child: person),
                              Expanded(flex: 5, child: paper),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 18,
                            children: [person, paper],
                          ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _person(WorkItem? work) {
    final palette = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Hand the phone to someone from the site.',
          style: archivo(22, weight: 740, height: 1.2, color: palette.ink),
        ),
        const SizedBox(height: 6),
        if (work != null)
          Text(
            '${work.equipment.name}. ${resultText(work)}',
            style: archivo(16, height: 1.3, color: palette.softInk),
          ),
        const SizedBox(height: 16),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [],
          enableSuggestions: false,
          autocorrect: false,
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.singleLineFormatter,
            const TextLimit(100),
          ],
          decoration: InputDecoration(
            labelText: 'Full name',
            errorText: _checked && _name.text.trim().isEmpty
                ? 'Type the name of who signs.'
                : null,
          ),
          onChanged: (_) {
            if (_checked) setState(() {});
          },
        ),
      ],
    );
  }

  Widget _paper() {
    final palette = Palette.of(context);
    return ListenableBuilder(
      listenable: _drawing,
      builder: (_, pad) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          pad!,
          Row(
            children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    _checked && !_drawing.isEnough
                        ? 'Sign inside the paper with a finger.'
                        : '',
                    style: archivo(15, weight: 640, color: palette.stamp),
                  ),
                ),
              ),
              AnimatedOpacity(
                opacity: _drawing.isEmpty ? 0 : 1,
                duration: Duration(
                  milliseconds: reducesMotion(context) ? 0 : 180,
                ),
                child: TextButton(
                  onPressed: _drawing.isEmpty ? null : _drawing.clear,
                  child: const Text('Clear'),
                ),
              ),
            ],
          ),
          Text(
            'The name and the signature stay with this inspection, as proof of '
            'the visit.',
            style: archivo(14.5, height: 1.35, color: palette.softInk),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _saving ? null : _explain,
              child: const Text('Nobody can sign'),
            ),
          ),
        ],
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: palette.line),
          boxShadow: [
            BoxShadow(color: palette.shadow, offset: const Offset(3, 4)),
          ],
        ),
        child: SignaturePad(_drawing),
      ),
    );
  }
}

String resultText(WorkItem work) => switch (work.assessment.failures) {
  0 => 'Nothing failed.',
  1 => '1 item failed.',
  final failures => '$failures items failed.',
};

class _AbsenceDialog extends StatefulWidget {
  const _AbsenceDialog();

  @override
  State<_AbsenceDialog> createState() => _AbsenceDialogState();
}

class _AbsenceDialogState extends State<_AbsenceDialog> {
  final _reason = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _confirm() {
    final reason = readable(_reason.text).trim();
    if (reason.isEmpty) {
      setState(() => _problem = 'Write the reason.');
      return;
    }
    Navigator.pop(context, reason);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Why can nobody sign?'),
    content: TextField(
      controller: _reason,
      autofocus: true,
      minLines: 2,
      maxLines: 4,
      textCapitalization: TextCapitalization.sentences,
      inputFormatters: const [TextLimit(500)],
      decoration: InputDecoration(
        labelText: 'Reason',
        helperText: 'Your supervisor reads it.',
        errorText: _problem,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
      FilledButton(onPressed: _confirm, child: const Text('Save reason')),
    ],
  );
}
