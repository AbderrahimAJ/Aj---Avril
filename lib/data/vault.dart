import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/foundation.dart';
import 'store.dart';

Uint8List _pbkdf2(String pass, Uint8List salt, int iters) {
  final h = Hmac(sha256, utf8.encode(pass));
  final block = Uint8List(salt.length + 4)..setRange(0, salt.length, salt);
  block[salt.length + 3] = 1;
  var u = Uint8List.fromList(h.convert(block).bytes);
  final t = Uint8List.fromList(u);
  for (var i = 1; i < iters; i++) {
    u = Uint8List.fromList(h.convert(u).bytes);
    for (var j = 0; j < 32; j++) {
      t[j] ^= u[j];
    }
  }
  return t;
}

Future<Uint8List> _derive(String pass, Uint8List salt) => Isolate.run(() => _pbkdf2(pass, salt, 60000));

/// Encrypted private store for "Our Little Secret".
/// Text data and attached audio are encrypted with AES-256-CBC. The key is derived from the
/// passcode with PBKDF2-HMAC-SHA256 (60,000 rounds). There is no integrity tag (CBC without MAC)
/// and no passcode recovery: forget it and the data is gone.
class Vault extends ChangeNotifier {
  Vault._();
  static final Vault I = Vault._();

  Directory get _dir => Directory('${Store.I.dir.path}/secret');
  File get _meta => File('${_dir.path}/meta.json');
  File get _blob => File('${_dir.path}/vault.bin');
  Uint8List? _key;
  Map<String, dynamic> data = {};
  final List<String> _temps = [];

  bool get exists => _meta.existsSync();
  bool get unlocked => _key != null;

  Uint8List _rand(int n) {
    final r = Random.secure();
    return Uint8List.fromList(List.generate(n, (_) => r.nextInt(256)));
  }

  Uint8List _enc(Uint8List plain, Uint8List key) {
    final iv = _rand(16);
    final e = enc.Encrypter(enc.AES(enc.Key(key), mode: enc.AESMode.cbc));
    final c = e.encryptBytes(plain, iv: enc.IV(iv)).bytes;
    return Uint8List.fromList([...iv, ...c]);
  }

  Uint8List _dec(Uint8List blob, Uint8List key) {
    final e = enc.Encrypter(enc.AES(enc.Key(key), mode: enc.AESMode.cbc));
    final out = e.decryptBytes(enc.Encrypted(Uint8List.fromList(blob.sublist(16))), iv: enc.IV(Uint8List.fromList(blob.sublist(0, 16))));
    return Uint8List.fromList(out);
  }

  String _check(Uint8List key) => base64Encode(sha256.convert([...key, ...utf8.encode('mw-check')]).bytes);

  Map<String, dynamic> _empty() => {
        'profile': {'me': '', 'partner': '', 'theme': 0, 'bg': 0, 'msg': ''},
        'letters': <dynamic>[],
        'messages': <dynamic>[],
        'memories': <dynamic>[],
        'notes': <dynamic>[],
      };

  Future<void> create(String pass) async {
    _dir.createSync(recursive: true);
    Directory('${_dir.path}/audio').createSync(recursive: true);
    final salt = _rand(16);
    final key = await _derive(pass, salt);
    _meta.writeAsStringSync(jsonEncode({'salt': base64Encode(salt), 'check': _check(key)}));
    _key = key;
    data = _empty();
    await persist();
    notifyListeners();
  }

  Future<bool> unlock(String pass) async {
    try {
      final m = jsonDecode(_meta.readAsStringSync()) as Map<String, dynamic>;
      final key = await _derive(pass, base64Decode(m['salt'] as String));
      if (_check(key) != m['check']) return false;
      final plain = _dec(_blob.readAsBytesSync(), key);
      data = jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
      _key = key;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> persist() async {
    final k = _key;
    if (k == null) return;
    _blob.writeAsBytesSync(_enc(Uint8List.fromList(utf8.encode(jsonEncode(data))), k));
  }

  Map<String, dynamic> get profile => data['profile'] as Map<String, dynamic>;
  List<dynamic> list(String name) => data[name] as List<dynamic>;

  /// Encrypts a copy of an audio file into the vault; returns the stored id.
  String addAudio(String srcPath) {
    final id = Store.I.newId();
    Directory('${_dir.path}/audio').createSync(recursive: true);
    File('${_dir.path}/audio/$id.bin').writeAsBytesSync(_enc(File(srcPath).readAsBytesSync(), _key!));
    return id;
  }

  /// Decrypts an attachment to a temporary file (deleted when the vault locks).
  String audioPath(String id) {
    final plain = _dec(File('${_dir.path}/audio/$id.bin').readAsBytesSync(), _key!);
    final p = '${Store.I.dir.path}/tmp_$id.wav';
    File(p).writeAsBytesSync(plain);
    if (!_temps.contains(p)) _temps.add(p);
    return p;
  }

  void deleteAudio(String id) {
    try {
      File('${_dir.path}/audio/$id.bin').deleteSync();
    } catch (_) {}
  }

  void lock() {
    for (final t in _temps) {
      try {
        File(t).deleteSync();
      } catch (_) {}
    }
    _temps.clear();
    _key = null;
    data = {};
    notifyListeners();
  }

  void eraseAll() {
    lock();
    try {
      _dir.deleteSync(recursive: true);
    } catch (_) {}
    notifyListeners();
  }
}
