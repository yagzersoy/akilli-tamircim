import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'mock_obd_service.dart';

/// Demo (Simülasyon) modu yöneticisi.
/// App Store / Google Play inceleme ekiplerinin fiziksel OBD2 cihazı olmadan
/// uygulamayı test edebilmesi için kullanılır.
class DemoModeManager {
  static final DemoModeManager _instance = DemoModeManager._internal();
  factory DemoModeManager() => _instance;
  DemoModeManager._internal();

  bool _isDemoMode = false;
  final MockObdService _mockService = MockObdService();

  /// Demo modu aktif mi?
  bool get isDemoMode => _isDemoMode;

  /// Mock servis referansı
  MockObdService get mockService => _mockService;

  /// Demo modunu aktifleştir
  Future<void> enableDemoMode() async {
    _isDemoMode = true;
    await _mockService.startMockSession();
    
    // Kalıcı olarak kaydet (geliştirme kolaylığı)
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('demo_mode', true);

    debugPrint('[DemoMode] Demo modu ETKİNLEŞTİRİLDİ');
  }

  /// Demo modunu kapat
  Future<void> disableDemoMode() async {
    _isDemoMode = false;
    await _mockService.stopMockSession();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('demo_mode', false);

    debugPrint('[DemoMode] Demo modu DEVRE DIŞI');
  }

  /// Uygulama başlangıcında demo durumunu yükle
  Future<void> loadDemoStatus() async {
    final prefs = await SharedPreferences.getInstance();
    _isDemoMode = prefs.getBool('demo_mode') ?? false;

    if (_isDemoMode) {
      await _mockService.startMockSession();
      debugPrint('[DemoMode] Kaydedilmiş demo modu yeniden başlatıldı');
    }
  }

  /// Kaynakları temizle
  void dispose() {
    _mockService.dispose();
  }
}
