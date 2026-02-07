import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'hours_of_rest_template_repo.dart';

class HoursOfRestTemplateScreen extends StatelessWidget {
  const HoursOfRestTemplateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: HoursOfRestTemplateRepo.instance,
      builder: (_, __) {
        final path = HoursOfRestTemplateRepo.instance.templatePngPath;

        return Scaffold(
          appBar: AppBar(title: const Text("HoR Template")),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ListTile(
                title: const Text("Current template"),
                subtitle: Text(path ?? "None uploaded"),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                icon: const Icon(Icons.upload_file),
                label: const Text("Upload template (PNG)"),
                onPressed: () async {
                  final res = await FilePicker.platform.pickFiles(
                    type: FileType.custom,
                    allowedExtensions: const ["png"],
                  );
                  final picked = res?.files.single;
                  if (picked?.path == null) return;

                  final docs = await getApplicationDocumentsDirectory();
                  final dest = p.join(
                    docs.path,
                    "hor_template_${DateTime.now().millisecondsSinceEpoch}.png",
                  );

                  await File(picked!.path!).copy(dest);
                  await HoursOfRestTemplateRepo.instance.setTemplatePngPath(
                    dest,
                  );

                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Template uploaded.")),
                  );
                },
              ),
              const SizedBox(height: 12),
              const Text(
                "Note: For now the template must be a PNG export of your official form (logo included). "
                "Next step will add precise field placement and the daily table rendering.",
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        );
      },
    );
  }
}
