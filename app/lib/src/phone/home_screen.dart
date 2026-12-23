import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app_kind.dart';
import '../counting.dart';
import '../dates.dart';
import '../design/controls.dart';
import '../design/motion.dart';
import '../design/palette.dart';
import '../design/rail.dart';
import '../design/stamp.dart';
import '../design/tag.dart';
import '../design/theme.dart';
import '../session/session.dart';
import '../session/session_problem.dart';
import '../today.dart';
import 'equipment_label.dart';
import 'notifications.dart';
import 'phone_page.dart';
import 'push_service.dart';
import 'store/delivery_store.dart';
import 'store/inspection_store.dart';
import 'store/phone_database.dart';
import 'sync.dart';
import 'work.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _update(BuildContext context, WidgetRef ref) async {
    final problem = await ref.read(syncProvider.notifier).run();
    if (problem == null || !context.mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(problem.message(AppKind.technician))),
      );
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final kept = ref.read(workProvider).value?.unsent ?? 0;
    if (kept > 0) {
      final leave = await showHangingDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(
            kept == 1
                ? '1 inspection was not sent'
                : '$kept inspections were not sent',
          ),
          content: const Text(
            'They stay on this phone and appear again when you sign in here. '
            'Nobody else sees them.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sign out'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Stay'),
            ),
          ],
        ),
      );
      if (leave != true) return;
    }
    await ref.read(notificationsProvider.notifier).forget();
    await ref.read(sessionProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final name = switch (ref.watch(sessionProvider)) {
      SignedIn(:final profile) => profile.displayName,
      _ => '',
    };
    final work = ref.watch(workProvider).value;
    final downloaded = ref.watch(lastDownloadProvider);
    final sent = ref.watch(sentProvider).value ?? const [];
    final status = ref.watch(syncProvider);
    final today = ref.watch(todayProvider);
    final neverDownloaded = downloaded.hasValue && downloaded.value == null;
    final waiting =
        work == null || (neverDownloaded && work.isEmpty && sent.isEmpty);

    return Scaffold(
      body: PaintedWall(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: () => _update(context, ref),
            child: ClipRect(
              clipper: const SideOverflow(),
              child: ListView(
                clipBehavior: Clip.none,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 8, 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Hello, $name',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              Text(
                                waiting
                                    ? 'Your inspections'
                                    : _summary(work, today),
                                style: archivo(15, color: palette.softInk),
                              ),
                              const SizedBox(height: 10),
                              _SyncLine(
                                status: status,
                                last: downloaded.value,
                                today: today,
                              ),
                              const _NotificationLine(),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Sign out',
                          icon: const Icon(Icons.logout_sharp),
                          onPressed: () => _signOut(context, ref),
                        ),
                      ],
                    ),
                  ),
                  const Rail.edgeToEdge(height: 12),
                  if (waiting)
                    switch (status.problem) {
                      final problem? when !status.running => _Failure(
                        problem: problem,
                        onRetry: ref.read(syncProvider.notifier).run,
                      ),
                      _ => const Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(
                          child: CircularProgressIndicator(
                            semanticsLabel: 'Loading',
                          ),
                        ),
                      ),
                    }
                  else ...[
                    if (neverDownloaded)
                      _MissingList(
                        problem: status.running ? null : status.problem,
                        onRetry: ref.read(syncProvider.notifier).run,
                      ),
                    if (work.open.isEmpty && neverDownloaded)
                      const SizedBox.shrink()
                    else if (work.open.isEmpty)
                      _EmptyHook(
                        finished: work.waiting.isNotEmpty || sent.isNotEmpty,
                      )
                    else
                      ..._open(context, work.open, today),
                    if (work.refused.isNotEmpty)
                      ..._finished(
                        context,
                        'Not accepted by the server',
                        work.refused,
                        today,
                      ),
                    if (work.waiting.isNotEmpty)
                      ..._finished(
                        context,
                        'Finished, waiting to be sent',
                        work.waiting,
                        today,
                      ),
                    if (sent.isNotEmpty) _SentList(sent: sent, today: today),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: BottomShelf(
        child: ShelfButton(
          label: 'Scan equipment',
          icon: Icons.qr_code_scanner_sharp,
          onPressed: waiting ? null : () => context.push('/scan'),
        ),
      ),
    );
  }

  static String _summary(Work work, DateTime today) {
    final list = work.open;
    final urgent = list
        .where((item) => !(item.dueOn?.isAfter(today) ?? false))
        .length;
    final total = list.length == 1
        ? '1 inspection'
        : '${list.length} inspections';
    return urgent == 0 ? total : '$total, $urgent to do now';
  }

  static List<Widget> _open(
    BuildContext context,
    List<WorkItem> list,
    DateTime today,
  ) => [
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: _NextTag(key: ValueKey(list.first.key), list.first, today),
        ),
      ),
    ),
    if (list.length > 1) ...[
      const SizedBox(height: 30),
      const Rail.edgeToEdge(),
      _TagWall([
        for (final item in list.skip(1))
          _SmallTag(
            key: ValueKey(item.key),
            work: item,
            onTap: () => _openWork(context, item),
            footer: WorkStatus(work: item, today: today, small: true),
          ),
      ]),
    ],
  ];

  static List<Widget> _finished(
    BuildContext context,
    String title,
    List<WorkItem> list,
    DateTime today,
  ) => [
    const SizedBox(height: 34),
    Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Semantics(
        header: true,
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
    ),
    const Rail.edgeToEdge(),
    _TagWall([
      for (final item in list)
        _SmallTag(
          key: ValueKey(item.inspection!.id),
          work: item,
          color: Palette.idleTag,
          onTap: () => _openWork(context, item),
          footer: _FinishedNote(work: item, today: today),
        ),
    ]),
  ];
}

