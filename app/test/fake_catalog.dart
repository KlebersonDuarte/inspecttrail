import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:inspecttrail/src/dates.dart';

final today = DateTime(2026, 12, 22);

typedef Json = Map<String, Object?>;

/// Keeps the records a supervisor works with, like the real service does.
class FakeCatalog {
  FakeCatalog({this.role = 'supervisor', this.name = 'Carla Demo'}) {
    _assign('e1', 't1', -2);
    _assign('e2', 't1', 0);
    _assign('e3', 't2', 1);
    _assign('e4', 't3', 3);
    _assign('e6', 't1', 2);
    _assign('e7', 't2', 0);
    _assign('e8', 't3', 1);
    _assign('e10', 't3', 9);
    _assign('e11', 't2', 4);
  }

  FakeCatalog.empty({this.role = 'supervisor', this.name = 'Carla Demo'}) {
    sites.clear();
    equipment.clear();
    checklists.clear();
  }

  final String role;
  final String name;
  final requests = <http.Request>[];
  http.Response? nextChange;

  /// Documents by inspection, and the ones that were completed.
  final documents = <String, List<int>>{};
  final submitted = <String>[];

  /// Keys of the phones, and the files that arrived.
  final devices = <String>{};
  final files = <String, List<int>>{};

  /// What the panel reads about the evidence.
  String? signedBy = 'Rosa Demo';
  String? sealProblem;
  final lostFiles = <String>{};
  bool documentLost = false;
  int photos = 2;

  /// Waiting for photos, as the panel lists them.
  final arriving = <Json>[];
  final cancelled = <Json>[];
  final completed = <Json>[];

  /// What the phone receives about returned and approved inspections.
  final corrections = <Json>[];
  final reviews = <Json>[];
  final abandoned = <Json>[];

  void arrive(
    int number, {
    required DateTime since,
    int missing = 1,
    bool blocked = false,
    bool left = false,
  }) {
    final equipment = this.equipment[number - 1];
    arriving.add({
      'id': 'arriving-$number',
      'equipmentCode': equipment['code'],
      'equipmentName': equipment['name'],
      'siteName': _find(sites, equipment['siteId'])['name'],
      'technicianName': 'Ana Demo',
      'result': 'failed',
      'receivedAt': since.toUtc().toIso8601String(),
      'missingFiles': missing,
      'phoneBlocked': blocked,
      'technicianInactive': left,
    });
  }

  final phones = <Json>[
    for (final (id, name, model, used) in const [
      ('d1', 'Ana Demo', 'Google Pixel 7', '2026-12-22T11:20:00+00:00'),
      ('d2', 'Bruno Demo', 'Samsung Galaxy A54', null),
    ])
      {
        'id': id,
        'technicianId': 't1',
        'technicianName': name,
        'model': model,
        'registeredAt': '2026-12-20T12:00:00+00:00',
        'lastUsedAt': used,
        'revokedAt': null,
        'waitsForAcceptance': false,
      },
  ];
  static final photo = File('../samples/photo.jpg').readAsBytesSync();
  static final drawing = File('../samples/site-signature.png')
      .readAsBytesSync();

  /// What the panel lists, newest first.
  final received = <Json>[];

  void receive(
    int number, {
    String technician = 'Ana Demo',
    bool failed = false,
    List<String> flags = const [],
    DateTime? at,
    String? name,
    String? correctionOf,
  }) {
    final equipment = this.equipment[(number - 1) % this.equipment.length];
    final moment = at ?? today.add(Duration(hours: 9, minutes: number));
    received.insert(0, {
      'id': 'i$number',
      'equipmentId': equipment['id'],
      'equipmentCode': equipment['code'],
      'equipmentName': name ?? equipment['name'],
      'siteName': _find(sites, equipment['siteId'])['name'],
      'technicianId': 't1',
      'technicianName': technician,
      'result': failed ? 'failed' : 'passed',
      'startedAt': moment
          .subtract(const Duration(minutes: 40))
          .toUtc()
          .toIso8601String(),
      'finishedAt': moment
          .subtract(const Duration(minutes: 31))
          .toUtc()
          .toIso8601String(),
      'submittedAt': moment.toUtc().toIso8601String(),
      'flags': flags,
      'correctionOf': correctionOf,
      'review': null,
    });
  }

