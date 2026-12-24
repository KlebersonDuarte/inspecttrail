import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../design/controls.dart';
import '../design/motion.dart';
import '../design/palette.dart';
import '../design/theme.dart';
import '../design/ticket_stub.dart';
import '../today.dart';
import 'attempt.dart';
import 'tickets.dart';

/// Where the ticket of a critical failure is on its way to SupportFlow.
class TicketSlip extends ConsumerStatefulWidget {
  const TicketSlip(this.ticket, {this.onOpen, super.key});

  final FailureTicket ticket;

  /// Opens the inspection. Missing where the inspection is already open.
  final VoidCallback? onOpen;

  @override
  ConsumerState<TicketSlip> createState() => _TicketSlipState();
}

class _TicketSlipState extends ConsumerState<TicketSlip> {
  static const _softInk = Color(0xFF44605F);
  static const _green = Color(0xFF39B272);
  static const _orange = Color(0xFFE3650B);
  static const _red = Color(0xFFD23C28);

  bool _asking = false;

  Future<void> _tryAgain() async {
    setState(() => _asking = true);
    await attempt(
      context,
      () => ref.read(ticketsProvider.notifier).tryAgain(widget.ticket.id),
    );
    if (mounted) setState(() => _asking = false);
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(ticketsProvider).value;
    final ticket = list?.find(widget.ticket.id) ?? widget.ticket;
    final connected = list?.connected ?? true;
    final trying = _asking || (list?.trying.contains(ticket.id) ?? false);
    final opened = ticket.state == TicketState.opened;
    final retries = connected && (!opened || ticket.isGone);
    final (lamp, status) = _status(ticket, connected, trying);

    return TicketStub(
      torn: opened,
      color: switch (ticket.state) {
        TicketState.opened => const Color(0xFF8FD3B4),
        TicketState.waiting => Palette.tag,
        TicketState.attention => const Color(0xFFF0A394),
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.onOpen != null) ...[
            Text(
              '${ticket.code}, ${ticket.name}',
              style: archivo(
                14.5,
                weight: 700,
                height: 1.25,
                color: Palette.tagInk,
              ),
            ),
            Text(
              '${ticket.prompt}. Failed at ${ticket.site}, '
              '${clockTime(ref.watch(todayProvider), ticket.createdAt)}.',
              style: archivo(14, height: 1.3, color: _softInk),
            ),
            const SizedBox(height: 8),
          ],
          AnimatedSwitcher(
            duration: Duration(milliseconds: reducesMotion(context) ? 0 : 320),
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topLeft,
              children: [...previous, ?current],
            ),
            child: Text(
              ticket.protocol ?? 'Ticket not opened yet',
              key: ValueKey(ticket.protocol),
              style: archivo(
                ticket.protocol == null ? 19 : 26,
                weight: 820,
                width: LetterWidth.condensed,
                height: 1.1,
                color: Palette.tagInk,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: PilotLamp(color: lamp, blinks: trying),
              ),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    status,
                    style: archivo(
                      14.5,
                      weight: 580,
                      height: 1.3,
                      color: Palette.tagInk,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (widget.onOpen != null || retries)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 18,
                children: [
                  if (retries)
                    _SlipButton(
                      ticket.isGone ? 'Open it again' : 'Try now',
                      trying ? null : _tryAgain,
                    ),
                  if (widget.onOpen case final onOpen?)
                    _SlipButton('See inspection', onOpen),
                ],
              ),
            ),
        ],
      ),
    );
  }

  (Color, String) _status(FailureTicket ticket, bool connected, bool trying) {
    if (ticket.state == TicketState.opened) {
      return switch (ticket.remoteStatus) {
        'InProgress' => (Palette.tag, 'Being handled in SupportFlow'),
        'Resolved' => (_green, 'Resolved in SupportFlow'),
        'Closed' => (_green, 'Closed in SupportFlow'),
        'Cancelled' => (_softInk, 'Cancelled in SupportFlow'),
        FailureTicket.gone => (_red, 'SupportFlow no longer has this ticket'),
        _ => (_orange, 'Open in SupportFlow, not started yet'),
      };
    }
    if (!connected) {
      return (
        _softInk,
        'SupportFlow is not connected to this server. The ticket opens by '
            'itself when it is.',
      );
    }
    if (trying) return (Palette.tag, 'Trying now');
    final reason = switch (ticket.problem) {
      'unavailable' => 'SupportFlow did not answer.',
      'storage_unavailable' => 'The photos could not be read.',
      'sign_in_refused' =>
        'SupportFlow refused the account of this server. Correct it in the '
            'server settings.',
      'category_missing' =>
        'SupportFlow does not have the category of these tickets, or it is '
            'inactive.',
      'refused' => 'SupportFlow did not accept this ticket.',
      null => 'On its way to SupportFlow.',
      _ => 'It was not opened.',
    };
    if (ticket.state == TicketState.attention) return (_red, reason);
    return (
      ticket.problem == null ? Palette.tag : _orange,
      switch (ticket.nextAttemptAt) {
        final next? when ticket.problem != null =>
          '$reason Next try ${clockTime(ref.watch(todayProvider), next)}.',
        _ => reason,
      },
    );
  }
}

class _SlipButton extends StatelessWidget {
  const _SlipButton(this.label, this.onPressed);

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      foregroundColor: Palette.tagInk,
      disabledForegroundColor: const Color(0xFF6B8382),
      padding: EdgeInsets.zero,
    ),
    onPressed: onPressed,
    child: Text(label),
  );
}
