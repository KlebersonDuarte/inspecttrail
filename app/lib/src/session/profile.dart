enum Role { technician, supervisor }

class Profile {
  const Profile({
    required this.id,
    required this.displayName,
    required this.role,
  });

  factory Profile.fromJson(Map<String, Object?> json) => switch (json) {
    {
      'id': final String id,
      'displayName': final String displayName,
      'role': final String role,
    } =>
      Profile(
        id: id,
        displayName: displayName,
        role:
            Role.values.asNameMap()[role] ??
            (throw FormatException('Unknown role', role)),
      ),
    _ => throw const FormatException('Unexpected profile'),
  };

  final String id;
  final String displayName;
  final Role role;
}
