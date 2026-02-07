import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math';
import 'package:path_provider/path_provider.dart';

class BoatArtworkRepo extends ChangeNotifier {
  BoatArtworkRepo._();
  static final BoatArtworkRepo instance = BoatArtworkRepo._();

  static const _kLogoPath = "boat_artwork.logo_path";
  static const _kNameArtworkPath = "boat_artwork.name_artwork_path";

  Future<Directory> _artworkDir() async {
    final dir = await getApplicationDocumentsDirectory();
    final artwork = Directory("${dir.path}/boat_artwork");
    if (!artwork.existsSync()) {
      artwork.createSync(recursive: true);
    }
    return artwork;
  }

  String _randSuffix() {
    final r = Random();
    return "${DateTime.now().millisecondsSinceEpoch}_${r.nextInt(1 << 32)}";
  }

  Future<String> _copyIntoAppDir(
    String sourcePath, {
    required String prefix,
  }) async {
    final src = File(sourcePath);
    if (!src.existsSync()) throw Exception("File not found");

    final ext = sourcePath.split(".").last.toLowerCase();
    final dir = await _artworkDir();
    final destPath = "${dir.path}/${prefix}_${_randSuffix()}.$ext";

    final copied = await src.copy(destPath);
    return copied.path;
  }

  Future<void> _deleteIfExists(String? path) async {
    final p = (path ?? "").trim();
    if (p.isEmpty) return;
    try {
      final f = File(p);
      if (f.existsSync()) {
        await f.delete();
      }
    } catch (_) {
      // ignore
    }
  }

  String? _logoPath;
  String? _nameArtworkPath;

  String? get logoPath => _logoPath;
  String? get nameArtworkPath => _nameArtworkPath;

  bool get hasLogo =>
      _logoPath != null &&
      _logoPath!.trim().isNotEmpty &&
      File(_logoPath!).existsSync();

  bool get hasNameArtwork =>
      _nameArtworkPath != null &&
      _nameArtworkPath!.trim().isNotEmpty &&
      File(_nameArtworkPath!).existsSync();

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _logoPath = prefs.getString(_kLogoPath);
    _nameArtworkPath = prefs.getString(_kNameArtworkPath);
    notifyListeners();
  }

  Future<void> setLogoPath(String? path) async {
    final prefs = await SharedPreferences.getInstance();
    final p = (path ?? "").trim();

    if (p.isEmpty) {
      await _deleteIfExists(_logoPath);
      _logoPath = null;
      await prefs.remove(_kLogoPath);
      notifyListeners();
      return;
    }

    // Copy into app storage so it persists (iOS file picker paths can be temporary)
    final copiedPath = await _copyIntoAppDir(p, prefix: "logo");

    // Delete old one (avoid junk buildup)
    await _deleteIfExists(_logoPath);

    _logoPath = copiedPath;
    await prefs.setString(_kLogoPath, copiedPath);
    notifyListeners();
  }

  Future<void> setNameArtworkPath(String? path) async {
    final prefs = await SharedPreferences.getInstance();
    final p = (path ?? "").trim();

    if (p.isEmpty) {
      await _deleteIfExists(_nameArtworkPath);
      _nameArtworkPath = null;
      await prefs.remove(_kNameArtworkPath);
      notifyListeners();
      return;
    }

    final copiedPath = await _copyIntoAppDir(p, prefix: "name");

    await _deleteIfExists(_nameArtworkPath);

    _nameArtworkPath = copiedPath;
    await prefs.setString(_kNameArtworkPath, copiedPath);
    notifyListeners();
  }

  Future<void> clearAll() async {
    await setLogoPath(null);
    await setNameArtworkPath(null);
  }
}
