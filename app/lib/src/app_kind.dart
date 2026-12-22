import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session/profile.dart';

enum AppKind {
  technician(
    Role.technician,
    'Technician app',
    'Your inspections, tag by tag.',
  ),
  panel(
    Role.supervisor,
    'Supervisor panel',
    'Know what is inspected, by whom, and what comes next.',
  );

  const AppKind(this.role, this.label, this.promise);

  final Role role;
  final String label;
  final String promise;
}

final appKindProvider = Provider<AppKind>(
  (ref) => throw UnimplementedError('Provided when the app starts.'),
);
