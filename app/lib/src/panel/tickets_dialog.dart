import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/motion.dart';
import '../design/palette.dart';
import '../design/theme.dart';
import 'panel_shell.dart';
import 'ticket_slip.dart';
import 'tickets.dart';

/// Every ticket that the critical failures opened, or still have to open.
/// Closes with the inspection that the person wants to see.
class TicketsDialog extends ConsumerWidget {
  const TicketsDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    return Dialog(
      child: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        'SupportFlow tickets',
                        style: archivo(22, weight: 760, color: palette.ink),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close tickets',
                    icon: const Icon(Icons.close_sharp),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              Text(
                'Each critical failure asks for a repair. A failure that '
                'repeats joins the ticket that is still open.',
                style: archivo(15, height: 1.4, color: palette.softInk),
              ),
              const SizedBox(height: 18),
              switch (ref.watch(ticketsProvider)) {
                AsyncValue(value: TicketList(items: [], :final connected)) =>
                  Text(
                    connected
                        ? 'No critical failure so far.'
                        : 'No critical failure so far. SupportFlow is not '
                              'connected to this server yet.',
                    style: archivo(16, height: 1.4, color: palette.ink),
                  ),
                AsyncValue(:final value?) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    for (final (index, ticket) in value.items.indexed)
                      Arriving(
                        key: ValueKey(ticket.id),
                        index: index,
                        child: TicketSlip(
                          ticket,
                          onOpen: () =>
                              Navigator.pop(context, ticket.inspectionId),
                        ),
                      ),
                    if (value.hasMore)
                      Text(
                        'Only the newest tickets are here. Open an inspection '
                        'to see an older one.',
                        style: archivo(
                          14.5,
                          height: 1.4,
                          color: palette.softInk,
                        ),
                      ),
                  ],
                ),
                AsyncError(:final error) => LoadFailure(
                  error: error,
                  onRetry: () => ref.invalidate(ticketsProvider),
                ),
                _ => const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(
                    child: CircularProgressIndicator(semanticsLabel: 'Loading'),
                  ),
                ),
              },
            ],
          ),
        ),
      ),
    );
  }
}
