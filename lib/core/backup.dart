/// One encrypted file. Without the password nobody can read it, us included.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

const _magic = [0x53, 0x4d, 0x42, 0x31]; // SMB1
const _rounds = 210000;
const minPassword = 8;

class WrongPassword implements Exception {}

Future<SecretKey> _key(String password, List<int> salt) =>
    Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: _rounds, bits: 256).deriveKeyFromPassword(password: password, nonce: salt);

Future<Uint8List> encryptBackup(Map<String, Object?> data, String password) => Isolate.run(() async {
      final salt = SecretKeyData.random(length: 16).bytes;
      final box = await AesGcm.with256bits().encrypt(gzip.encode(utf8.encode(jsonEncode(data))), secretKey: await _key(password, salt), aad: _magic);
      return Uint8List.fromList([..._magic, ...salt, ...box.concatenation()]);
    });

Future<Map<String, Object?>> decryptBackup(Uint8List file, String password) => Isolate.run(() async {
      if (file.length < 48 || !List.generate(4, (i) => file[i] == _magic[i]).every((x) => x)) {
        throw const FormatException('not a SantimMap backup');
      }
      final box = SecretBox.fromConcatenation(file.sublist(20), nonceLength: 12, macLength: 16);
      try {
        final clear = await AesGcm.with256bits().decrypt(box, secretKey: await _key(password, file.sublist(4, 20)), aad: _magic);
        return jsonDecode(utf8.decode(gzip.decode(clear))) as Map<String, Object?>;
      } on SecretBoxAuthenticationError {
        throw WrongPassword();
      }
    });
