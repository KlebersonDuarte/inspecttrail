import 'dart:convert';
import 'dart:typed_data';

import '../../json.dart';
import '../inspection/document.dart';

/// The signed answer of the server when it has the whole inspection.
class ServerReceipt {
  const ServerReceipt({
    required this.sequence,
    required this.content,
    required this.signature,
    required this.keyId,
  });

  factory ServerReceipt.fromJson(Json json) => ServerReceipt(
    sequence: json['sequence']! as int,
    content: base64Decode(json['content']! as String),
    signature: base64Decode(json['signature']! as String),
    keyId: json['keyId']! as String,
  );

  final int sequence;
  final Uint8List content;
  final Uint8List signature;
  final String keyId;

  bool isFor(String inspectionId, Uint8List document) {
    try {
      return switch (jsonDecode(utf8.decode(content))) {
        {
          'inspectionId': final String inspection,
          'documentSha256': final String sha256,
        } =>
          inspection == inspectionId && sha256 == fingerprint(document),
        _ => false,
      };
    } on FormatException {
      return false;
    }
  }
}