  /// What the critical failures ask from SupportFlow.
  final tickets = <Json>[];
  bool supportFlow = true;
  String correctionTechnician = 'Ana Demo';
  bool technicianLeft = false;

  /// Technicians whose inspection arrived before they got the work back.
  final finishedBy = <String>{};
  int hiddenTickets = 0;

  Json ticket(
    int number, {
    String item = 'q1',
    String state = 'waiting',
    String? problem,
    String? protocol,
    String? status,
    DateTime? next,
  }) {
    final inspection = _find(received, 'i$number');
    tickets.insert(0, {
      'id': 'ticket-$number-$item',
      'inspectionId': inspection['id'],
      'itemId': item,
      'prompt': 'Pressure',
      'equipmentCode': inspection['equipmentCode'],
      'equipmentName': inspection['equipmentName'],
      'siteName': inspection['siteName'],
      'createdAt': inspection['submittedAt'],
      'state': state,
      'problem': problem,
      'nextAttemptAt': next?.toUtc().toIso8601String(),
      'protocol': protocol,
      'remoteStatus': status,
    });
    return tickets.first;
  }

  Json review(String id, String decision, {String? reason, String? by}) {
    final inspection = _find(received, id);
    inspection['review'] = {
      'decision': decision,
      'reason': reason,
      'supervisorName': by ?? name,
      'decidedAt': today
          .add(const Duration(hours: 10))
          .toUtc()
          .toIso8601String(),
    };
    return inspection;
  }

  Iterable<Json> _reviewed(String? wanted) => received.where((item) {
    final decision = (item['review'] as Json?)?['decision'];
    return switch (wanted) {
      null => true,
      'waiting' => decision == null,
      _ => decision == wanted,
    };
  });

  Json? _correctionOf(String id) {
    for (final assignment in [...assignments, ...cancelled, ...completed]) {
      if (assignment['correctionOf'] != id) continue;
      return {
        'assignmentId': assignment['id'],
        'status': assignment['status'],
        'technicianName': correctionTechnician,
        'technicianInactive': technicianLeft,
        'dueOn': assignment['dueOn'],
        'inspectionId': received
            .where((item) => item['correctionOf'] == id)
            .firstOrNull?['id'],
      };
    }
    return null;
  }

  final sites = <Json>[
    _site('s1', 'Harbor Warehouse', '12 Quay Street, dock B'),
    _site('s2', 'Northside Clinic', '480 Alder Avenue'),
    _site('s3', 'Mill Road Workshop', '7 Mill Road, rear entrance'),
  ];

  final equipment = <Json>[
    _equipment(1, 'Fire extinguisher, loading dock', 's1', 'c1'),
    _equipment(2, 'Fire extinguisher, cold room', 's1', 'c1'),
    _equipment(3, 'Chain hoist 2 t, bay 3', 's1', 'c3'),
    _equipment(4, 'Main electrical panel', 's1', 'c2'),
    _equipment(5, 'Fire extinguisher, office stairs', 's1', 'c1'),
    _equipment(6, 'Fire extinguisher, reception', 's2', 'c1'),
    _equipment(7, 'Generator panel, basement', 's2', 'c2'),
    _equipment(8, 'Fire extinguisher, X-ray room', 's2', 'c1'),
    _equipment(9, 'Patient hoist, room 12', 's2', 'c3'),
    _equipment(10, 'Welding area panel', 's3', 'c2'),
    _equipment(11, 'Engine hoist 1 t', 's3', 'c3'),
    _equipment(12, 'Fire extinguisher, paint booth', 's3', 'c1'),
    _equipment(13, 'Compressor panel', 's3', 'c2', active: false),
  ];

  final assignments = <Json>[];

