import 'package:flutter/material.dart';

import '../../core/current_user.dart';

import '../../modules/hours_of_rest/hours_of_rest_template_repo.dart';
import '../../modules/crew_watch_planner/watch_planner_template_repo.dart';
import '../../core/boat_artwork/boat_artwork_repo.dart';
import '../../core/boat_artwork/boat_artwork_screen.dart';

class DocumentTemplatesScreen extends StatefulWidget {
  const DocumentTemplatesScreen({super.key});

  @override
  State<DocumentTemplatesScreen> createState() =>
      _DocumentTemplatesScreenState();
}

class _DocumentTemplatesScreenState extends State<DocumentTemplatesScreen> {
  @override
  void initState() {
    super.initState();
    // Safe to call multiple times; it just loads prefs and notifies.
    BoatArtworkRepo.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Assets")),
      body: AnimatedBuilder(
        animation: BoatArtworkRepo.instance,
        builder: (context, _) {
          final user = CurrentUser.instance;
          final canEditBoatArtwork = user.isCaptain || user.isFirstOfficer;

          final horPath =
              HoursOfRestTemplateRepo.instance.templatePngPath ?? "";
          final watchPlannerPath =
              WatchPlannerTemplateRepo.instance.templatePngPath ?? "";

          final boatLogoPath = BoatArtworkRepo.instance.logoPath ?? "";
          final boatNamePath = BoatArtworkRepo.instance.nameArtworkPath ?? "";
          final boatSubtitle = (boatLogoPath.isEmpty && boatNamePath.isEmpty)
              ? "Not set"
              : "Logo: ${boatLogoPath.isEmpty ? "Not set" : boatLogoPath}\n"
                    "Name: ${boatNamePath.isEmpty ? "Not set" : boatNamePath}";

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _TemplateTile(
                title: "Hours of Rest document",
                subtitle: horPath.isEmpty ? "Not set" : horPath,
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Template upload UI will be wired next."),
                    ),
                  );
                },
              ),
              _TemplateTile(
                title: "Boat Artwork",
                subtitle: boatSubtitle,
                onTap: () async {
                  if (!canEditBoatArtwork) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          "Only Captain / First Officer can edit Boat Artwork.",
                        ),
                      ),
                    );
                    return;
                  }

                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const BoatArtworkScreen(),
                    ),
                  );
                },
              ),
              _TemplateTile(
                title: "Watch Planner (Off-charter) document",
                subtitle: watchPlannerPath.isEmpty
                    ? "Not set"
                    : watchPlannerPath,
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Template upload UI will be wired next."),
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TemplateTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _TemplateTile({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.description_outlined),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle, maxLines: 4, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
