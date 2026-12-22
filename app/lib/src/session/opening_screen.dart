import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app_kind.dart';
import 'session.dart';

class OpeningScreen extends ConsumerWidget {
  const OpeningScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session is! SessionUnreachable) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(semanticsLabel: 'Opening'),
        ),
      );
    }

    final controller = ref.read(sessionProvider.notifier);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              spacing: 16,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 48),
                Text(
                  session.problem.message(ref.watch(appKindProvider)),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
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
        ),
      ),
    );
  }
}
