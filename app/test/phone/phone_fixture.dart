import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:inspecttrail/src/json.dart';
import 'package:inspecttrail/src/phone/store/phone_data.dart';
import 'package:inspecttrail/src/phone/store/phone_database.dart';

final now = DateTime.utc(2026, 12, 22, 14, 5);

PhoneDatabase memoryDatabase() => PhoneDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

Json site({String id = 's1', String name = 'Harbor Warehouse'}) => {
  'id': id,
  'name': name,
  'address': '12 Quay Street, dock B',
};

Json equipment(int number, {String siteId = 's1', String checklist = 'c1'}) => {
  'id': 'e$number',
  'code': 'EQ-${'$number'.padLeft(6, '0')}',
  'name': 'Fire extinguisher $number',
  'siteId': siteId,
  'checklistId': checklist,
};

Json item(
  String id, {
  String kind = 'pass_fail',
  bool required = true,
  num? minimum,
  num? maximum,
  String? unit,
}) => {
  'id': id,
  'prompt': 'Prompt $id',
  'kind': kind,
  'required': required,
  'minimum': minimum,
  'maximum': maximum,
  'unit': unit,
  'photoOnFailure': false,
  'critical': false,
};

Json checklist({String version = 'v1', int number = 1, List<Json>? items}) => {
  'versionId': version,
  'checklistId': 'c1',
  'name': 'Fire extinguisher',
  'number': number,
  'items':
      items ??
      [
        item('$version-pin'),
        item('$version-pressure', kind: 'number', minimum: 10, maximum: 14),
        item('$version-notes', kind: 'text', required: false),
      ],
};

Json assignment(String equipmentId, {String dueOn = '2026-12-22'}) => {
  'id': 'a-$equipmentId',
  'equipmentId': equipmentId,
  'dueOn': dueOn,
};

PhoneData phoneData({
  String technician = 'ana',
  List<Json>? sites,
  List<Json>? equipment,
  List<Json>? checklists,
  List<Json> assignments = const [],
}) => PhoneData.fromJson({
  'technicianId': technician,
  'sites': sites ?? [site()],
  'equipment': equipment ?? [_first, _second],
  'checklists': checklists ?? [checklist()],
  'assignments': assignments,
});

final _first = equipment(1);
final _second = equipment(2);

Answer answer(
  String inspection,
  String item, {
  String value = '',
  String note = '',
  bool notApplicable = false,
}) => Answer(
  inspectionId: inspection,
  itemId: item,
  value: value,
  note: note,
  notApplicable: notApplicable,
);
