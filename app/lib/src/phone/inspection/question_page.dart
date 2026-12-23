import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/controls.dart';
import '../../design/motion.dart';
import '../../design/palette.dart';
import '../../design/theme.dart';
import '../../item_kind.dart';
import '../../typed_text.dart';
import '../evidence/photo_tray.dart';
import '../store/phone_database.dart';
import 'limits.dart';
import 'rules.dart';

const _green = Color(0xFF1B8A57);
const _red = Color(0xFFC93421);

class QuestionPage extends StatefulWidget {
  const QuestionPage({
    required this.number,
    required this.total,
    required this.item,
    required this.answer,
    required this.onChanged,
    required this.onAdvance,
    required this.photos,
    required this.photoProblem,
    required this.onTakePhoto,
    required this.onRemovePhoto,
    super.key,
  });

  final int number;
  final int total;
  final ChecklistItem item;
  final Answer answer;
  final ValueChanged<Answer> onChanged;
  final VoidCallback onAdvance;
  final List<EvidenceFile> photos;

  /// Why no other photo fits.
  final String? photoProblem;
  final VoidCallback onTakePhoto;
  final ValueChanged<EvidenceFile> onRemovePhoto;

  @override
  State<QuestionPage> createState() => _QuestionPageState();
}

class _QuestionPageState extends State<QuestionPage> {
  late Answer _answer = widget.answer;
  late final _value = TextEditingController(text: _answer.value);
  late final _note = TextEditingController(text: _answer.note);
  Timer? _advance;

  Outcome get _outcome => judge(widget.item, _answer);

  @override
  void dispose() {
    _advance?.cancel();
    _value.dispose();
    _note.dispose();
    super.dispose();
  }

  void _change(Answer answer) {
    setState(() => _answer = answer);
    widget.onChanged(answer);
  }

  void _press(String value) {
    final first = _outcome == Outcome.unanswered;
    final passed = value == passValue;
    passed ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact();
    _change(_answer.copyWith(value: value, notApplicable: false));
    _advance?.cancel();
    if (first && passed && !MediaQuery.accessibleNavigationOf(context)) {
      _advance = Timer(const Duration(milliseconds: 560), widget.onAdvance);
    }
  }

