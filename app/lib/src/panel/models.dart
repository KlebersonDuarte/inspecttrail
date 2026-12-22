typedef Json = Map<String, Object?>;

List<T> listOf<T>(Object? json, T Function(Json json) parse) => [
  for (final item in json! as List<Object?>) parse(item! as Json),
];

class Site {
  Site.fromJson(Json json)
    : id = json['id']! as String,
      name = json['name']! as String,
      address = json['address']! as String;

  final String id;
  final String name;
  final String address;
}

class Equipment {
  Equipment.fromJson(Json json)
    : id = json['id']! as String,
      code = json['code']! as String,
      name = json['name']! as String,
      siteId = json['siteId']! as String,
      checklistId = json['checklistId']! as String,
      active = json['active']! as bool;

  final String id;
  final String code;
  final String name;
  final String siteId;
  final String checklistId;
  final bool active;
}

class Technician {
  Technician.fromJson(Json json)
    : id = json['id']! as String,
      name = json['displayName']! as String,
      role = json['role']! as String,
      active = json['active']! as bool;

  final String id;
  final String name;
  final String role;
  final bool active;
}

class Assignment {
  const Assignment({
    required this.id,
    required this.equipmentId,
    required this.technicianId,
    required this.dueOn,
  });

  Assignment.fromJson(Json json)
    : id = json['id']! as String,
      equipmentId = json['equipmentId']! as String,
      technicianId = json['technicianId']! as String,
      dueOn = DateTime.parse(json['dueOn']! as String);

  final String id;
  final String equipmentId;
  final String technicianId;
  final DateTime dueOn;

  Assignment moveTo(String technicianId, DateTime dueOn) => Assignment(
    id: id,
    equipmentId: equipmentId,
    technicianId: technicianId,
    dueOn: dueOn,
  );
}

class ChecklistSummary {
  ChecklistSummary.fromJson(Json json)
    : id = json['id']! as String,
      name = json['name']! as String,
      publishedVersion = json['publishedVersion'] as int?,
      hasDraft = json['hasDraft']! as bool,
      equipmentCount = json['equipmentCount']! as int;

  final String id;
  final String name;
  final int? publishedVersion;
  final bool hasDraft;
  final int equipmentCount;
}

class Checklist {
  Checklist.fromJson(Json json)
    : id = json['id']! as String,
      name = json['name']! as String,
      nextVersion = json['nextVersion']! as int,
      versions = listOf(json['versions'], ChecklistVersion.fromJson);

  final String id;
  final String name;
  final int nextVersion;

  /// Newest first.
  final List<ChecklistVersion> versions;
}

class ChecklistVersion {
  ChecklistVersion.fromJson(Json json)
    : number = json['number']! as int,
      publishedAt = switch (json['publishedAt']) {
        final String text => DateTime.parse(text).toLocal(),
        _ => null,
      },
      items = listOf(json['items'], ChecklistItem.fromJson);

  final int number;
  final DateTime? publishedAt;
  final List<ChecklistItem> items;

  bool get isDraft => publishedAt == null;
}

enum ItemKind {
  passFail('pass_fail', 'Pass or fail'),
  number('number', 'Number'),
  text('text', 'Text');

  const ItemKind(this.code, this.label);

  final String code;
  final String label;
}

class ChecklistItem {
  const ChecklistItem({
    required this.prompt,
    required this.kind,
    this.itemKey,
    this.required = true,
    this.minimum,
    this.maximum,
    this.unit,
    this.photoOnFailure = false,
    this.critical = false,
  });

  ChecklistItem.fromJson(Json json)
    : itemKey = json['itemKey']! as String,
      prompt = json['prompt']! as String,
      kind = ItemKind.values.singleWhere((kind) => kind.code == json['kind']),
      required = json['required']! as bool,
      minimum = json['minimum'] as num?,
      maximum = json['maximum'] as num?,
      unit = json['unit'] as String?,
      photoOnFailure = json['photoOnFailure']! as bool,
      critical = json['critical']! as bool;

  final String? itemKey;
  final String prompt;
  final ItemKind kind;
  final bool required;
  final num? minimum;
  final num? maximum;
  final String? unit;
  final bool photoOnFailure;
  final bool critical;

  Json toJson() => {
    'itemKey': itemKey,
    'prompt': prompt,
    'kind': kind.code,
    'required': required,
    'minimum': minimum,
    'maximum': maximum,
    'unit': unit,
    'photoOnFailure': photoOnFailure,
    'critical': critical,
  };
}
