import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../core/db/store.dart';
import '../prescriptions/images.dart';

/// File layout: "DWK1", 16-byte salt, then nonce + ciphertext + tag (AES-256-GCM).
const _magic = [0x44, 0x57, 0x4B, 0x31];
final _aes = AesGcm.with256bits();

// Key derivation is deliberately slow, so it runs off the UI thread.
Future<SecretKey> _key(String password, List<int> salt) async => SecretKey(await Isolate.run(() async {
      final key = await Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 150000, bits: 256)
          .deriveKeyFromPassword(password: password, nonce: salt);
      return key.extractBytes();
    }));

Future<Uint8List> createBackup(Store store, String dataDir, String password) async {
  final tables = store.dump();
  final images = <String, String>{};
  for (final p in tables['prescriptions']!) {
    final name = p['image'] as String?;
    if (name != null && imageFile(dataDir, name).existsSync()) {
      images[name] = base64Encode(imageFile(dataDir, name).readAsBytesSync());
    }
  }
  final plain = utf8.encode(jsonEncode({'format': 1, 'tables': tables, 'images': images}));
  final random = Random.secure();
  final salt = List<int>.generate(16, (_) => random.nextInt(256));
  final box = await _aes.encrypt(plain, secretKey: await _key(password, salt));
  return Uint8List.fromList([..._magic, ...salt, ...box.concatenation()]);
}

/// Throws on a wrong password or a damaged file, before anything is changed.
Future<void> restoreBackup(Store store, String dataDir, String password, Uint8List bytes) async {
  if (bytes.length < 48 || String.fromCharCodes(bytes.take(4)) != 'DWK1') {
    throw const FormatException('not a DAWAAK backup');
  }
  final box = SecretBox.fromConcatenation(bytes.sublist(20), nonceLength: 12, macLength: 16);
  final plain = await _aes.decrypt(box, secretKey: await _key(password, bytes.sublist(4, 20)));
  final data = jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
  if (data['format'] != 1) throw const FormatException('unsupported backup version');
  for (final e in (data['images'] as Map<String, dynamic>).entries) {
    imageFile(dataDir, e.key).writeAsBytesSync(base64Decode(e.value as String));
  }
  store.restore(data['tables'] as Map<String, dynamic>);
}
