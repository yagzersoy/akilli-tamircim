import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'services/user_service.dart';

/// Freemium iş mantığı konfigürasyonu.
/// Hangi parçaların ücretsiz, hangilerinin PRO olduğunu tanımlar.
class FreemiumConfig {
  // PRO durumu — SharedPreferences ile senkronize
  static bool _isProUser = false;

  /// PRO durumunu döndürür
  static bool get isProUser => _isProUser;

  /// Uygulama başlangıcında SharedPreferences ve Firestore'dan PRO durumunu yükler.
  ///
  /// ⚠️ GÜVENLİK: Yerel önbellek (SharedPreferences) kolayca manipüle edilebilir.
  /// Bu yüzden giriş yapan kullanıcılar için Firestore'dan doğrulama ZORUNLUDUR.
  /// Yerel cache sadece ilk açılış hızı için kullanılır, Firestore yanıtı gelince
  /// üzerine yazılır.
  static Future<void> loadProStatus() async {
    final prefs = await SharedPreferences.getInstance();
    
    // 1. Önce yerel önbellekten oku (hızlı başlangıç için — GEÇİCİ DEĞER)
    _isProUser = prefs.getBool('is_vip') ?? false;

    // 2. Kullanıcı giriş yapmışsa Firestore'dan GERÇEK durumu çek (SUNUCU DOĞRULAMA)
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final isPremium = await UserService().checkPremiumStatus(user.uid);
        // Sunucu değeri her zaman önceliklidir — yerel cache'i güncelle
        _isProUser = isPremium;
        await prefs.setBool('is_vip', isPremium);
      } else {
        // Giriş yapılmamışsa PRO olamaz — local bypass'ı engelle
        _isProUser = false;
        await prefs.setBool('is_vip', false);
      }
    } catch (e) {
      debugPrint('[FreemiumConfig] Firestore senkronizasyon hatası: $e');
      // Hata durumunda yerel cache değeri korunur (çevrimdışı senaryo)
    }
  }

  /// PRO durumunu günceller ve kaydeder (Satın alımdan sonra çağrılır)
  static Future<void> setProStatus(bool value) async {
    _isProUser = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_vip', value);

    // Firestore'u güncelle
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await UserService().updateSubscriptionStatus(user.uid, value);
      }
    } catch (e) {
      debugPrint('[FreemiumConfig] Firestore güncelleme hatası: $e');
    }
  }

  /// Açılış banner metni
  static const String freemiumBannerText =
      'Ücretsiz sürümde sadece patlak lastik, su kaçağı gibi basit arıza '
      'taramaları yapılmaktadır. Detaylı motor ve parça taramaları için '
      'PRO versiyona geçin.';

  /// Ücretsiz erişilebilir parça etiketleri (İngilizce ML Kit + Türkçe çeviri)
  static const Set<String> _freeLabelsRaw = {
    // ML Kit İngilizce etiketleri
    'Tire',
    'Wheel',
    'Bicycle',
    'Motorcycle',
    'Bottle',
    // Türkçe çeviriler
    'Lastik',
    'Patlak Lastik',
    'Jant/Tekerlek',
    'Tekerlek',
    'Bisiklet',
    'Motosiklet',
    'Şişe/Kap',
    'Su Kaçağı',
    // AI tarafından atanabilecek basit etiketler
    'Far',
    'Silecek',
    'Cam Suyu',
    'Ayna',
    'Plaka Lambası',
  };

  /// PRO gereken parça etiketleri (referans kataloğu — gelecekte kullanılacak)
  // ignore: unused_field
  static const Set<String> _proLabelsRaw = {
    // ML Kit İngilizce
    'Car',
    'Vehicle',
    'Truck',
    'Bus',
    // AI tarafından tanımlanan karmaşık parçalar
    'Motor Bloğu',
    'Motor',
    'Akü',
    'Batarya',
    'Alternatör',
    'Radyatör',
    'Turbo',
    'Enjektör',
    'Buji',
    'Katalitik Konvertör',
    'Egzoz',
    'Direksiyon Pompası',
    'Direksiyon',
    'Şanzıman',
    'Vites Kutusu',
    'Debriyaj',
    'Fren Kaliperi',
    'Fren Diski',
    'Fren Balatası',
    'Süspansiyon',
    'Amortisör',
    'Rot Başı',
    'Kaporta',
    'Tampon',
    'Devirdaim',
    'Triger Seti',
    'Yağ Filtresi',
    'Hava Filtresi',
    'Yakıt Pompası',
    'Araç',
    'Kamyon',
    'Otobüs',
    // Motosiklet PRO
    'Statör',
    'Karbüratör',
    'Zincir',
    'Dişli Seti',
  };

  /// Verilen etiketin ücretsiz olup olmadığını kontrol eder.
  /// PRO kullanıcılar için her şey açıktır.
  static bool isFreeLabel(String label) {
    if (_isProUser) return true;

    final normalized = label.trim();

    // Açıkça ücretsiz listesinde mi?
    for (final free in _freeLabelsRaw) {
      if (normalized.toLowerCase() == free.toLowerCase()) return true;
    }

    return false;
  }

  /// Verilen etiketin PRO gerektirip gerektirmediğini kontrol eder.
  static bool isProLabel(String label) {
    if (_isProUser) return false; // PRO kullanıcı için kilit yok

    // Ücretsiz değilse PRO'dur
    return !isFreeLabel(label);
  }
}
