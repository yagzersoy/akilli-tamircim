import 'package:flutter/material.dart';

/// Sistem izin diyaloğundan ÖNCE gösterilecek açıklama diyaloğu.
/// Apple ve Google mağaza kurallarına uygun şekilde kullanıcıya
/// iznin neden istendiğini şeffafça açıklar.
class PermissionRationaleDialog {
  /// İzin türüne göre açıklama diyaloğu göster.
  /// Kullanıcı "İzin Ver" derse true, "Şimdi Değil" derse false döner.
  static Future<bool> show({
    required BuildContext context,
    required PermissionType type,
  }) async {
    final config = _getConfig(type);

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF151A26),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // İkon
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: config.color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(config.icon, color: config.color, size: 36),
              ),
              const SizedBox(height: 20),

              // Başlık
              Text(
                config.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),

              // Açıklama
              Text(
                config.description,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 14,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),

              // Güvenlik notu
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.greenAccent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.shield, color: Colors.greenAccent.withValues(alpha: 0.7), size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        config.securityNote,
                        style: TextStyle(
                          color: Colors.greenAccent.withValues(alpha: 0.8),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Butonlar
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: config.color,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text(
                    'İzin Ver',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  'Şimdi Değil',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return result ?? false;
  }

  static _PermissionConfig _getConfig(PermissionType type) {
    switch (type) {
      case PermissionType.camera:
        return _PermissionConfig(
          icon: Icons.camera_alt,
          color: const Color(0xFF00B0FF),
          title: 'Kamera Erişimi',
          description:
              'AR (Artırılmış Gerçeklik) ile motor parçalarını tanımak ve Akıllı Tamirci özelliğini kullanmak için kameranıza erişim gerekiyor.',
          securityNote: 'Kamera verileriniz sadece cihazınızda işlenir, hiçbir yere yüklenmez.',
        );
      case PermissionType.bluetooth:
        return _PermissionConfig(
          icon: Icons.bluetooth,
          color: const Color(0xFF2979FF),
          title: 'Bluetooth Erişimi',
          description:
              'OBD2 tanılama cihazına bağlanmak ve aracınızın motor verilerini (RPM, Hız, Arıza Kodları) okumak için Bluetooth erişimi gerekiyor.',
          securityNote: 'Bluetooth sadece OBD2 cihazıyla iletişim için kullanılır.',
        );
      case PermissionType.microphone:
        return _PermissionConfig(
          icon: Icons.mic,
          color: const Color(0xFF7C4DFF),
          title: 'Mikrofon Erişimi',
          description:
              'Sesli komut vererek AI tamir asistanınızla konuşmak için mikrofon erişimi gerekiyor. "Hey tamirci, motordan ses geliyor" gibi sorular sorabilirsiniz.',
          securityNote: 'Ses kayıtlarınız cihazınızda işlenir ve saklanmaz.',
        );
      case PermissionType.location:
        return _PermissionConfig(
          icon: Icons.location_on,
          color: const Color(0xFFFF6D00),
          title: 'Konum Erişimi',
          description:
              'Bluetooth cihaz taraması yapabilmek için Android sisteminin konum iznine ihtiyacı var. Bu bir Android gereksinimidir — konumunuz hiçbir yere gönderilmez.',
          securityNote: 'Konum verisi sadece Bluetooth taraması için kullanılır, kaydedilmez.',
        );
    }
  }
}

/// İzin türleri
enum PermissionType {
  camera,
  bluetooth,
  microphone,
  location,
}

/// İzin diyaloğu konfigürasyonu
class _PermissionConfig {
  final IconData icon;
  final Color color;
  final String title;
  final String description;
  final String securityNote;

  const _PermissionConfig({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
    required this.securityNote,
  });
}
