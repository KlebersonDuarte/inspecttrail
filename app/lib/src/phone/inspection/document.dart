import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../../item_kind.dart';
import '../../typed_text.dart';
import '../store/inspection_store.dart';
import '../store/phone_database.dart';
import 'rules.dart';

const _formatVersion = 3;

/// The bytes that the phone seals and the server keeps. They are written once,
/// when the inspection is finished, because every attempt sends the same ones.
Uint8List writeDocument(WorkItem work, Uint8List deviceKey) {
  final inspection = work.inspection!;
  return utf8.encode(
    jsonEncode({
      'formatVersion': _formatVersion,
      'inspectionId': inspection.id,
      'assignmentId': inspection.assignmentId,
      'correctionOf': inspection.correctionOf,
      'equipment': {
        'id': work.equipment.id,
        'code': work.equipment.code,
        'name': work.equipment.name,
        'site': {'id': work.site.id, 'name': work.site.name},
      },
      'checklist': {
        'versionId': work.version!.id,
        'number': work.version!.number,
      },
      'technicianId': inspection.technicianId,
      'deviceKeySha256': fingerprint(deviceKey),
      'startedAt': _moment(inspection.startedAt),
      'finishedAt': _moment(inspection.finishedAt!),
      'result': inspection.result!.name,
      'answers': [
        for (final item in work.items)
          if (work.answers[item.id] case final answer?)
            if (judge(item, answer) case final outcome
                when outcome != Outcome.unanswered)
              {
                'itemId': item.id,
                'prompt': item.prompt,
                'value': outcome == Outcome.notApplicable
                    ? null
                    : _value(item, answer),
                'notApplicable': outcome == Outcome.notApplicable,
                'note': readable(answer.note).trim(),
                'failed': outcome == Outcome.failed,
              },
      ],
      'siteSignature': switch (work.signature) {
        null => null,
        final signature => {
          'name': inspection.signerName,
          'fileId': signature.id,
        },
      },
      'siteSignatureAbsence': work.signature == null
          ? inspection.signatureAbsence
          : null,
      'files': [
        for (final file in work.files)
          {
            'id': file.id,
            'itemId': file.itemId,
            'kind': switch (file.kind) {
              FileKind.photo => 'photo',
              FileKind.siteSignature => 'site_signature',
            },
            'type': switch (file.kind) {
              FileKind.photo => 'image/jpeg',
              FileKind.siteSignature => 'image/png',
            },
            'size': file.size,
            'sha256': file.sha256,
          },
      ],
    }),
  );
}

String fingerprint(List<int> bytes) => sha256.convert(bytes).toString();

String _value(ChecklistItem item, Answer answer) => switch (item.kind) {
  ItemKind.passFail => answer.value,
  ItemKind.number => answer.value.trim().replaceAll(',', '.'),
  ItemKind.text => readable(answer.value).trim(),
};

/// Whole seconds, which is what the phone keeps.
String _moment(DateTime moment) => DateTime.fromMillisecondsSinceEpoch(
  moment.millisecondsSinceEpoch ~/ 1000 * 1000,
  isUtc: true,
).toIso8601String();
