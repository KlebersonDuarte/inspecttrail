import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:inspecttrail/src/json.dart';
import 'package:inspecttrail/src/phone/evidence/device_key.dart';
import 'package:inspecttrail/src/phone/evidence/server_receipt.dart';
import 'package:inspecttrail/src/phone/store/phone_data.dart';
import 'package:inspecttrail/src/phone/store/phone_database.dart';

final now = DateTime.utc(2026, 12, 22, 14, 5);

final photo = File('../samples/photo.jpg').readAsBytesSync();
final signature = File('../samples/site-signature.png').readAsBytesSync();

/// Signs with a digest, which is enough to see what was signed and by whom.
class FakeDeviceKey implements DeviceKey {
  FakeDeviceKey({this.version = 1});

  int version;
  bool broken = false;

  Uint8List _key(String technicianId) => utf8.encode('$technicianId-$version');

  static Uint8List seal(List<int> key, List<int> content) =>
      Uint8List.fromList(sha256.convert([...key, ...content]).bytes);

  @override
  Future<Uint8List> publicKey(String technicianId) async => _key(technicianId);

  @override
  Future<Uint8List> sign(
    String technicianId, {
    required Uint8List publicKey,
    required Uint8List content,
  }) async {
    if (broken || !listEquals(publicKey, _key(technicianId))) {
      throw PlatformException(code: 'key_unavailable');
    }
    return seal(publicKey, content);
  }

  @override
  Future<String> model() async => 'Test phone';
}

ServerReceipt receiptFor(String inspectionId, List<int> document) =>
    ServerReceipt(
      sequence: 7,
      content: utf8.encode(
        jsonEncode({
          'inspectionId': inspectionId,
          'documentSha256': sha256.convert(document).toString(),
        }),
      ),
      signature: Uint8List(8),
      keyId: 'server',
    );

PhoneDatabase memoryDatabase() => PhoneDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

/// A database that refuses some commands, like a phone that stops in the middle.
class FailingStatements extends QueryInterceptor {
  FailingStatements(this.fails);

  bool Function(String sql) fails;

  Future<T> _run<T>(String sql, Future<T> Function() next) =>
      fails(sql) ? Future.error(Exception('disk I/O error')) : next();

  @override
  Future<bool> ensureOpen(QueryExecutor executor, QueryExecutorUser user) =>
      super.ensureOpen(executor, _InterceptedUser(user, this));

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _run(statement, () => super.runCustom(executor, statement, args));

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _run(statement, () => super.runInsert(executor, statement, args));

  @override
  Future<int> runDelete(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _run(statement, () => super.runDelete(executor, statement, args));

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _run(statement, () => super.runSelect(executor, statement, args));
}

/// The changes of the structure run before the database opens.
class _InterceptedUser implements QueryExecutorUser {
  _InterceptedUser(this._user, this._interceptor);

  final QueryExecutorUser _user;
  final QueryInterceptor _interceptor;

  @override
  int get schemaVersion => _user.schemaVersion;

  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) =>
      _user.beforeOpen(executor.interceptWith(_interceptor), details);
}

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
  bool photoOnFailure = false,
}) => {
  'id': id,
  'prompt': 'Prompt $id',
  'kind': kind,
  'required': required,
  'minimum': minimum,
  'maximum': maximum,
  'unit': unit,
  'photoOnFailure': photoOnFailure,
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

Json assignment(
  String equipmentId, {
  String? id,
  String dueOn = '2026-12-22',
}) => {
  'id': id ?? 'a-$equipmentId',
  'equipmentId': equipmentId,
  'dueOn': dueOn,
};

Json correction(
  String equipmentId, {
  String of = 'returned',
  String reason = 'The photo is blurred',
  String dueOn = '2026-12-22',
}) => {
  ...assignment(equipmentId, id: 'c-$equipmentId', dueOn: dueOn),
  'correctionOf': of,
  'reason': reason,
};

Json review(String inspectionId, String decision, {String? reason}) => {
  'inspectionId': inspectionId,
  'decision': decision,
  'reason': reason,
  'decidedAt': '2026-12-22T15:00:00Z',
};

PhoneData phoneData({
  String technician = 'ana',
  List<Json>? sites,
  List<Json>? equipment,
  List<Json>? checklists,
  List<Json> assignments = const [],
  List<Json> corrections = const [],
  List<Json> reviews = const [],
}) => PhoneData.fromJson({
  'technicianId': technician,
  'sites': sites ?? [site()],
  'equipment': equipment ?? [_first, _second],
  'checklists': checklists ?? [checklist()],
  'assignments': assignments,
  'corrections': corrections,
  'reviews': reviews,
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