  final checklists = <Json>[
    _checklist('c1', 'Fire extinguisher', [
      _item('Nothing blocks access to the extinguisher', photo: true),
      _item(
        'Pressure',
        kind: 'number',
        minimum: 10,
        maximum: 14.5,
        unit: 'bar',
        photo: true,
        critical: true,
      ),
      _item('Pin and tamper seal are in place', critical: true),
      _item('Serial number on the cylinder', kind: 'text'),
    ]),
    _checklist('c2', 'Electrical panel', [_item('Door closes and locks')]),
    _checklist('c3', 'Lifting hoist', [_item('Emergency stop works')]),
  ];

  static Json _site(String id, String name, String address) => {
    'id': id,
    'name': name,
    'address': address,
  };

  static Json _equipment(
    int number,
    String name,
    String siteId,
    String checklistId, {
    bool active = true,
  }) => {
    'id': 'e$number',
    'code': 'EQ-${'$number'.padLeft(6, '0')}',
    'name': name,
    'siteId': siteId,
    'checklistId': checklistId,
    'active': active,
  };

  static Json _item(
    String prompt, {
    String kind = 'pass_fail',
    num? minimum,
    num? maximum,
    String? unit,
    bool photo = false,
    bool critical = false,
  }) => {
    'itemKey': prompt,
    'prompt': prompt,
    'kind': kind,
    'required': true,
    'minimum': minimum,
    'maximum': maximum,
    'unit': unit,
    'photoOnFailure': photo,
    'critical': critical,
  };

  static Json _checklist(String id, String name, List<Json> items) => {
    'id': id,
    'name': name,
    'nextVersion': 2,
    'draftRevision': null,
    'versions': <Json>[
      {'number': 1, 'publishedAt': '2026-12-01T12:00:00+00:00', 'items': items},
    ],
  };

  Json _assign(String equipmentId, String technicianId, int days) {
    final assignment = <String, Object?>{
      'id': 'a${assignments.length + 1}-$equipmentId',
      'equipmentId': equipmentId,
      'technicianId': technicianId,
      'dueOn': isoDate(addDays(today, days)),
      'status': 'open',
    };
    assignments.add(assignment);
    return assignment;
  }

  static List<Json> _versions(Json checklist) =>
      checklist['versions']! as List<Json>;

  static Json _summary(Json checklist, List<Json> equipment) {
    final versions = _versions(checklist);
    return {
      'id': checklist['id'],
      'name': checklist['name'],
      'publishedVersion': versions
          .where((version) => version['publishedAt'] != null)
          .firstOrNull?['number'],
      'hasDraft': versions.any((version) => version['publishedAt'] == null),
      'equipmentCount': equipment
          .where((item) => item['checklistId'] == checklist['id'])
          .length,
    };
  }

  Json _phoneData() {
    final own = [
      for (final assignment in assignments)
        if (assignment['technicianId'] == 't1' &&
            assignment['correctionOf'] == null)
          assignment,
    ];
    return {
      'technicianId': 't1',
      'sites': sites,
      'equipment': [
        for (final item in equipment)
          if (item['active']! as bool) item,
      ],
      'checklists': [
        for (final checklist in checklists)
          for (final version in _versions(checklist).take(1))
            {
              'versionId': '${checklist['id']}-v${version['number']}',
              'checklistId': checklist['id'],
              'name': checklist['name'],
              'number': version['number'],
              'items': [
                for (final (index, item)
                    in (version['items']! as List<Json>).indexed)
                  {
                    ...item,
                    'id': '${checklist['id']}-v${version['number']}-$index',
                  },
              ],
            },
      ],
      'assignments': own,
      'corrections': corrections,
      'reviews': reviews,
    };
  }

  Json document(String id) => jsonDecode(utf8.decode(documents[id]!)) as Json;

  Json _inspection(String id) => {
    'id': id,
    'status': submitted.contains(id) ? 'submitted' : 'receiving',
    'flags': const <String>[],
    'missingFiles': _missing(id),
    'receipt': submitted.contains(id) ? receipt(id, documents[id]!) : null,
  };