void _openWork(BuildContext context, WorkItem work) =>
    context.push(locationOf(work));

/// Asks once. Android keeps the answer, and its settings can change it.
class _NotificationLine extends ConsumerWidget {
  const _NotificationLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final asks = ref.watch(notificationsProvider) == PushPermission.notAsked;
    return Revealing(
      child: !asks
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  Text(
                    'New inspections can arrive as notifications',
                    style: archivo(14.5, color: palette.softInk),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: ref.read(notificationsProvider.notifier).ask,
                    child: const Text('Turn on'),
                  ),
                ],
              ),
            ),
    );
  }
}

class _SyncLine extends StatelessWidget {
  const _SyncLine({
    required this.status,
    required this.last,
    required this.today,
  });

  final SyncStatus status;
  final DateTime? last;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final when = switch (last) {
      final last? => clockTime(today, last),
      null => null,
    };
    final (color, text) = switch (status) {
      SyncStatus(step: SyncStep.sending) => (
        Palette.tag,
        'Sending your inspections',
      ),
      SyncStatus(step: SyncStep.updating) => (Palette.tag, 'Updating the list'),
      SyncStatus(problem: final problem?) => (
        const Color(0xFFE3650B),
        [
          switch (problem) {
            SessionProblem.storage => 'The phone is out of space',
            SessionProblem.unavailable => 'The server did not answer',
            SessionProblem.phoneBlocked => 'This phone is not accepted',
            SessionProblem.cannotSeal =>
              'The phone could not seal an inspection',
            _ => 'No connection',
          },
          if (when != null) 'Updated $when',
        ].join('. '),
      ),
      _ => (const Color(0xFF39B272), when == null ? 'Ready' : 'Updated $when'),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 9,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: PilotLamp(color: color, blinks: status.running),
        ),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(
              text,
              style: archivo(14.5, weight: 580, color: palette.ink),
            ),
          ),
        ),
      ],
    );
  }
}

class _TagWall extends StatelessWidget {
  const _TagWall(this.tags);

  final List<Widget> tags;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: LayoutBuilder(
      builder: (context, area) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final columns = scale > 1.4 ? 1 : (area.maxWidth / 170).floor();
        final count = columns < 1 ? 1 : columns;
        final width = (area.maxWidth - 12 * (count - 1)) / count;
        return Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final (index, tag) in tags.indexed)
              SizedBox(
                key: tag.key,
                width: width,
                child: Arriving(index: index, child: tag),
              ),
          ],
        );
      },
    ),
  );
}

class _NextTag extends StatelessWidget {
  const _NextTag(this.work, this.today, {super.key});

  final WorkItem work;
  final DateTime today;

  @override
  Widget build(BuildContext context) => LargeTag(
    work: work,
    onTap: () => _openWork(context, work),
    children: [
      WorkStatus(work: work, today: today),
      if (work.version case final version? when work.inspection == null)
        Text(
          '${version.name}, ${counted(work.items.length, 'item')} to check',
          style: archivo(15, height: 1.35),
        ),
      if (work.dueOn case final dueOn?) ...[
        const SizedBox(height: 20),
        PunchedMonths(month: dueOn.month),
      ],
      const SizedBox(height: 20),
      Row(
        spacing: 8,
        children: [
          Flexible(
            child: Text(
              work.inspection == null
                  ? work.correctionOf == null
                        ? 'Open this equipment'
                        : 'See what to correct'
                  : 'Continue this inspection',
              style: archivo(17, weight: 760, height: 1.2),
            ),
          ),
          const Icon(Icons.arrow_forward_sharp, color: Palette.tagInk),
        ],
      ),
    ],
  );
}

