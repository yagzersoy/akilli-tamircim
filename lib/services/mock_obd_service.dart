import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';

/// Mağaza inceleme ekipleri ve geliştirme amaçlı sahte OBD2 veri üreteci.
/// Gerçek bir ELM327 cihazı gibi davranarak sahte telemetri verileri üretir.
class MockObdService {
  static final MockObdService _instance = MockObdService._internal();
  factory MockObdService() => _instance;
  MockObdService._internal();

  bool _isConnected = false;
  Timer? _telemetryTimer;
  final Random _random = Random();

  // Sahte canlı değerler
  double _mockRpm = 850;
  double _mockSpeed = 0;
  double _mockCoolantTemp = 78;
  double _mockThrottle = 12;
  double _mockEngineLoad = 22;
  double _mockFuelLevel = 65;

  // Sinüs dalgalı simülasyon parametreleri
  double _simTime = 0;

  // Veri akışı
  StreamController<Uint8List>? _dataStreamController;

  bool get isConnected => _isConnected;
  String get connectedDeviceName => 'Demo OBD2 (Simülasyon)';

  /// Sahte bağlantı başlat
  Future<bool> startMockSession() async {
    // Gerçek bağlantı bekleme simülasyonu
    await Future.delayed(const Duration(milliseconds: 800));
    
    _isConnected = true;
    _dataStreamController = StreamController<Uint8List>.broadcast();

    // Periyodik veri güncelleme (gerçekçi simülasyon)
    _telemetryTimer = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => _updateMockValues(),
    );

    debugPrint('[MockOBD] Demo oturumu başlatıldı');
    return true;
  }

  /// Sahte bağlantıyı kapat
  Future<void> stopMockSession() async {
    _telemetryTimer?.cancel();
    _telemetryTimer = null;
    _isConnected = false;
    _dataStreamController?.close();
    _dataStreamController = null;
    debugPrint('[MockOBD] Demo oturumu sonlandırıldı');
  }

  /// Sinüs dalgalı gerçekçi veri güncelleme
  void _updateMockValues() {
    _simTime += 0.05;

    // RPM: rölanti + sinüs dalgası + rastgele titreşim
    _mockRpm = 850 +
        (sin(_simTime * 0.7) * 1800).abs() +
        (_random.nextDouble() * 200 - 100);
    _mockRpm = _mockRpm.clamp(750, 6500);

    // Hız: RPM ile orantılı
    _mockSpeed = (_mockRpm - 800) / 35;
    _mockSpeed = _mockSpeed.clamp(0, 180);

    // Motor sıcaklığı: yavaşça yükselir, 90°C civarında stabilize olur
    _mockCoolantTemp = 75 + (sin(_simTime * 0.1) * 8).abs() + _random.nextDouble() * 3;
    _mockCoolantTemp = _mockCoolantTemp.clamp(65, 105);

    // Gaz kelebeği: RPM ile orantılı
    _mockThrottle = ((_mockRpm - 800) / 5500 * 85) + _random.nextDouble() * 5;
    _mockThrottle = _mockThrottle.clamp(0, 100);

    // Motor yükü
    _mockEngineLoad = 15 + (sin(_simTime * 0.3) * 35).abs() + _random.nextDouble() * 10;
    _mockEngineLoad = _mockEngineLoad.clamp(10, 95);

    // Yakıt: çok yavaş düşer
    _mockFuelLevel = 65 - (_simTime * 0.01);
    _mockFuelLevel = _mockFuelLevel.clamp(20, 80);
  }

  /// ELM327 komutlarına sahte yanıt üretir
  Future<String> sendCommandAndReceive(String command) async {
    if (!_isConnected) return '';

    // Komut işleme gecikme simülasyonu
    await Future.delayed(Duration(milliseconds: 50 + _random.nextInt(100)));

    final cmd = command.trim().toUpperCase().replaceAll(' ', '');

    switch (cmd) {
      // ATZ — Reset
      case 'ATZ':
        return 'ELM327 v2.1 (Demo)';

      // ATE0, ATL0, ATS0, ATSP0 — Init komutları
      case 'ATE0':
      case 'ATL0':
      case 'ATS0':
      case 'ATSP0':
        return 'OK';

      // RPM (01 0C) → 41 0C [A] [B] → RPM = ((A*256)+B)/4
      case '010C':
        int rpmVal = (_mockRpm * 4).toInt();
        int a = (rpmVal >> 8) & 0xFF;
        int b = rpmVal & 0xFF;
        return '41 0C ${a.toRadixString(16).padLeft(2, '0').toUpperCase()} ${b.toRadixString(16).padLeft(2, '0').toUpperCase()}';

      // Hız (01 0D) → 41 0D [A] → Speed = A
      case '010D':
        int speedVal = _mockSpeed.toInt().clamp(0, 255);
        return '41 0D ${speedVal.toRadixString(16).padLeft(2, '0').toUpperCase()}';

      // Motor Sıcaklığı (01 05) → 41 05 [A] → Temp = A - 40
      case '0105':
        int tempVal = (_mockCoolantTemp + 40).toInt().clamp(0, 255);
        return '41 05 ${tempVal.toRadixString(16).padLeft(2, '0').toUpperCase()}';

      // Gaz Kelebeği (01 11) → 41 11 [A] → Throttle = (A*100)/255
      case '0111':
        int throttleVal = (_mockThrottle * 255 / 100).toInt().clamp(0, 255);
        return '41 11 ${throttleVal.toRadixString(16).padLeft(2, '0').toUpperCase()}';

      // Motor Yükü (01 04) → 41 04 [A] → Load = (A*100)/255
      case '0104':
        int loadVal = (_mockEngineLoad * 255 / 100).toInt().clamp(0, 255);
        return '41 04 ${loadVal.toRadixString(16).padLeft(2, '0').toUpperCase()}';

      // Yakıt Seviyesi (01 2F) → 41 2F [A] → Fuel = (A*100)/255
      case '012F':
        int fuelVal = (_mockFuelLevel * 255 / 100).toInt().clamp(0, 255);
        return '41 2F ${fuelVal.toRadixString(16).padLeft(2, '0').toUpperCase()}';

      // DTC Oku (03) → sahte arıza kodları
      case '03':
        // P0420 (Katalitik Konvertör) + P0171 (Karışım Fakir) + C0035 (Sol Ön ABS)
        return '43 03 04 20 01 71 40 35';

      // DTC Sil (04)
      case '04':
        return '44';

      default:
        return 'NO DATA';
    }
  }

  /// Sahte komut gönder (tek yönlü)
  Future<void> sendCommand(String command) async {
    // Demo modunda komut gönderme simülasyonu
    await Future.delayed(const Duration(milliseconds: 50));
  }

  /// Sahte arıza kodlarını temizle
  Future<bool> clearDTCodes() async {
    await Future.delayed(const Duration(milliseconds: 500));
    return true;
  }

  /// Sahte arıza kodlarını oku
  Future<List<String>> readDTCodes() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return ['P0420', 'P0171', 'C0035'];
  }

  /// Veri akışı (gerçek bir bağlantı gibi)
  Stream<Uint8List>? getDataStream() {
    return _dataStreamController?.stream;
  }

  /// Kaynakları temizle
  void dispose() {
    stopMockSession();
  }
}
