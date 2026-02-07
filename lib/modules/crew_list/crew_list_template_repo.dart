import 'package:flutter/foundation.dart';

class CrewListTemplateRepo extends ChangeNotifier {
  CrewListTemplateRepo._();
  static final CrewListTemplateRepo instance = CrewListTemplateRepo._();

  /// Path to the Crew List template file (png/pdf later).
  String? templatePath;

  void setTemplatePath(String? path) {
    templatePath = (path == null || path.trim().isEmpty) ? null : path.trim();
    notifyListeners();
  }
}
