/// One encrypted file. Without the password nobody can read it, us included.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

const _old = [0x53, 0x4d, 0x42, 0x31]; // SMB1, up to 1.2.0: always 210,000 rounds.
const _magic = [0x53, 0x4d, 0x42, 0x32]; // SMB2: the rounds are in the file.
const _oldRounds = 210000, _rounds = 600000;
const minPassword = 8;

class WrongPassword implements Exception {}

Future<SecretKey> _key(String password, List<int> salt, int rounds) =>
    Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: rounds, bits: 256).deriveKeyFromPassword(password: password, nonce: salt);

// SMB2: name (4), rounds (4), salt (16), then nonce, text and check value. The
// name and the rounds are covered by the check value.
Future<Uint8List> encryptBackup(Map<String, Object?> data, String password) => Isolate.run(() async {
  final salt = SecretKeyData.random(length: 16).bytes;
  final head = [..._magic, ...(ByteData(4)..setUint32(0, _rounds)).buffer.asUint8List()];
  final box = await AesGcm.with256bits().encrypt(gzip.encode(utf8.encode(jsonEncode(data))), secretKey: await _key(password, salt, _rounds), aad: head);
  return Uint8List.fromList([...head, ...salt, ...box.concatenation()]);
});

Future<Map<String, Object?>> decryptBackup(Uint8List file, String password) => Isolate.run(() async {
  bool named(List<int> n) => file.length >= 52 && [0, 1, 2, 3].every((i) => file[i] == n[i]);
  final old = named(_old);
  if (!old && !named(_magic)) throw const FormatException('not a SantimMap backup');
  final head = old ? 4 : 8, rounds = old ? _oldRounds : ByteData.sublistView(file).getUint32(4);
  // A damaged number must not keep the phone busy for hours.
  if (rounds < _oldRounds || rounds > 5000000) throw const FormatException('not a SantimMap backup');
  final box = SecretBox.fromConcatenation(file.sublist(head + 16), nonceLength: 12, macLength: 16);
  try {
    final key = await _key(password, file.sublist(head, head + 16), rounds);
    final clear = await AesGcm.with256bits().decrypt(box, secretKey: key, aad: file.sublist(0, head));
    return jsonDecode(utf8.decode(gzip.decode(clear))) as Map<String, Object?>;
  } on SecretBoxAuthenticationError {
    throw WrongPassword();
  }
});
