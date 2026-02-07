import 'package:flutter/material.dart';
import '../../core/current_user.dart';
import '../../core/certificates_settings_store.dart';

class CaptainCertificatesSettingsScreen extends StatefulWidget {
  const CaptainCertificatesSettingsScreen({super.key});

  @override
  State<CaptainCertificatesSettingsScreen> createState() =>
      _CaptainCertificatesSettingsScreenState();
}

class _CaptainCertificatesSettingsScreenState
    extends State<CaptainCertificatesSettingsScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await CertificatesSettingsStore.instance.loadOnce();
    if (!mounted) return;
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    if (!user.isCaptain) {
      return Scaffold(
        appBar: AppBar(title: const Text("Certificates settings")),
        body: const Center(
          child: Text("Only the Captain can view this screen."),
        ),
      );
    }

    final store = CertificatesSettingsStore.instance;

    return Scaffold(
      appBar: AppBar(title: const Text("Certificates settings")),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: SwitchListTile(
                    value: store.allowFoApprove,
                    onChanged: (v) async {
                      await store.setAllowFoApprove(v);
                      if (!mounted) return;

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            v
                                ? "First Officer approval ENABLED."
                                : "First Officer approval DISABLED.",
                          ),
                        ),
                      );

                      setState(() {});
                    },
                    title: const Text(
                      "Allow First Officer to approve certificates",
                    ),
                    subtitle: const Text(
                      "If enabled, the First Officer can approve certificates.\n"
                      "Approved certificates will show whether Captain or First Officer approved.",
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
