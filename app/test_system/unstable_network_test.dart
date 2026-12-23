import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:inspecttrail/src/api_client.dart';
import 'package:inspecttrail/src/app_kind.dart';
import 'package:inspecttrail/src/dates.dart';
import 'package:inspecttrail/src/json.dart';
import 'package:inspecttrail/src/phone/evidence/device_key.dart';
import 'package:inspecttrail/src/phone/inspection/rules.dart';
import 'package:inspecttrail/src/phone/phone_routes.dart';
import 'package:inspecttrail/src/phone/store/phone_database.dart';
import 'package:inspecttrail/src/phone/sync.dart';
import 'package:inspecttrail/src/phone/work.dart';
import 'package:inspecttrail/src/session/session.dart';
import 'package:inspecttrail/src/session/sign_in_service.dart';

final _api = Platform.environment['API_URL'] ?? 'http://127.0.0.1:5080';
final _signIn = Platform.environment['SIGN_IN_URL'] ?? 'http://127.0.0.1:9099';
final _restartCommand = Platform.environment['RESTART_COMMAND'];

const _amount = 20;

/// Loses requests before they leave and answers after the server worked.
class UnstableClient extends http.BaseClient {
  final _inner = http.Client();
  bool online = true;
  bool stable = true;
  int requests = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!online) throw http.ClientException('offline');
    if (stable) return _inner.send(request);
    requests++;
    if (requests % 5 == 0) throw http.ClientException('lost before');
    final response = await _inner.send(request);
    if (requests % 3 == 0) {
      await response.stream.drain<void>();
      throw http.ClientException('lost after');
    }
    return response;
  }
}

class EmulatorSignIn implements SignInService {
  const EmulatorSignIn(this.name);

  final String name;

  @override
  Future<bool> hasAccount() async => true;

  @override
  Future<void> signIn(String email, String password) async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<String> token({bool refresh = false}) async {
    final answer = await http.post(
      Uri.parse(
        '$_signIn/identitytoolkit.googleapis.com/v1/'
        'accounts:signInWithPassword?key=local',
      ),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({
        'email': '$name@demo.test',
        'password': Platform.environment['DEMO_PASSWORD'] ?? 'inspect-demo',
        'returnSecureToken': true,
      }),
    );
    return (jsonDecode(answer.body) as Json)['idToken']! as String;
  }
}

/// Seals like the phone does, because the real server checks it.
class OpensslKey implements DeviceKey {
  OpensslKey(this.folder);

  final Directory folder;

  String get _private => '${folder.path}/private.pem';

  Future<void> create() => _openssl([
    'genpkey',
    ...['-algorithm', 'EC', '-pkeyopt', 'ec_paramgen_curve:P-256'],
    ...['-out', _private],
  ]);

  Future<Uint8List> _openssl(List<String> arguments) async {
    final result = await Process.run(
      'openssl',
      arguments,
      stdoutEncoding: null,
    );
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return Uint8List.fromList(result.stdout as List<int>);
  }

  @override
  Future<String> model() async => 'System test';

  @override
  Future<Uint8List> publicKey(String technicianId) =>
      _openssl(['pkey', '-in', _private, '-pubout', '-outform', 'DER']);

