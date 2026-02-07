import 'package:shared_preferences/shared_preferences.dart';

class OnboardingStore {
  OnboardingStore._();
  static final instance = OnboardingStore._();

  static String _key(String stepKey, String role) =>
      "onboarding_done_v1::$role::$stepKey";

  Future<bool> isDone({required String stepKey, required String role}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key(stepKey, role)) ?? false;
  }

  Future<void> markDone({required String stepKey, required String role}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key(stepKey, role), true);
  }

  Future<Map<String, bool>> getDoneMap({required String role}) async {
    final prefs = await SharedPreferences.getInstance();
    final out = <String, bool>{};

    for (final k in prefs.getKeys()) {
      if (!k.startsWith("onboarding_done_v1::$role::")) continue;
      final stepKey = k.split("onboarding_done_v1::$role::").last;
      out[stepKey] = prefs.getBool(k) ?? false;
    }

    return out;
  }

  Future<void> reset({required String stepKey, required String role}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(stepKey, role));
  }
}
