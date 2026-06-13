import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// Bluetooth Low Energy (BLE) üzerinden ELM327 OBD2 cihazıyla iletişim kuran servis.
/// iOS ve Android'de çalışır. Bluetooth Classic desteklemez.
class BleObdService {
  BluetoothDevice? _device;
  BluetoothCharacteristic? _writeCharacteristic;

  bool _isConnected = false;
  String? _connectedDeviceName;

  // Veri akışı
  StreamController<Uint8List>? _dataStreamController;
  StreamSubscription? _notifySubscription;

  bool get isConnected => _isConnected;
  String? get connectedDeviceName => _connectedDeviceName;

  // Bilinen ELM327 BLE Servis UUID'leri
  static const List<String> _knownServiceUuids = [
    'fff0',   // Yaygın ELM327 BLE
    'ffe0',   // Vgate iCar2
    '0000fff0-0000-1000-8000-00805f9b34fb',
    '0000ffe0-0000-1000-8000-00805f9b34fb',
    'e7810a71-73ae-499d-8c15-faa9aef0c3f2', // RN4871 modül
  ];

  /// BLE cihaz taraması başlat
  Stream<ScanResult> scanForDevices({Duration timeout = const Duration(seconds: 8)}) {
    // Taramayı başlat
    FlutterBluePlus.startScan(timeout: timeout);
    
    // Sonuçları stream olarak döndür
    return FlutterBluePlus.scanResults.expand((results) => results).where((result) {
      // ELM327 / OBD cihazlarını filtrele
      final name = result.device.platformName.toLowerCase();
      return name.contains('obd') ||
          name.contains('elm') ||
          name.contains('vgate') ||
          name.contains('icar') ||
          name.contains('vlink') ||
          name.contains('veepeak') ||
          name.isNotEmpty; // Tüm BLE cihazlarını göster (filtreleme kullanıcıya bırakılır)
    });
  }

  /// Taramayı durdur
  Future<void> stopScan() async {
    await FlutterBluePlus.stopScan();
  }

  /// BLE cihazına bağlan
  Future<bool> connectToDevice(BluetoothDevice device) async {
    try {
      debugPrint('[BLE] Bağlanılıyor: ${device.platformName} (${device.remoteId})');

      await device.connect(
        timeout: const Duration(seconds: 10),
        autoConnect: false,
      );

      _device = device;
      _isConnected = true;
      _connectedDeviceName = device.platformName.isNotEmpty
          ? device.platformName
          : 'BLE OBD (${device.remoteId})';

      // Servisleri keşfet
      await _discoverServices();

      // ELM327 başlatma
      if (_writeCharacteristic != null) {
        await _initializeELM327();
      }

      debugPrint('[BLE] Bağlantı başarılı: $_connectedDeviceName');
      return true;
    } catch (e) {
      debugPrint('[BLE] Bağlantı hatası: $e');
      _isConnected = false;
      _device = null;
      return false;
    }
  }

  /// BLE servislerini keşfet ve OBD karakteristiklerini bul
  Future<void> _discoverServices() async {
    if (_device == null) return;

    final services = await _device!.discoverServices();
    
    for (final service in services) {
      final serviceUuid = service.uuid.toString().toLowerCase();
      
      // Bilinen OBD servis UUID'lerinden birini ara
      bool isObdService = _knownServiceUuids.any(
        (known) => serviceUuid.contains(known.toLowerCase()),
      );

      if (!isObdService) continue;

      debugPrint('[BLE] OBD servisi bulundu: $serviceUuid');

      for (final characteristic in service.characteristics) {
        // Yazma karakteristiği
        if (characteristic.properties.write ||
            characteristic.properties.writeWithoutResponse) {
          _writeCharacteristic = characteristic;
          debugPrint('[BLE] Yazma karakteristiği: ${characteristic.uuid}');
        }

        // Okuma / Bildirim karakteristiği
        if (characteristic.properties.notify ||
            characteristic.properties.indicate) {
          debugPrint('[BLE] Bildirim karakteristiği: ${characteristic.uuid}');

          // Bildirim dinlemeyi aç
          _dataStreamController = StreamController<Uint8List>.broadcast();
          await characteristic.setNotifyValue(true);
          _notifySubscription = characteristic.onValueReceived.listen((data) {
            _dataStreamController?.add(Uint8List.fromList(data));
          });
        }
      }
    }

    if (_writeCharacteristic == null) {
      debugPrint('[BLE] UYARI: Yazma karakteristiği bulunamadı!');
    }
  }

  /// ELM327'yi başlat
  Future<void> _initializeELM327() async {
    try {
      await sendCommand('ATZ');
      await Future.delayed(const Duration(seconds: 1));
      await sendCommand('ATE0');
      await Future.delayed(const Duration(milliseconds: 500));
      await sendCommand('ATL0');
      await Future.delayed(const Duration(milliseconds: 500));
      await sendCommand('ATS0');
      await Future.delayed(const Duration(milliseconds: 500));
      await sendCommand('ATSP0');
    } catch (_) {
      // Başlatma hatalarını yoksay
    }
  }

  /// ELM327'ye komut gönder
  Future<void> sendCommand(String command) async {
    if (_writeCharacteristic == null || !_isConnected) return;

    final data = utf8.encode('$command\r');
    try {
      if (_writeCharacteristic!.properties.writeWithoutResponse) {
        await _writeCharacteristic!.write(data, withoutResponse: true);
      } else {
        await _writeCharacteristic!.write(data);
      }
    } catch (e) {
      debugPrint('[BLE] Komut gönderme hatası: $e');
    }
  }

  /// Komut gönder ve yanıt bekle
  Future<String> sendCommandAndReceive(String command,
      {Duration timeout = const Duration(seconds: 3)}) async {
    if (_writeCharacteristic == null || !_isConnected) return '';

    final completer = Completer<String>();
    final buffer = StringBuffer();
    StreamSubscription? sub;
    Timer? timeoutTimer;

    sub = _dataStreamController?.stream.listen((data) {
      final text = utf8.decode(data, allowMalformed: true);
      buffer.write(text);
      if (text.contains('>')) {
        timeoutTimer?.cancel();
        sub?.cancel();
        if (!completer.isCompleted) {
          completer.complete(buffer.toString().replaceAll('>', '').trim());
        }
      }
    });

    await sendCommand(command);

    // Timeout — yanıt gelmezse bekleyen kaynakları temizle
    timeoutTimer = Timer(timeout, () {
      sub?.cancel();
      if (!completer.isCompleted) {
        completer.complete(buffer.toString().trim());
      }
    });

    return completer.future;
  }

  /// Veri akışı
  Stream<Uint8List>? getDataStream() {
    return _dataStreamController?.stream;
  }

  /// Bağlantıyı kapat
  Future<void> disconnect() async {
    try {
      _notifySubscription?.cancel();
      await _device?.disconnect();
    } catch (_) {}
    _device = null;
    _isConnected = false;
    _connectedDeviceName = null;
    _writeCharacteristic = null;

    _dataStreamController?.close();
    _dataStreamController = null;
  }

  /// Kaynakları temizle
  void dispose() {
    disconnect();
  }
}