  List<String> _missing(String id) => [
    for (final file in (document(id)['files']! as List<Object?>).cast<Json>())
      if (!files.containsKey(file['id'])) file['id']! as String,
  ];

  static Json receipt(String id, List<int> document) => {
    'sequence': 7,
    'content': base64Encode(
      utf8.encode(
        jsonEncode({
          'inspectionId': id,
          'documentSha256': sha256.convert(document).toString(),
        }),
      ),
    ),
    'signature': base64Encode([1, 2, 3]),
    'keyId': 'server',
  };

  static http.Response _refused(int status, String code) =>
      _json({'code': code, 'detail': 'Refused: $code.'}, status);

  static Json _find(List<Json> records, Object? id) =>
      records.singleWhere((record) => record['id'] == id);

  static http.Response _json(Object? body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);

  Json lastBody() => jsonDecode(requests.last.body) as Json;

  Json get lastChange => jsonDecode(changes.last.body) as Json;

  Iterable<http.Request> get changes =>
      requests.where((request) => request.method != 'GET');

  http.Response answer(http.Request request) {
    requests.add(request);
    final path = request.url.pathSegments.skip(2).toList();
    if (request.method != 'GET') {
      if (nextChange case final refused?) {
        nextChange = null;
        return refused;
      }
    }
    if ((request.method, path) case (
      'PUT',
      ['inspections', _, 'files', final file],
    )) {
      files[file] = request.bodyBytes;
      return _json(_inspection(path[1]));
    }
    final body = request.body.isEmpty
        ? const <String, Object?>{}
        : jsonDecode(request.body) as Json;

    switch ((request.method, path)) {
      case ('GET', ['me']):
        return _json({'id': 't1', 'displayName': name, 'role': role});
      case ('GET', ['users']):
        return _json([
          for (final (id, name) in const [
            ('t1', 'Ana Demo'),
            ('t2', 'Bruno Demo'),
            ('t3', 'Davi Demo'),
          ])
            {
              'id': id,
              'displayName': name,
              'role': 'technician',
              'active': true,
            },
          {
            'id': 'u1',
            'displayName': 'Carla Demo',
            'role': 'supervisor',
            'active': true,
          },
        ]);
      case ('GET', ['sites']):
        return _json(sites);
      case ('GET', ['equipment']):
        return _json(equipment);
      case ('GET', ['equipment', final id, 'label']):
        final code = _find(equipment, id)['code'];
        return http.Response(
          '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 60 100">'
          '<rect width="60" height="100" fill="#fff"/>'
          '<text x="30" y="75" text-anchor="middle">$code</text></svg>',
          200,
        );
      case ('GET', ['checklists']):
        return _json([
          for (final checklist in checklists) _summary(checklist, equipment),
        ]);
      case ('GET', ['checklists', final id]):
        return _json(_find(checklists, id));
      case ('GET', ['assignments']):
        return _json(assignments);
      case ('GET', ['sync']):
        final data = _json(_phoneData());
        final version = '"${Object.hashAll(data.bodyBytes)}"';
        return request.headers['If-None-Match'] == version
            ? http.Response('', 304)
            : http.Response.bytes(
                data.bodyBytes,
                200,
                headers: {'etag': version},
              );
      case ('GET', ['inspections']):
        final query = request.url.queryParameters;
        final wanted = _reviewed(query['review']);
        final rest = switch (query['after']) {
          null => wanted,
          final after =>
            wanted.skipWhile((item) => item['id'] != after).skip(1),
        };
        return _json({
          'items': rest.take(50).toList(),
          'hasMore': rest.length > 50,
          'toReview': _reviewed('waiting').length,
        });
      case ('POST', ['inspections', final id, 'approve']):
        if (_find(received, id)['review'] != null) {
          return _refused(409, 'already_reviewed');
        }
        return _json(review(id, 'approved'));
      case ('POST', ['inspections', final id, 'return']):
        if (_find(received, id)['review'] != null) {
          return _refused(409, 'already_reviewed');
        }
        final returned = review(
          id,
          'returned',
          reason: body['reason']! as String,
        );
        _assign(
          returned['equipmentId']! as String,
          body['technicianId']! as String,
          daysBetween(today, DateTime.parse(body['dueOn']! as String)),
        )['correctionOf'] = id;
        return _json(returned);
      case ('POST', ['inspections', final id, 'stop-waiting']):
        final item = _find(arriving, id);
        arriving.remove(item);
        abandoned.add(item);
        return _json(item);
      case ('POST', ['inspections', final id, 'wait-again']):
        final item = _find(abandoned, id);
        abandoned.remove(item);
        arriving.add(item);
        return _json(item);
      case ('GET', ['inspections', _, 'report']):
        return http.Response.bytes([37, 80, 68, 70], 200);
      case ('GET', ['inspections', 'arriving']):
        return _json(arriving);
      case ('GET', ['inspections', final id]):
        return _json({
          'summary': _find(received, id),
          'correction': _correctionOf(id),
          'tickets': [
            for (final ticket in tickets)
              if (ticket['inspectionId'] == id) ticket,
          ],
          'seal': {
            'receipt': 12,
            'documentSha256': 'ab' * 32,
            'problem': sealProblem,
          },
          'document': documentLost
              ? null
              : {
                  'checklist': {'versionId': 'c1-v1', 'number': 1},
                  'files': [
                    for (var i = 1; i <= photos; i++)
                      {'id': 'photo-$i', 'itemId': 'q1'},
                    {'id': 'signature', 'itemId': null},
                  ],
                  'siteSignature': signedBy == null
                      ? null
                      : {'name': signedBy, 'fileId': 'signature'},
                  'siteSignatureAbsence': signedBy == null
                      ? 'Site is closed'
                      : null,
                  'answers': [
                    {
                      'itemId': 'q1',
                      'prompt': 'Pressure',
                      'value': '9.2',
                      'notApplicable': false,
                      'note': 'Gauge moves slowly',
                      'failed': true,
                    },
                    {
                      'itemId': 'q2',
                      'prompt': 'Pin and tamper seal are in place',
                      'value': 'pass',
                      'notApplicable': false,
                      'note': '',
                      'failed': false,
                    },
                    {
                      'itemId': 'q3',
                      'prompt': 'Serial number on the cylinder',
                      'value': null,
                      'notApplicable': true,
                      'note': 'Plate is missing',
                      'failed': false,
                    },
                  ],
                },
          'items': [
            {
              'id': 'q4',
              'position': 3,
              'prompt': 'Anything else to report',
              'kind': 'text',
              'minimum': null,
              'maximum': null,
              'unit': null,
            },
            {
              'id': 'q1',
              'position': 0,
              'prompt': 'Pressure',
              'kind': 'number',
              'minimum': 10,
              'maximum': 14.5,
              'unit': 'bar',
            },
            {
              'id': 'q2',
              'position': 1,
              'prompt': 'Pin and tamper seal are in place',
              'kind': 'pass_fail',
              'minimum': null,
              'maximum': null,
              'unit': null,
            },
          ],
        });
      case ('GET', ['inspections', _, 'files', final file]):
        return switch (lostFiles.contains(file)) {
          true => _refused(409, 'evidence_changed'),
          false => http.Response.bytes(
            file == 'signature' ? drawing : photo,
            200,
          ),
        };
      case ('GET', ['inspections', _, 'package']):
        return http.Response.bytes([80, 75, 3, 4], 200);
      case ('GET', ['tickets']):
        return _json({
          'connected': supportFlow,
          'items': tickets,
          'unopened':
              hiddenTickets +
              tickets.where((item) => item['state'] != 'opened').length,
          'hasMore': hiddenTickets > 0,
        });
      case ('POST', ['tickets', final id, 'retry']):
        final ticket = _find(tickets, id);
        ticket['state'] = 'waiting';
        ticket['nextAttemptAt'] = today.toUtc().toIso8601String();
        return _json(ticket);
      case ('GET', ['devices']):
        return _json(phones);
      case ('POST', ['devices', final id, final change]):
        final phone = _find(phones, id);
        phone['revokedAt'] = change == 'revoke'
            ? '2026-12-22T12:00:00+00:00'
            : null;
        phone['waitsForAcceptance'] = false;
        return _json(phone);
      case ('POST', ['devices']):
        final key = base64Decode(body['publicKey']! as String);
        devices.add(sha256.convert(key).toString());
        return _json({'id': 'd${devices.length}'});
      case ('PUT', ['inspections', final id]):
        if (!devices.contains(body['deviceKeySha256'])) {
          return _refused(409, 'device_unknown');
        }
        final stored = documents.putIfAbsent(id, () => request.bodyBytes);
        return utf8.decode(stored) == utf8.decode(request.bodyBytes)
            ? _json(_inspection(id))
            : _json({
                'code': 'inspection_content_differs',
                'detail': 'The server already has this inspection.',
              }, 409);
      case ('POST', ['inspections', final id, 'complete']):
        if (_missing(id).isNotEmpty) return _refused(409, 'files_missing');
        if (!submitted.contains(id)) submitted.add(id);
        assignments.removeWhere(
          (item) => item['id'] == document(id)['assignmentId'],
        );
        return _json(_inspection(id));
      case ('POST', ['sites']):
        sites.add({'id': 's${sites.length + 1}', ...body});
        return _json(sites.last, 201);
      case ('POST', ['equipment']):
        final number = equipment.length + 1;
        equipment.add({
          'id': 'e$number',
          'code': 'EQ-${'$number'.padLeft(6, '0')}',
          'active': true,
          ...body,
        });
        return _json(equipment.last, 201);
      case ('PATCH', [final kind, final id]):
        final record = _find(switch (kind) {
          'sites' => sites,
          'equipment' => equipment,
          _ => assignments,
        }, id)..addAll(body);
        if (kind == 'assignments' &&
            finishedBy.contains(body['technicianId'])) {
          record['status'] = 'completed';
          assignments.remove(record);
        }
        return _json(record);
      case ('POST', ['assignments']):
        final created = _assign(
          body['equipmentId']! as String,
          body['technicianId']! as String,
          daysBetween(today, DateTime.parse(body['dueOn']! as String)),
        );
        return _json(created, 201);
      case ('POST', ['assignments', final id, 'cancel']):
        final cancelled = _find(assignments, id);
        assignments.remove(cancelled);
        cancelled['status'] = 'cancelled';
        this.cancelled.add(cancelled);
        return _json(cancelled);
      case ('POST', ['assignments', final id, 'reopen']):
        final reopened = _find(cancelled, id);
        if (reopened['status'] == 'cancelled') {
          reopened['status'] = 'open';
          cancelled.remove(reopened);
          assignments.add(reopened);
        }
        return _json(reopened);
      case ('POST', ['checklists']):
        checklists.add({
          'id': 'c${checklists.length + 1}',
          'nextVersion': 1,
          'draftRevision': null,
          'versions': <Json>[],
          ...body,
        });
        return _json(checklists.last, 201);
      case ('PUT', ['checklists', final id, 'draft']):
        final checklist = _find(checklists, id);
        if (body['revision'] != checklist['draftRevision']) {
          return _refused(409, 'draft_changed');
        }
        checklist['draftRevision'] = 'r${requests.length}';
        _versions(checklist)
          ..removeWhere((version) => version['publishedAt'] == null)
          ..insert(0, {
            'number': body['version'],
            'publishedAt': null,
            'items': [
              for (final item in body['items']! as List<Object?>)
                {...item! as Json, 'itemKey': (item as Json)['prompt']},
            ],
          });
        return _json(checklist);
      case ('POST', ['checklists', final id, 'publish']):
        final checklist = _find(checklists, id);
        if (body['revision'] != checklist['draftRevision']) {
          return _refused(409, 'draft_changed');
        }
        checklist['draftRevision'] = null;
        _versions(checklist).first['publishedAt'] = '2026-12-22T12:00:00+00:00';
        checklist['nextVersion'] = (checklist['nextVersion']! as int) + 1;
        return _json(checklist);
      default:
        return http.Response('', 404);
    }
  }
}
