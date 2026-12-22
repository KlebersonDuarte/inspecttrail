import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session/profile.dart';

enum AppKind {
  technician(Role.technician, 'Technician app'),
  panel(Role.supervisor, 'Supervisor panel');

  const AppKind(this.role, this.label);

  final Role role;
  final String label;
}

final appKindProvider = Provider<AppKind>(
  (ref) => throw UnimplementedError('Provided when the app starts.'),
);
