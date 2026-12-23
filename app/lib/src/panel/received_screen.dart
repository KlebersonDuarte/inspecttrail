import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../design/controls.dart';
import '../design/motion.dart';
import '../design/palette.dart';
import '../design/rail.dart';
import '../design/stamp.dart';
import '../design/tag.dart';
import '../design/theme.dart';
import '../today.dart';
import 'attempt.dart';
import 'panel_shell.dart';
import 'phones_dialog.dart';
import 'received.dart';
import 'received_details.dart';

class ReceivedScreen extends ConsumerStatefulWidget {
  const ReceivedScreen({super.key});

  @override
  ConsumerState<ReceivedScreen> createState() => _ReceivedScreenState();
}

class _ReceivedScreenState extends ConsumerState<ReceivedScreen> {
  String? _selectedId;
  bool _loadingMore = false;

  void _select(String id, {required bool beside}) {
    if (beside) {
      setState(() => _selectedId = _selectedId == id ? null : id);
      return;
    }
    showHangingDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: SizedBox(
          width: 420,
          child: ReceivedDetails(
            inspectionId: id,
            onClose: () => Navigator.pop(context),
          ),
        ),
      ),
    );
  }

  Future<void> _loadMore() async {
    setState(() => _loadingMore = true);
    await attempt(context, ref.read(receivedProvider.notifier).loadMore);
    if (mounted) setState(() => _loadingMore = false);
  }

  @override
  Widget build(BuildContext context) {
    final received = ref.watch(receivedProvider);
    if (TickerMode.valuesOf(context).enabled &&
        (received.value?.unseen ?? 0) > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(receivedProvider.notifier).markSeen();
      });
    }
    return switch (received) {
      AsyncValue(:final value?) => _wall(value),
      AsyncError(:final error) => LoadFailure(
        error: error,
        onRetry: () => ref.invalidate(receivedProvider),
      ),
      _ => const Center(
        child: CircularProgressIndicator(semanticsLabel: 'Loading'),
      ),
    };
  }

  Widget _wall(ReceivedList received) {
    final beside = MediaQuery.sizeOf(context).width >= 1040;
    final today = ref.watch(todayProvider);
    final selectedId = beside ? _selectedId : null;
    final days = <DateTime, List<ReceivedInspection>>{};
    for (final item in received.items) {
      days
          .putIfAbsent(DateUtils.dateOnly(item.submittedAt), () => [])
          .add(item);
    }

    final wall = ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        PageHeading(
          title: 'Received',
          summary: 'Inspections the technicians sent from the field',
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: _UpdateLamp(current: received.current),
            ),
            OutlinedButton.icon(
              onPressed: () => showHangingDialog<void>(
                context: context,
                builder: (_) => const PhonesDialog(),
              ),
              icon: const Icon(Icons.phone_android_sharp),
              label: const Text('Phones'),
            ),
          ],
        ),
        if (received.arriving.isNotEmpty)
          _ArrivingWall(
            items: received.arriving,
            now: ref.watch(clockProvider)(),
            today: today,
          )
        else if (received.items.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: pageMargin(context)),
            child: Text(
              'Nothing arrived yet. A finished inspection hangs here as soon '
              'as the phone finds a connection.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        for (final MapEntry(key: day, value: items) in days.entries)
          _DayWall(
            key: ValueKey(day),
            title: switch (daysBetween(day, today)) {
              0 => 'Today',
              1 => 'Yesterday',
              _ => '${weekday(day)}, ${shortDate(today, day)}',
            },
            items: items,
            selectedId: selectedId,
            onSelect: (id) => _select(id, beside: beside),
          ),
        if (received.hasMore)
          Center(
            child: OutlinedButton(
              onPressed: _loadingMore ? null : _loadMore,
              child: Text(_loadingMore ? 'Loading' : 'Show older inspections'),
            ),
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
                  color: Palette.of(context).sheet,
                  child: SizedBox(
                    width: 400,
                    height: double.infinity,
                    child: ReceivedDetails(
                      key: ValueKey(selectedId),
                      inspectionId: selectedId,
                      onClose: () => setState(() => _selectedId = null),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _UpdateLamp extends StatelessWidget {
  const _UpdateLamp({required this.current});

  final bool current;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 9,
      children: [
        PilotLamp(
          color: current ? const Color(0xFF39B272) : const Color(0xFFE3650B),
        ),
        Flexible(
          child: Text(
            current ? 'Updates by itself' : 'Not updated. Trying again',
            style: archivo(14.5, weight: 580, color: Palette.of(context).ink),
          ),
        ),
      ],
    ),
  );
}

class _ArrivingWall extends StatelessWidget {
  const _ArrivingWall({
    required this.items,
    required this.now,
    required this.today,
  });

  final List<ArrivingInspection> items;
  final DateTime now;
  final DateTime today;

  String _explain(ArrivingInspection item) => [
    switch (item.missingFiles) {
      0 => 'The last confirmation is missing.',
      1 => '1 file is missing.',
      final amount => '$amount files are missing.',
    },
    if (item.phoneBlocked)
      'The phone is blocked. If it was found, accept it under Phones to '
          'receive the rest.'
    else if (item.isLate(now))
      'Ask ${item.technician} to open the app where there is a connection.',
  ].join(' ');

  @override
  Widget build(BuildContext context) => _Wall(
    title: 'Still arriving',
    tags: [
      for (final item in items)
        (
          id: item.id,
          tag: MergeSemantics(
            child: TagCard(
              color: item.phoneBlocked || item.isLate(now)
                  ? Palette.tag
                  : Palette.idleTag,
              padding: const EdgeInsets.fromLTRB(13, 2, 13, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ..._equipmentLines(item.code, item.name),
                  Text(
                    '${item.technician}, since '
                    '${clockTime(today, item.receivedAt)}',
                    style: archivo(13, height: 1.22),
                  ),
                  const SizedBox(height: 8),
                  Stamp(
                    label: item.failed ? 'Failed' : 'Passed',
                    color: item.failed ? Palette.tagStamp : Palette.tagPass,
                    degrees: -4,
                    size: 14,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _explain(item),
                    style: archivo(13, weight: 640, height: 1.25),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

List<Widget> _equipmentLines(String code, String name) => [
  FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      code,
      style: archivo(
        31,
        weight: 820,
        width: LetterWidth.condensed,
        height: 1.1,
      ),
    ),
  ),
  const SizedBox(height: 2),
  Text(
    name,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: archivo(13.5, weight: 520, height: 1.22),
  ),
  const SizedBox(height: 6),
];

class _DayWall extends StatelessWidget {
  const _DayWall({
    required this.title,
    required this.items,
    required this.selectedId,
    required this.onSelect,
    super.key,
  });

  final String title;
  final List<ReceivedInspection> items;
  final String? selectedId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => _Wall(
    title: title,
    tags: [
      for (final item in items)
        (
          id: item.id,
          tag: _ReceivedTag(
            item: item,
            selected: item.id == selectedId,
            onTap: () => onSelect(item.id),
          ),
        ),
    ],
  );
}

class _Wall extends StatelessWidget {
  const _Wall({required this.title, required this.tags});

  final String title;
  final List<({String id, Widget tag})> tags;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      pageMargin(context),
      6,
      pageMargin(context),
      22,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        const SizedBox(height: 8),
        const Rail(),
        Wrap(
          spacing: 18,
          runSpacing: 6,
          children: [
            for (final (index, (:id, :tag)) in tags.indexed)
              SizedBox(
                key: ValueKey(id),
                width: wallTagWidth(context, 196),
                child: Arriving(
                  index: index,
                  child: HangingTag(
                    stringLength: 20,
                    degrees: id.hashCode.isEven ? 5 : -4,
                    followsPointer: true,
                    child: tag,
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class _ReceivedTag extends StatelessWidget {
  const _ReceivedTag({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final ReceivedInspection item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final time = item.submittedAt;
    return MergeSemantics(
      child: TagCard(
        color: item.flags.isEmpty ? Palette.idleTag : Palette.tag,
        padding: const EdgeInsets.fromLTRB(13, 2, 13, 13),
        selected: selected,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ..._equipmentLines(item.code, item.name),
            Text(
              '${item.technician}, '
              '${time.hour.toString().padLeft(2, '0')}:'
              '${time.minute.toString().padLeft(2, '0')}',
              style: archivo(13, height: 1.22),
            ),
            const SizedBox(height: 8),
            Stamp(
              label: item.failed ? 'Failed' : 'Passed',
              color: item.failed ? Palette.tagStamp : Palette.tagPass,
              degrees: -4,
              size: 14,
            ),
            for (final flag in item.flags)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  spacing: 6,
                  children: [
                    const Icon(
                      Icons.flag_sharp,
                      size: 16,
                      color: Palette.tagStamp,
                    ),
                    Expanded(
                      child: Text(
                        flag.label,
                        style: archivo(13, weight: 720, height: 1.2),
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
