import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app_kind.dart';
import '../design/palette.dart';
import '../design/rail.dart';
import '../design/tag.dart';
import '../design/theme.dart';
import 'session.dart';

class OpeningScreen extends ConsumerWidget {
  const OpeningScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final controller = ref.read(sessionProvider.notifier);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Rail.edgeToEdge(height: 14),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: HangingTag(
                      stringLength: 90,
                      holeRadius: 9,
                      trigger: session is SessionUnreachable,
                      child: TagCard(
                        color: session is SessionUnreachable
                            ? Palette.idleTag
                            : Palette.tag,
                        cut: 28,
                        holeRadius: 9,
                        padding: const EdgeInsets.fromLTRB(24, 6, 24, 26),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'InspectTrail',
                              style: archivo(
                                44,
                                weight: 850,
                                width: LetterWidth.condensed,
                                height: 1,
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (session case SessionUnreachable(
                              :final problem,
                            )) ...[
                              Text(
                                problem.message(ref.watch(appKindProvider)),
                                style: archivo(16, weight: 560),
                              ),
                              const SizedBox(height: 18),
                              Theme(
                                data: onTagTheme,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  spacing: 6,
                                  children: [
                                    FilledButton(
                                      onPressed: controller.retry,
                                      child: const Text('Try again'),
                                    ),
                                    TextButton(
                                      onPressed: controller.signOut,
                                      child: const Text('Sign out'),
                                    ),
                                  ],
                                ),
                              ),
                            ] else
                              const LinearProgressIndicator(
                                semanticsLabel: 'Opening',
                                color: Palette.tagInk,
                                backgroundColor: Color(0x330A2328),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
