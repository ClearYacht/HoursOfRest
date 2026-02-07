import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class WatchPlannerTemplateRepo extends ChangeNotifier {
  WatchPlannerTemplateRepo._();
  static final instance = WatchPlannerTemplateRepo._();

  String? _templatePngPath;
  String? get templatePngPath => _templatePngPath;

  Future<void> load() async {
    final f = await _file();
    if (!await f.exists()) return;

    final map = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    _templatePngPath = map["templatePngPath"] as String?;
    notifyListeners();
  }

  Future<void> setTemplatePngPath(String path) async {
    _templatePngPath = path;
    final f = await _file();
    await f.writeAsString(jsonEncode({"templatePngPath": path}));
    notifyListeners();
  }

  Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File("${dir.path}/watch_planner_template.json");
  }
}
