import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../design/motion.dart';
import '../design/palette.dart';
import '../design/rail.dart';
import '../design/tag.dart';
import '../design/theme.dart';
import '../session/session.dart';
import 'attempt.dart';
import 'catalog.dart';
import 'draft_guard.dart';
import 'received.dart';

/// Every section starts at the same distance from the edge.
double pageMargin(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 860 ? 16 : 28;

/// Hangs two tags side by side on a phone, unless the text is too large.
double wallTagWidth(BuildContext context, double preferred) {
  final scale = MediaQuery.textScalerOf(context).scale(1);
  final area = MediaQuery.sizeOf(context).width - 2 * pageMargin(context);
  final pair = (area - 18) / 2;
  final width = preferred * scale;
  return width > pair && pair >= 150 * scale ? pair : min(width, area);
}

class PanelShell extends ConsumerWidget {
  const PanelShell({required this.navigation, super.key});

  static const _sections = ['Board', 'Received', 'Equipment', 'Checklists'];

  final StatefulNavigationShell navigation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final wide =
        MediaQuery.sizeOf(context).width >=
        860 * MediaQuery.textScalerOf(context).scale(1);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final name = switch (ref.watch(sessionProvider)) {
      SignedIn(:final profile) => profile.displayName,
      _ => '',
    };
    final toReview = ref.watch(
      receivedProvider.select((received) => received.value?.toReview ?? 0),
    );
    final tagWidth = wide || scale > 1.3
        ? 118 * scale
        : min(118 * scale, (MediaQuery.sizeOf(context).width - 40) / 4);
    final account = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (wide)
          Text(name, style: archivo(14.5, weight: 600, color: palette.ink)),
        IconButton(
          tooltip: 'Sign out',
          icon: const Icon(Icons.logout_sharp),
          onPressed: () async {
            final leaves = await ref.read(draftGuardProvider).mayLeave(context);
            if (leaves) await ref.read(sessionProvider.notifier).signOut();
          },
        ),
      ],
    );
    final wordmark = Text(
      'InspectTrail',
      style: archivo(
        34,
        weight: 850,
        width: LetterWidth.condensed,
        height: 1,
        color: palette.ink,
      ),
    );
    final tags = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, label) in _sections.indexed)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: tagWidth < 118 ? 4 : 6),
            child: _NavigationTag(
              width: tagWidth,
              label: label,
              count: label == 'Received' ? toReview : 0,
              selected: navigation.currentIndex == index,
              onTap: () => navigation.goBranch(
                index,
                initialLocation: index == navigation.currentIndex,
              ),
            ),
          ),
      ],
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Rail(height: 12),
            if (wide)
              SizedBox(
                height: 86 + 18 * scale,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(width: 28),
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: wordmark,
                    ),
                    const SizedBox(width: 36),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: tags,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 18, right: 20),
                      child: account,
                    ),
                  ],
                ),
              )
            else ...[
              SizedBox(
                height: 82 + 18 * scale,
                child: Center(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: tags,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(child: wordmark),
                    account,
                  ],
                ),
              ),
            ],
            Expanded(
              child: SlidingSection(
                index: navigation.currentIndex,
                child: navigation,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavigationTag extends StatelessWidget {
  const _NavigationTag({
    required this.width,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final double width;
  final String label;

  /// What waits for the supervisor in this section.
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: selected ? 28 : 10),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 420),
    curve: Curves.easeOutBack,
    builder: (_, length, child) => HangingTag(
      stringLength: length,
      holeRadius: 4.5,
      trigger: (selected, count),
      degrees: selected ? 6 : 3,
      followsPointer: true,
      child: child!,
    ),
    child: Semantics(
      selected: selected,
      child: MergeSemantics(
        child: SizedBox(
          width: width,
          child: TagCard(
            color: selected ? Palette.tag : Palette.idleTag,
            cut: 11,
            holeRadius: 4.5,
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 10),
            onTap: onTap,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  text: label,
                  children: [
                    if (count > 0)
                      TextSpan(
                        text: count > 99 ? '  99+' : '  $count',
                        semanticsLabel: ', $count to review',
                        style: const TextStyle(color: Palette.tagStamp),
                      ),
                  ],
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                style: archivo(
                  15,
                  weight: selected || count > 0 ? 780 : 600,
                  width: 106,
                  height: 1.2,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Shows the catalog, or why it is not here.
class CatalogView extends ConsumerWidget {
  const CatalogView({required this.builder, super.key});

  final Widget Function(BuildContext context, Catalog catalog) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    return switch (catalog) {
      AsyncValue(:final value?) => builder(context, value),
      AsyncError(:final error) => LoadFailure(
        error: error,
        onRetry: () => ref.invalidate(catalogProvider),
      ),
      _ => const Center(
        child: CircularProgressIndicator(semanticsLabel: 'Loading'),
      ),
    };
  }
}

class LoadFailure extends StatelessWidget {
  const LoadFailure({required this.error, required this.onRetry, super.key});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        spacing: 18,
        children: [
          Text(
            failureMessage(error),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          FilledButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}

class PageHeading extends StatelessWidget {
  const PageHeading({
    required this.title,
    required this.summary,
    this.actions = const [],
    super.key,
  });

  final String title;
  final String summary;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      pageMargin(context),
      14,
      pageMargin(context),
      16,
    ),
    child: Wrap(
      spacing: 24,
      runSpacing: 14,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            const SizedBox(height: 2),
            Text(summary, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
        Wrap(spacing: 10, runSpacing: 10, children: actions),
      ],
    ),
  );
}
