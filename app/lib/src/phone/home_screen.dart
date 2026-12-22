import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app_kind.dart';
import '../dates.dart';
import '../design/palette.dart';
import '../design/rail.dart';
import '../design/tag.dart';
import '../design/theme.dart';
import '../session/session.dart';
import '../session/session_problem.dart';
import '../today.dart';
import 'own_assignments.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final name = switch (ref.watch(sessionProvider)) {
      SignedIn(:final profile) => profile.displayName,
      _ => '',
    };
    final assignments = ref.watch(ownAssignmentsProvider);
    final today = ref.watch(todayProvider);

    return Scaffold(
      body: PaintedWall(
        dado: 0.16,
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(ownAssignmentsProvider);
              try {
                await ref.read(ownAssignmentsProvider.future);
              } on Exception catch (error) {
                if (!context.mounted ||
                    ref.read(sessionProvider) is! SignedIn) {
                  return;
                }
                ScaffoldMessenger.of(context)
                  ..clearSnackBars()
                  ..showSnackBar(SnackBar(content: Text(_reason(error))));
              }
            },
            child: ListView(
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
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            Text(switch (assignments.value) {
                              null => 'Your inspections',
                              final list => _summary(list, today),
                            }, style: archivo(15, color: palette.softInk)),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Sign out',
                        icon: const Icon(Icons.logout_sharp),
                        onPressed: ref.read(sessionProvider.notifier).signOut,
                      ),
                    ],
                  ),
                ),
                const Rail(height: 12),
                ...switch (assignments) {
                  AsyncValue(:final value?) when value.isEmpty => [
                    const _EmptyHook(),
                  ],
                  AsyncValue(:final value?) => _tags(value, today),
                  AsyncError(:final error) => [
                    _Failure(
                      error: error,
                      onRetry: () => ref.invalidate(ownAssignmentsProvider),
                    ),
                  ],
                  _ => const [
                    Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ],
                },
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _summary(List<OwnAssignment> list, DateTime today) {
    final urgent = list.where((item) => !item.dueOn.isAfter(today)).length;
    final total = list.length == 1
        ? '1 inspection'
        : '${list.length} inspections';
    return urgent == 0 ? total : '$total, $urgent to do now';
  }

  static List<Widget> _tags(List<OwnAssignment> list, DateTime today) => [
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: _NextTag(key: ValueKey(list.first.id), list.first, today),
        ),
      ),
    ),
    if (list.length > 1) ...[
      const SizedBox(height: 30),
      const Rail(),
      Padding(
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
                for (final item in list.skip(1))
                  SizedBox(
                    width: width,
                    child: _SmallTag(key: ValueKey(item.id), item, today),
                  ),
              ],
            );
          },
        ),
      ),
    ],
  ];
}

Color _dueColor(DateTime today, DateTime dueOn) =>
    dueOn.isBefore(today) ? const Color(0xFF8E1A0C) : Palette.tagInk;

class _NextTag extends StatelessWidget {
  const _NextTag(this.item, this.today, {super.key});

  final OwnAssignment item;
  final DateTime today;

  @override
  Widget build(BuildContext context) => HangingTag(
    stringLength: 34,
    holeRadius: 10,
    degrees: 6,
    period: const Duration(milliseconds: 1100),
    child: MergeSemantics(
      child: TagCard(
        cut: 32,
        holeRadius: 10,
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.code,
                style: archivo(
                  68,
                  weight: 850,
                  width: LetterWidth.condensed,
                  height: 1,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              item.equipment,
              style: archivo(20, weight: 700, width: 110, height: 1.2),
            ),
            const SizedBox(height: 10),
            Text(item.site, style: archivo(15.5, weight: 620, height: 1.3)),
            Text(item.address, style: archivo(15.5, height: 1.3)),
            const SizedBox(height: 16),
            Text(
              dueText(today, item.dueOn),
              style: archivo(
                19,
                weight: 780,
                height: 1.2,
                color: _dueColor(today, item.dueOn),
              ),
            ),
            Text(
              '${item.checklist}, ${item.itemCount} items to check',
              style: archivo(15, height: 1.35),
            ),
            const SizedBox(height: 20),
            PunchedMonths(month: item.dueOn.month),
          ],
        ),
      ),
    ),
  );
}

class _SmallTag extends StatelessWidget {
  const _SmallTag(this.item, this.today, {super.key});

  final OwnAssignment item;
  final DateTime today;

  @override
  Widget build(BuildContext context) => HangingTag(
    stringLength: 20,
    degrees: item.id.hashCode.isEven ? 5 : -4,
    child: MergeSemantics(
      child: TagCard(
        padding: const EdgeInsets.fromLTRB(14, 0, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.code,
                style: archivo(
                  31,
                  weight: 820,
                  width: LetterWidth.condensed,
                  height: 1.1,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(item.equipment, style: archivo(14, weight: 560, height: 1.22)),
            const SizedBox(height: 6),
            Text(item.site, style: archivo(13, height: 1.22)),
            const SizedBox(height: 6),
            Text(
              dueText(today, item.dueOn),
              style: archivo(
                13.5,
                weight: 700,
                height: 1.2,
                color: _dueColor(today, item.dueOn),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _EmptyHook extends StatelessWidget {
  const _EmptyHook();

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
                  'Nothing to inspect',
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

String _reason(Object error) => switch (error) {
  SessionException(:final problem) => problem,
  _ => SessionProblem.unavailable,
}.message(AppKind.technician);

class _Failure extends StatelessWidget {
  const _Failure({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        Text(_reason(error), style: Theme.of(context).textTheme.titleMedium),
        FilledButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    ),
  );
}