class _SmallTag extends StatelessWidget {
  const _SmallTag({
    required this.work,
    required this.onTap,
    required this.footer,
    this.color = Palette.tag,
    super.key,
  });

  final WorkItem work;
  final VoidCallback onTap;
  final Widget footer;
  final Color color;

  @override
  Widget build(BuildContext context) => HangingTag(
    stringLength: 20,
    degrees: work.equipment.id.hashCode.isEven ? 5 : -4,
    child: MergeSemantics(
      child: TagCard(
        color: color,
        padding: const EdgeInsets.fromLTRB(14, 0, 12, 14),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                work.equipment.code,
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
              work.equipment.name,
              style: archivo(14, weight: 560, height: 1.22),
            ),
            const SizedBox(height: 6),
            Text(work.site.name, style: archivo(13, height: 1.22)),
            const SizedBox(height: 6),
            footer,
          ],
        ),
      ),
    ),
  );
}

class _FinishedNote extends StatelessWidget {
  const _FinishedNote({required this.work, required this.today});

  final WorkItem work;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final failed = work.inspection!.result == InspectionResult.failed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(
          'Finished ${clockTime(today, work.inspection!.finishedAt!.toLocal())}',
          style: archivo(13.5, weight: 600, height: 1.2),
        ),
        Stamp(
          label: failed ? 'Failed' : 'Passed',
          color: failed ? Palette.tagStamp : Palette.tagPass,
          degrees: -4,
          size: 14,
        ),
      ],
    );
  }
}

/// The log of what already left this phone.
class _SentList extends StatelessWidget {
  const _SentList({required this.sent, required this.today});

  final List<SentInspection> sent;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 34, 20, 0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Sent to the server',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Text(
                'Each one stays on this phone for '
                '${sentInspectionsStay.inDays} days.',
                style: archivo(14.5, color: palette.softInk),
              ),
              const SizedBox(height: 10),
              Material(
                color: palette.sheet,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, item) in sent.indexed)
                      Arriving(
                        key: ValueKey(item.id),
                        index: index,
                        child: _SentLine(item: item, today: today),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SentLine extends StatelessWidget {
  const _SentLine({required this.item, required this.today});

  final SentInspection item;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final failed = item.result == InspectionResult.failed;
    return MergeSemantics(
      child: InkWell(
        onTap: () => context.push('/inspection/${item.id}'),
        child: Container(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: palette.line)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 14,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.code,
                    style: archivo(
                      24,
                      weight: 820,
                      width: LetterWidth.condensed,
                      height: 1.1,
                      color: palette.ink,
                    ),
                  ),
                  Text(
                    item.name,
                    style: archivo(14.5, height: 1.25, color: palette.ink),
                  ),
                  Text(
                    'Sent ${clockTime(today, item.sentAt)}',
                    style: archivo(13.5, height: 1.3, color: palette.softInk),
                  ),
                  if (item.review case final review?)
                    Text(
                      switch (review.decision) {
                        ReviewDecision.approved => 'Approved',
                        ReviewDecision.returned => 'Returned for correction',
                      },
                      style: archivo(
                        14.5,
                        weight: 720,
                        height: 1.35,
                        color: review.decision == ReviewDecision.approved
                            ? palette.pass
                            : palette.stamp,
                      ),
                    ),
                ],
              ),
              Stamp(
                label: failed ? 'Failed' : 'Passed',
                color: failed ? palette.stamp : palette.pass,
                degrees: -4,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyHook extends StatelessWidget {
  const _EmptyHook({required this.finished});

  final bool finished;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 28),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: HangingTag(
          stringLength: 34,
          holeRadius: 8,
          child: TagCard(
            color: Palette.idleTag,
            cut: 24,
            holeRadius: 8,
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  finished ? 'Everything is done' : 'Nothing to inspect',
                  style: archivo(
                    30,
                    weight: 820,
                    width: LetterWidth.condensed,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'New inspections hang here as soon as your supervisor '
                  'assigns them. Pull down to check again.',
                  style: archivo(15),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Another person used this phone, and only the finished work is left here.
class _MissingList extends StatelessWidget {
  const _MissingList({required this.problem, required this.onRetry});

  /// Missing while the list is on its way.
  final SessionProblem? problem;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(28, 28, 28, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        Text(
          'Your list is not on this phone yet',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        Text(
          problem?.message(AppKind.technician) ?? 'It is being downloaded now.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        if (problem != null)
          FilledButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    ),
  );
}

class _Failure extends StatelessWidget {
  const _Failure({required this.problem, required this.onRetry});

  final SessionProblem problem;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        Text(
          problem.message(AppKind.technician),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        FilledButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    ),
  );
}
