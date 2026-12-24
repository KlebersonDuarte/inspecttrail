import '../json.dart';

/// What the supervisor chose to see.
enum ReviewView {
  waiting('To review', 'waiting', 'Everything was reviewed.'),
  approved('Approved', 'approved', 'No inspection was approved yet.'),
  returned('Returned', 'returned', 'No inspection was returned yet.'),
  all('All', null, 'Nothing arrived yet.');

  const ReviewView(this.label, this.code, this.empty);

  final String label;
  final String? code;
  final String empty;

  /// Approved and returned inspections are complete.
  bool get showsArriving => this == waiting || this == all;
}

class Review {
  Review.fromJson(Json json)
    : approved = json['decision'] == 'approved',
      reason = json['reason'] as String?,
      supervisor = json['supervisorName']! as String,
      decidedAt = DateTime.parse(json['decidedAt']! as String).toLocal();

  final bool approved;
  final String? reason;
  final String supervisor;
  final DateTime decidedAt;

  String get label => approved ? 'Approved' : 'Returned';
}

/// The work that a returned inspection asked for.
class Correction {
  Correction.fromJson(Json json)
    : assignmentId = json['assignmentId']! as String,
      cancelled = json['status'] == 'cancelled',
      open = json['status'] == 'open',
      technician = json['technicianName']! as String,
      technicianLeft = json['technicianInactive']! as bool,
      dueOn = DateTime.parse(json['dueOn']! as String),
      inspectionId = json['inspectionId'] as String?;

  final String assignmentId;
  final bool cancelled;
  final bool open;
  final String technician;
  final bool technicianLeft;
  final DateTime dueOn;

  /// The inspection that answered, once it arrives. While the correction is
  /// open, it is a late one from an earlier technician.
  final String? inspectionId;
}