  void _toggleNotApplicable() {
    HapticFeedback.selectionClick();
    _advance?.cancel();
    _change(_answer.copyWith(notApplicable: !_answer.notApplicable));
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final item = widget.item;
    final skipped = _answer.notApplicable;
    final failed = _outcome == Outcome.failed;
    final motion = Duration(milliseconds: reducesMotion(context) ? 0 : 260);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.sheet,
              boxShadow: [
                BoxShadow(color: palette.shadow, offset: const Offset(3, 4)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (item.critical) const HazardStripe(height: 14),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        [
                          'Question ${widget.number} of ${widget.total}',
                          if (!item.required) 'optional',
                        ].join(', '),
                        style: archivo(14.5, color: palette.softInk),
                      ),
                      const SizedBox(height: 6),
                      Semantics(
                        header: true,
                        child: Text(
                          item.prompt,
                          style: archivo(
                            25,
                            weight: 760,
                            width: 106,
                            height: 1.18,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      if (item.critical)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Critical item',
                            style: archivo(
                              15,
                              weight: 680,
                              color: palette.stamp,
                            ),
                          ),
                        ),
                      const SizedBox(height: 22),
                      AnimatedOpacity(
                        opacity: skipped ? 0.32 : 1,
                        duration: motion,
                        child: switch (item.kind) {
                          ItemKind.passFail => _passFail(),
                          ItemKind.number => _number(),
                          ItemKind.text => _text(),
                        },
                      ),
                      const SizedBox(height: 14),
                      _NotApplicable(
                        chosen: skipped,
                        onTap: _toggleNotApplicable,
                      ),
                      Revealing(
                        child: skipped || failed || _answer.note.isNotEmpty
                            ? Padding(
                                padding: const EdgeInsets.only(top: 14),
                                child: _noteField(skipped: skipped),
                              )
                            : null,
                      ),
                      Revealing(
                        child:
                            _outcome != Outcome.unanswered ||
                                widget.photos.isNotEmpty
                            ? Padding(
                                padding: const EdgeInsets.only(top: 18),
                                child: PhotoTray(
                                  photos: widget.photos,
                                  needed:
                                      failed &&
                                      item.photoOnFailure &&
                                      widget.photos.isEmpty,
                                  problem: widget.photoProblem,
                                  onTake: () {
                                    _advance?.cancel();
                                    widget.onTakePhoto();
                                  },
                                  onRemove: widget.onRemovePhoto,
                                ),
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _passFail() => SteelPlate(
    child: LayoutBuilder(
      builder: (_, area) {
        final diameter = (area.maxWidth / 2 - 24).clamp(84.0, 128.0);
        Widget button(String label, String value, IconData icon, Color color) =>
            Expanded(
              child: PushButton(
                label: label,
                icon: icon,
                color: color,
                diameter: diameter,
                chosen: !_answer.notApplicable && _answer.value == value,
                onPressed: () => _press(value),
              ),
            );
        return Row(
          children: [
            button('Pass', passValue, Icons.check_sharp, _green),
            button('Fail', failValue, Icons.close_sharp, _red),
          ],
        );
      },
    ),
  );

  Widget _number() {
    final palette = Palette.of(context);
    final item = widget.item;
    final limits = limitsOf(item);
    final reading = parseReading(_answer.value);
    final (verdict, color) = switch (judge(
      item,
      _answer.copyWith(notApplicable: false),
    )) {
      Outcome.passed when limits != null => ('Inside the limits', palette.pass),
      Outcome.failed => ('Outside the limits', palette.stamp),
      Outcome.unanswered when _answer.value.trim().isNotEmpty => (
        'Use a number with up to 3 decimals',
        palette.stamp,
      ),
      _ => ('', palette.softInk),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (limits != null) ...[
          SteelPlate(
            child: Column(
              children: [
                LimitGauge(
                  reading: _answer.notApplicable ? null : reading,
                  minimum: item.minimum,
                  maximum: item.maximum,
                ),
                const SizedBox(height: 10),
                Text(
                  limits,
                  textAlign: TextAlign.center,
                  style: archivo(
                    17,
                    weight: 720,
                    height: 1.2,
                    color: Palette.tagInk,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        TextField(
          controller: _value,
          textAlign: TextAlign.center,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[0-9.,-]')),
            LengthLimitingTextInputFormatter(14),
          ],
          style: archivo(
            44,
            weight: 820,
            width: LetterWidth.condensed,
            height: 1.15,
            color: palette.ink,
          ),
          decoration: InputDecoration(
            labelText: 'Reading',
            suffixText: item.unit,
          ),
          onChanged: (value) =>
              _change(_answer.copyWith(value: value, notApplicable: false)),
        ),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: AnimatedSwitcher(
            duration: Duration(milliseconds: reducesMotion(context) ? 0 : 180),
            child: Text(
              verdict,
              key: ValueKey(verdict),
              textAlign: TextAlign.center,
              style: archivo(16.5, weight: 720, color: color),
            ),
          ),
        ),
      ],
    );
  }

  Widget _text() => TextField(
    controller: _value,
    minLines: 3,
    maxLines: 6,
    maxLength: 500,
    maxLengthEnforcement: MaxLengthEnforcement.none,
    inputFormatters: const [TextLimit(500)],
    textCapitalization: TextCapitalization.sentences,
    decoration: const InputDecoration(
      labelText: 'Answer',
      alignLabelWithHint: true,
    ),
    onChanged: (value) =>
        _change(_answer.copyWith(value: value, notApplicable: false)),
  );

  Widget _noteField({required bool skipped}) => TextField(
    controller: _note,
    minLines: 1,
    maxLines: 5,
    maxLength: 500,
    maxLengthEnforcement: MaxLengthEnforcement.none,
    inputFormatters: const [TextLimit(500)],
    textCapitalization: TextCapitalization.sentences,
    decoration: InputDecoration(
      labelText: skipped ? 'Why does it not apply?' : 'What did you find?',
      helperText: skipped
          ? 'Needed to finish the inspection.'
          : _outcome == Outcome.unanswered && !widget.item.required
          ? 'Answer the question or remove this note.'
          : 'Optional.',
      helperMaxLines: 2,
    ),
    onChanged: (note) => _change(_answer.copyWith(note: note)),
  );
}

class _NotApplicable extends StatelessWidget {
  const _NotApplicable({required this.chosen, required this.onTap});

  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Row(
            spacing: 2,
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeFocus(
                child: SizedBox(
                  width: 34,
                  height: 48,
                  child: Checkbox(value: chosen, onChanged: (_) => onTap()),
                ),
              ),
              const Flexible(child: Text('Not applicable to this equipment')),
            ],
          ),
        ),
      ),
    ),
  );
}
