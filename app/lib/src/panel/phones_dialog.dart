import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../dates.dart';
import '../design/controls.dart';
import '../design/motion.dart';
import '../design/palette.dart';
import '../design/theme.dart';
import '../json.dart';
import '../session/session.dart';
import '../today.dart';
import 'attempt.dart';
import 'panel_shell.dart';

class Phone {
  Phone.fromJson(Json json)
    : id = json['id']! as String,
      technician = json['technicianName']! as String,
      model = json['model']! as String,
      registeredAt = DateTime.parse(json['registeredAt']! as String).toLocal(),
      lastUsedAt = switch (json['lastUsedAt']) {
        final String moment => DateTime.parse(moment).toLocal(),
        _ => null,
      },
      blocked = json['revokedAt'] != null,
      waits = json['waitsForAcceptance']! as bool;

  final String id;
  final String technician;
  final String model;
  final DateTime registeredAt;
  final DateTime? lastUsedAt;
  final bool blocked;

  /// A new phone of someone who already had a blocked one.
  final bool waits;
}

final phonesProvider =
    AsyncNotifierProvider.autoDispose<PhonesController, List<Phone>>(
      PhonesController.new,
      retry: (_, _) => null,
    );

class PhonesController extends AsyncNotifier<List<Phone>> {
  @override
  Future<List<Phone>> build() => guardSession(
    ref,
    () => ref
        .read(apiClientProvider)
        .get('/devices', (json) => listOf(json, Phone.fromJson)),
  );

  Future<void> change(Phone phone, {required bool blocked}) async {
    final changed = await guardSession(
      ref,
      () => ref
          .read(apiClientProvider)
          .post(
            '/devices/${phone.id}/${blocked ? 'revoke' : 'restore'}',
            null,
            (json) => Phone.fromJson(json! as Json),
          ),
    );
    if (!ref.mounted) return;
    state = AsyncData([
      for (final other in state.value ?? const <Phone>[])
        other.id == changed.id ? changed : other,
    ]);
  }
}

class PhonesDialog extends ConsumerWidget {
  const PhonesDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final today = ref.watch(todayProvider);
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
                        'Phones of the technicians',
                        style: archivo(22, weight: 760, color: palette.ink),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close phones',
                    icon: const Icon(Icons.close_sharp),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              Text(
                'Block a phone that was lost or stolen, so that nothing it '
                'seals is accepted.',
                style: archivo(15, height: 1.4, color: palette.softInk),
              ),
              const SizedBox(height: 14),
              switch (ref.watch(phonesProvider)) {
                AsyncValue(value: []) => Text(
                  'No phone sent an inspection yet.',
                  style: archivo(16, color: palette.ink),
                ),
                AsyncValue(:final value?) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, phone) in value.indexed) ...[
                      const Divider(),
                      Arriving(
                        index: index,
                        child: _PhoneRow(
                          key: ValueKey(phone.id),
                          phone: phone,
                          today: today,
                        ),
                      ),
                    ],
                  ],
                ),
                AsyncError(:final error) => LoadFailure(
                  error: error,
                  onRetry: () => ref.invalidate(phonesProvider),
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

class _PhoneRow extends ConsumerStatefulWidget {
  const _PhoneRow({required this.phone, required this.today, super.key});

  final Phone phone;
  final DateTime today;

  @override
  ConsumerState<_PhoneRow> createState() => _PhoneRowState();
}

class _PhoneRowState extends ConsumerState<_PhoneRow> {
  bool _asking = false;
  bool _changing = false;

  Future<void> _change({required bool blocked}) async {
    setState(() => _changing = true);
    await attempt(
      context,
      () => ref
          .read(phonesProvider.notifier)
          .change(widget.phone, blocked: blocked),
    );
    if (!mounted) return;
    setState(() {
      _changing = false;
      _asking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = widget.phone;
    final last = phone.lastUsedAt;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 14,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    phone.technician,
                    style: archivo(17, weight: 720, color: palette.ink),
                  ),
                  Text(
                    phone.model,
                    style: archivo(15, height: 1.3, color: palette.ink),
                  ),
                  Text(
                    last == null
                        ? 'Registered '
                              '${clockTime(widget.today, phone.registeredAt)}'
                        : 'Last contact ${clockTime(widget.today, last)}',
                    style: archivo(14.5, height: 1.3, color: palette.softInk),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      PilotLamp(
                        color: phone.waits
                            ? const Color(0xFFE3650B)
                            : phone.blocked
                            ? const Color(0xFFD23C28)
                            : const Color(0xFF39B272),
                      ),
                      Flexible(
                        child: Text(
                          phone.waits
                              ? 'New phone, waiting for you to accept it'
                              : phone.blocked
                              ? 'Blocked'
                              : 'Accepted',
                          style: archivo(14.5, weight: 640, color: palette.ink),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (phone.blocked)
                OutlinedButton(
                  onPressed: _changing ? null : () => _change(blocked: false),
                  child: Text(phone.waits ? 'Accept' : 'Accept again'),
                )
              else if (!_asking)
                OutlinedButton(
                  onPressed: () => setState(() => _asking = true),
                  child: const Text('Block'),
                ),
            ],
          ),
          Revealing(
            child: !_asking || phone.blocked
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'What it already sent stays here. What is still on '
                          'the phone waits there until you accept it again. A '
                          'new phone of ${phone.technician} will also wait for '
                          'you to accept it.',
                          style: archivo(15, height: 1.4, color: palette.ink),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            FilledButton(
                              onPressed: _changing
                                  ? null
                                  : () => _change(blocked: true),
                              child: const Text('Block phone'),
                            ),
                            TextButton(
                              onPressed: () => setState(() => _asking = false),
                              child: const Text('Keep it'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
