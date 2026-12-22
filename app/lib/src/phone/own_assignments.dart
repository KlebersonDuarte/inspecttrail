import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../session/session.dart';

class OwnAssignment {
  OwnAssignment.fromJson(Map<String, Object?> json)
    : id = json['id']! as String,
      dueOn = DateTime.parse(json['dueOn']! as String),
      code = json['equipmentCode']! as String,
      equipment = json['equipmentName']! as String,
      site = json['siteName']! as String,
      address = json['siteAddress']! as String,
      checklist = json['checklistName']! as String,
      itemCount = json['itemCount']! as int;

  final String id;
  final DateTime dueOn;
  final String code;
  final String equipment;
  final String site;
  final String address;
  final String checklist;
  final int itemCount;
}

/// The nearest due date comes first.
final ownAssignmentsProvider = FutureProvider<List<OwnAssignment>>((ref) {
  ref.watch(signedInUserProvider);
  return guardSession(
    ref,
    () => ref
        .read(apiClientProvider)
        .get(
          '/assignments/mine',
          (json) => [
            for (final item in json! as List<Object?>)
              OwnAssignment.fromJson(item! as Map<String, Object?>),
          ],
        ),
  );
}, retry: (_, _) => null);
