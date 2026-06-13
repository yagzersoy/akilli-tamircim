import 'package:shared_preferences/shared_preferences.dart';

/// Onboarding (ilk giriş) durumu yöneticisi.
/// Kullanıcının ilk kez mi açtığını takip eder.
class OnboardingController {
  static const String _key = 'onboarding_completed';

  /// Onboarding tamamlanmış mı?
  static Future<bool> isOnboardingCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key) ?? false;
  }

  /// Onboarding'i tamamlandı olarak işaretle
  static Future<void> completeOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
  }

  /// Onboarding'i sıfırla (ayarlardan tekrar gösterilebilir)
  static Future<void> resetOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, false);
  }
}
