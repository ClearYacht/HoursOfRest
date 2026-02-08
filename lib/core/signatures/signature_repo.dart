import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../current_user.dart';

class SignatureRepo extends ChangeNotifier {
  SignatureRepo._();
  static final SignatureRepo instance = SignatureRepo._();

  static const _kSigPathPrefix = "signature.path."; // + userKey
  static const _kTypedNamePrefix = "signature.typedName."; // + userKey

  String? _path;
  String? get path => _path;
  String? _typedName;
  String? get typedName => _typedName;

  bool get hasSignature =>
      _path != null && _path!.trim().isNotEmpty && File(_path!).existsSync();

  String _userKey() {
    final u = CurrentUser.instance;
    // Device-only, per-user separation based on current fields.
    final role = u.normalizedRole;
    final name = u.displayName.trim().isEmpty
        ? "Unnamed"
        : u.displayName.trim();
    return "${role}_$name".replaceAll(" ", "_");
  }

  Future<Directory> _sigDir() async {
    final dir = await getApplicationDocumentsDirectory();
    final sig = Directory("${dir.path}/signatures");
    if (!sig.existsSync()) sig.createSync(recursive: true);
    return sig;
  }

  String _randSuffix() {
    final r = Random();
    return "${DateTime.now().millisecondsSinceEpoch}_${r.nextInt(1 << 32)}";
  }

  Future<void> loadForCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();

    final userKey = _userKey();
    _path = prefs.getString("$_kSigPathPrefix$userKey");
    _typedName = prefs.getString("$_kTypedNamePrefix$userKey");

    notifyListeners();
  }

  Future<void> setTypedNameForCurrentUser(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final key = "$_kTypedNamePrefix${_userKey()}";

    final v = name.trim();
    _typedName = v.isEmpty ? null : v;

    if (_typedName == null) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, _typedName!);
    }

    notifyListeners();
  }

  Future<void> setSignatureFromPickedFile(String pickedPath) async {
    final prefs = await SharedPreferences.getInstance();
    final key = "$_kSigPathPrefix${_userKey()}";

    final src = File(pickedPath);
    if (!src.existsSync()) throw Exception("File not found");

    final ext = pickedPath.split(".").last.toLowerCase();
    final dir = await _sigDir();
    final destPath = "${dir.path}/sig_${_userKey()}_${_randSuffix()}.$ext";

    // Copy into app storage (iOS picker paths can be temporary)
    final copied = await src.copy(destPath);

    Future<void> setTypedNameForCurrentUser(String? name) async {
      final prefs = await SharedPreferences.getInstance();
      final key = "$_kTypedNamePrefix${_userKey()}";

      final cleaned = (name ?? "").trim();

      if (cleaned.isEmpty) {
        _typedName = null;
        await prefs.remove(key);
      } else {
        _typedName = cleaned;
        await prefs.setString(key, cleaned);
      }

      notifyListeners();
    }

    // Delete old file (avoid junk buildup)
    await _deleteIfExists(_path);

    _path = copied.path;
    await prefs.setString(key, _path!);
    notifyListeners();
  }

  Future<void> setSignatureFromPngBytes(Uint8List pngBytes) async {
    if (pngBytes.isEmpty) throw Exception("Signature image is empty");

    final prefs = await SharedPreferences.getInstance();
    final key = "$_kSigPathPrefix${_userKey()}";

    final dir = await _sigDir();
    final destPath = "${dir.path}/sig_${_userKey()}_${_randSuffix()}.png";

    final out = File(destPath);
    await out.writeAsBytes(pngBytes, flush: true);

    // Delete old file (avoid junk buildup)
    await _deleteIfExists(_path);

    _path = out.path;
    await prefs.setString(key, _path!);
    notifyListeners();
  }

  Future<void> clearForCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userKey = _userKey();

    await _deleteIfExists(_path);

    _path = null;
    _typedName = null;

    await prefs.remove("$_kSigPathPrefix$userKey");
    await prefs.remove("$_kTypedNamePrefix$userKey");

    notifyListeners();
  }

  Future<void> _deleteIfExists(String? path) async {
    final p = (path ?? "").trim();
    if (p.isEmpty) return;
    try {
      final f = File(p);
      if (f.existsSync()) await f.delete();
    } catch (_) {
      // ignore
    }
  }
}