  @override
  Future<Uint8List> sign(
    String technicianId, {
    required Uint8List publicKey,
    required Uint8List content,
  }) async {
    final file = await File('${folder.path}/content').writeAsBytes(content);
    return _openssl(['dgst', '-sha256', '-sign', _private, file.path]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('$_amount offline inspections arrive once over a bad network', () async {
    final supervisor = ApiClient(
      baseUrl: Uri.parse(_api),
      client: http.Client(),
      token: const EmulatorSignIn('carla').token,
    );
    Json body(Object? json) => json! as Json;
    String id(Object? json) => body(json)['id']! as String;

    final network = UnstableClient();
    final database = PhoneDatabase(NativeDatabase.memory());
    final folder = await Directory.systemTemp.createTemp('inspecttrail');
    addTearDown(() => folder.delete(recursive: true));
    final key = OpensslKey(folder);
    await key.create();
    final photo = await File('../samples/photo.jpg').readAsBytes();
    final drawing = await File('../samples/site-signature.png').readAsBytes();
    final phone = ProviderContainer(
      overrides: [
        ...phoneOverrides,
        appKindProvider.overrideWithValue(AppKind.technician),
        phoneDatabaseProvider.overrideWithValue(database),
        deviceKeyProvider.overrideWithValue(key),
        signInServiceProvider.overrideWithValue(const EmulatorSignIn('ana')),
        apiClientProvider.overrideWith(
          (ref) => ApiClient(
            baseUrl: Uri.parse(_api),
            client: network,
            token: ref.watch(signInServiceProvider).token,
          ),
        ),
      ],
    );
    addTearDown(database.close);
    addTearDown(phone.dispose);
    phone.listen(syncProvider, (_, _) {});
    while (phone.read(signedInUserProvider) == null) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    final ana = phone.read(signedInUserProvider)!;

    final device = await phone.read(apiClientProvider).post('/devices', {
      'publicKey': base64Encode(await key.publicKey(ana)),
      'model': await key.model(),
    }, id);
    await supervisor.post('/devices/$device/restore', const {}, body);

    final run = DateTime.now().millisecondsSinceEpoch;
    final checklist = await supervisor.post('/checklists', {
      'name': 'Unstable network $run',
    }, id);
    await supervisor.put('/checklists/$checklist/draft', {
      'version': 1,
      'items': [
        {
          'prompt': 'Fixação do suporte',
          'kind': 'pass_fail',
          'required': true,
          'photoOnFailure': true,
        },
        {
          'prompt': 'Pressure',
          'kind': 'number',
          'required': true,
          'minimum': 10,
          'maximum': 14.5,
          'unit': 'bar',
        },
        {'prompt': 'Serial number', 'kind': 'text', 'required': true},
        {'prompt': 'Optional note', 'kind': 'text', 'required': false},
      ],
    }, body);
    await supervisor.post('/checklists/$checklist/publish', {
      'version': 1,
    }, body);
    final site = await supervisor.post('/sites', {
      'name': 'Unstable network $run',
      'address': '1 Test Street',
    }, id);
    final equipment = <String>[];
    for (var i = 0; i < _amount; i++) {
      equipment.add(
        await supervisor.post('/equipment', {
          'name': 'Unstable network $i',
          'siteId': site,
          'checklistId': checklist,
        }, id),
      );
      await supervisor.post('/assignments', {
        'equipmentId': equipment.last,
        'technicianId': ana,
        'dueOn': isoDate(DateTime.now()),
      }, body);
    }

    expect(await phone.read(syncProvider.notifier).run(), isNull);
    expect(await phone.read(syncProvider.notifier).run(), isNull);

    network.online = false;
    final store = phone.read(inspectionStoreProvider);
    final sent = <String>[];
    for (final (index, item) in equipment.indexed) {
      final inspection = await store.start(item, ana, DateTime.now());
      final version = (await store.watchInspection(inspection, ana).first)!;
      final values = [
        if (index.isEven) passValue else failValue,
        '12,${index}5',
        'Nº $index 🔧\u0000 "x"\nline',
      ];
      for (final (position, value) in values.indexed) {
        await store.saveAnswer(
          Answer(
            inspectionId: inspection,
            itemId: version.items[position].id,
            value: value,
            note: position == 0 ? 'Observação\u0007 $index' : '',
            notApplicable: false,
          ),
        );
      }
      if (index.isOdd) {
        await store.addPhoto(
          inspection,
          version.items.first.id,
          photo,
          DateTime.now(),
        );
      }
      if (index % 3 == 0) {
        await store.explainAbsence(inspection, 'Ninguém no local');
      } else {
        await store.sign(inspection, 'Rosa Demo', drawing, DateTime.now());
      }
      await store.finish(inspection, DateTime.now());
      sent.add(inspection);
    }
    await phone.read(syncProvider.notifier).run();
    expect(
      await phone.read(deliveryStoreProvider).waiting(ana),
      hasLength(_amount),
    );

    network
      ..online = true
      ..stable = false;
    final restart = _restartCommand;
    final restarts = restart == null
        ? Future<void>.value()
        : Future(() async {
            for (var i = 0; i < 2; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 700));
              final result = await Process.run('sh', ['-c', restart]);
              expect(result.exitCode, 0, reason: '${result.stderr}');
            }
          });
    final limit = DateTime.now().add(const Duration(minutes: 3));
    while ((await phone.read(deliveryStoreProvider).waiting(ana)).isNotEmpty) {
      expect(DateTime.now().isBefore(limit), isTrue, reason: 'still waiting');
      await phone.read(syncProvider.notifier).send();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    await restarts;
    network.stable = true;
    while (await phone.read(syncProvider.notifier).run() != null) {
      expect(DateTime.now().isBefore(limit), isTrue, reason: 'no download');
      await Future<void>.delayed(const Duration(seconds: 1));
    }

    final kept = await database.select(database.inspections).get();
    expect(kept.map((row) => row.delivery).toSet(), {Delivery.sent});
    final arrived = await supervisor.get(
      '/inspections',
      (json) => [
        for (final item in listOf(body(json)['items'], (item) => item))
          if (equipment.contains(item['equipmentId'])) item,
      ],
    );
    expect(arrived.map((item) => item['id']).toSet(), sent.toSet());
    expect(arrived, hasLength(_amount));
    expect(arrived.expand((item) => item['flags']! as List<Object?>), isEmpty);
    final work = await store.watchWork(ana).first;
    expect(
      work.open.where((item) => equipment.contains(item.equipment.id)),
      isEmpty,
    );
    expect(await database.select(database.evidenceContents).get(), isEmpty);
    final receipts = await database.select(database.receipts).get();
    expect(receipts.map((row) => row.inspectionId).toSet(), sent.toSet());
    for (final inspection in sent) {
      final details = await supervisor.get('/inspections/$inspection', body);
      expect(body(details['seal'])['problem'], isNull);
      for (final file in listOf(
        body(details['document'])['files'],
        (file) => file,
      )) {
        expect(
          await supervisor.bytes(
            '/inspections/$inspection/files/${file['id']}',
          ),
          file['kind'] == 'photo' ? photo : drawing,
        );
      }
    }
    final first = await supervisor.get('/inspections/${sent.first}', body);
    final answers = listOf(body(first['document'])['answers'], (item) => item);
    expect(answers, hasLength(3));
    expect(answers[0]['note'], 'Observação 0');
    expect(answers[2]['value'], 'Nº 0 🔧 "x"\nline');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
