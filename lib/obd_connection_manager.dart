import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform, debugPrint;
import 'bluetooth_service.dart';
import 'wifi_obd_service.dart';
import 'services/ble_obd_service.dart';
import 'services/mock_obd_service.dart';
import 'services/demo_mode_manager.dart';

/// Bağlantı türü
enum ConnectionType { bluetooth, ble, wifi, mock, none }

/// Bluetooth Classic, BLE, Wi-Fi ve Mock OBD servislerini
/// tek bir arayüz altında birleştiren yönetici.
class ObdConnectionManager {
  // Singleton pattern
  static final ObdConnectionManager _instance = ObdConnectionManager._internal();
  factory ObdConnectionManager() => _instance;
  ObdConnectionManager._internal();

  BluetoothService? _btService;
  WifiObdService? _wifiService;
  BleObdService? _bleService;
  MockObdService? _mockService;

  ConnectionType _activeConnectionType = ConnectionType.none;
  bool _isConnected = false;
  String? _connectedDeviceName;
  List<String> _lastReadDtcs = []; // Son okunan arıza kodları

  // Getters
  ConnectionType get activeConnectionType => _activeConnectionType;
  bool get isConnected => _isConnected || DemoModeManager().isDemoMode;
  String? get connectedDeviceName => _connectedDeviceName;
  BluetoothService? get bluetoothService => _btService;
  WifiObdService? get wifiService => _wifiService;
  BleObdService? get bleService => _bleService;
  List<String> get lastReadDtcs => _lastReadDtcs;

  /// Platform mobil mi?
  bool get isMobilePlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
           defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Platform iOS mu?
  bool get isIOS {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Bluetooth Classic destekleniyor mu? (Sadece Android)
  bool get isBluetoothClassicSupported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android;
  }

  /// Bluetooth servisini başlat
  BluetoothService getBluetoothService() {
    _btService ??= BluetoothService();
    return _btService!;
  }

  /// Wi-Fi OBD servisini başlat
  WifiObdService getWifiService() {
    _wifiService ??= WifiObdService();
    return _wifiService!;
  }

  /// BLE OBD servisini başlat
  BleObdService getBleService() {
    _bleService ??= BleObdService();
    return _bleService!;
  }

  /// Bluetooth Classic üzerinden bağlan (Sadece Android)
  Future<bool> connectBluetooth(String address, String name) async {
    await disconnect();

    _btService ??= BluetoothService();
    try {
      final success = await _btService!.connectToDevice(address, name);
      if (success) {
        _activeConnectionType = ConnectionType.bluetooth;
        _isConnected = true;
        _connectedDeviceName = name;
      }
      return success;
    } catch (e) {
      rethrow;
    }
  }

  /// BLE üzerinden bağlan (iOS + Android)
  Future<bool> connectBle(dynamic device, String name) async {
    await disconnect();

    _bleService ??= BleObdService();
    try {
      final success = await _bleService!.connectToDevice(device);
      if (success) {
        _activeConnectionType = ConnectionType.ble;
        _isConnected = true;
        _connectedDeviceName = name;
      }
      return success;
    } catch (e) {
      debugPrint('[OBD] BLE bağlantı hatası: $e');
      return false;
    }
  }

  /// Wi-Fi üzerinden bağlan
  Future<bool> connectWifi({String? host, int? port}) async {
    await disconnect();

    _wifiService ??= WifiObdService();
    final success = await _wifiService!.connect(host: host, port: port);

    if (success) {
      _activeConnectionType = ConnectionType.wifi;
      _isConnected = true;
      _connectedDeviceName = 'Wi-Fi OBD (${_wifiService!.host}:${_wifiService!.port})';
    }

    return success;
  }

  /// Mock (Demo) bağlantısı başlat
  Future<bool> connectMock() async {
    await disconnect();

    _mockService ??= MockObdService();
    final success = await _mockService!.startMockSession();

    if (success) {
      _activeConnectionType = ConnectionType.mock;
      _isConnected = true;
      _connectedDeviceName = _mockService!.connectedDeviceName;
    }

    return success;
  }

  /// Aktif bağlantı üzerinden komut gönder
  Future<void> sendCommand(String command) async {
    // Demo modunda mock servis kullan
    if (DemoModeManager().isDemoMode && _activeConnectionType == ConnectionType.none) {
      await DemoModeManager().mockService.sendCommand(command);
      return;
    }

    switch (_activeConnectionType) {
      case ConnectionType.bluetooth:
        await _btService?.sendCommand(command);
        break;
      case ConnectionType.ble:
        await _bleService?.sendCommand(command);
        break;
      case ConnectionType.wifi:
        await _wifiService?.sendCommand(command);
        break;
      case ConnectionType.mock:
        await _mockService?.sendCommand(command);
        break;
      case ConnectionType.none:
        break;
    }
  }

  /// Komut gönder ve yanıt al
  Future<String> sendCommandAndReceive(String command) async {
    // Demo modunda mock servis kullan
    if (DemoModeManager().isDemoMode &&
        (_activeConnectionType == ConnectionType.none ||
         _activeConnectionType == ConnectionType.mock)) {
      return await DemoModeManager().mockService.sendCommandAndReceive(command);
    }

    switch (_activeConnectionType) {
      case ConnectionType.bluetooth:
        return await _btService?.sendCommandAndReceive(command) ?? '';
      case ConnectionType.ble:
        return await _bleService?.sendCommandAndReceive(command) ?? '';
      case ConnectionType.wifi:
        return await _wifiService?.sendCommandAndReceive(command) ?? '';
      case ConnectionType.mock:
        return await _mockService?.sendCommandAndReceive(command) ?? '';
      default:
        return '';
    }
  }

  /// Veri akışını döndür
  Stream<Uint8List>? getDataStream() {
    if (DemoModeManager().isDemoMode) {
      return DemoModeManager().mockService.getDataStream();
    }

    switch (_activeConnectionType) {
      case ConnectionType.bluetooth:
        return _btService?.getDataStream();
      case ConnectionType.ble:
        return _bleService?.getDataStream();
      case ConnectionType.wifi:
        return _wifiService?.getDataStream();
      case ConnectionType.mock:
        return _mockService?.getDataStream();
      case ConnectionType.none:
        return null;
    }
  }

  /// Arıza kodlarını sil (Clear DTC — OBD "04" komutu)
  Future<bool> clearDTCodes() async {
    if (!isConnected) return false;

    // Demo modunda sahte temizleme
    if (DemoModeManager().isDemoMode) {
      await Future.delayed(const Duration(milliseconds: 500));
      _lastReadDtcs.clear();
      return true;
    }

    try {
      switch (_activeConnectionType) {
        case ConnectionType.bluetooth:
          await _btService?.clearDTCodes();
          return true;
        case ConnectionType.ble:
          await _bleService?.sendCommand('04');
          await Future.delayed(const Duration(seconds: 1));
          return true;
        case ConnectionType.wifi:
          await _wifiService?.sendCommand('04');
          await Future.delayed(const Duration(seconds: 1));
          return true;
        case ConnectionType.mock:
          return await _mockService?.clearDTCodes() ?? false;
        case ConnectionType.none:
          return false;
      }
    } catch (_) {
      return false;
    }
  }

  /// Arıza kodlarını oku (Read DTC — OBD "03" komutu)
  Future<List<String>> readDTCodes() async {
    if (!isConnected) return [];

    // Demo modunda sahte arıza kodları
    if (DemoModeManager().isDemoMode) {
      final result = await DemoModeManager().mockService.readDTCodes();
      _lastReadDtcs = result;
      return result;
    }
    
    try {
      String response = await sendCommandAndReceive('03');
      debugPrint('[OBD-DTC] Ham yanıt: "$response"');
      final result = _parseDtcResponse(response);
      _lastReadDtcs = result;
      debugPrint('[OBD-DTC] Parse edilen kodlar: $result');
      return result;
    } catch (e) {
      debugPrint('[OBD-DTC] Okuma hatası: $e');
      return [];
    }
  }

  /// 03 komutuna gelen yanıtı P0103 gibi kodlara çevirir
  List<String> _parseDtcResponse(String response) {
    List<String> dtcs = [];
    if (response.isEmpty) return [];

    List<String> lines = response.split(RegExp(r'[\r\n]+'));
    String hexData = '';

    for (String line in lines) {
      line = line.trim().toUpperCase();
      if (line.isEmpty) continue;

      if (line == '03' ||
          line.startsWith('AT') ||
          line.contains('SEARCHING') ||
          line.contains('NO DATA') ||
          line.contains('ERROR') ||
          line.contains('UNABLE') ||
          line.contains('STOPPED')) {
        continue;
      }

      if (RegExp(r'^\d:').hasMatch(line)) {
        line = line.substring(2).trim();
      }

      hexData += line.replaceAll(' ', '');
    }

    debugPrint('[OBD-DTC] Temizlenmiş hex: "$hexData"');

    hexData = hexData.replaceAll(RegExp(r'[^0-9A-F]'), '');

    int index = hexData.indexOf('43');
    if (index != -1 && hexData.length >= index + 2) {
      String dataStr = hexData.substring(index + 2);

      if (dataStr.length % 4 != 0 && dataStr.length > 4) {
        dataStr = dataStr.substring(2);
      }

      for (int i = 0; i <= dataStr.length - 4; i += 4) {
        String dtcHex = dataStr.substring(i, i + 4);
        if (dtcHex == '0000') continue;
        
        int firstCharVal = int.tryParse(dtcHex[0], radix: 16) ?? 0;
        int letterIndex = (firstCharVal >> 2) & 3; 
        String letter = ['P', 'C', 'B', 'U'][letterIndex];
        int digit2 = firstCharVal & 3;
        
        String code = '$letter$digit2${dtcHex.substring(1)}';
        if (!dtcs.contains(code)) dtcs.add(code);
      }
    }
    return dtcs;
  }

  /// Aktif bağlantıyı kapat
  Future<void> disconnect() async {
    switch (_activeConnectionType) {
      case ConnectionType.bluetooth:
        await _btService?.disconnect();
        break;
      case ConnectionType.ble:
        await _bleService?.disconnect();
        break;
      case ConnectionType.wifi:
        await _wifiService?.disconnect();
        break;
      case ConnectionType.mock:
        await _mockService?.stopMockSession();
        break;
      case ConnectionType.none:
        break;
    }

    _activeConnectionType = ConnectionType.none;
    _isConnected = false;
    _connectedDeviceName = null;
  }

  /// Kaynakları temizle
  void dispose() {
    _btService?.dispose();
    _wifiService?.dispose();
    _bleService?.dispose();
    _mockService?.dispose();
    _activeConnectionType = ConnectionType.none;
    _isConnected = false;
    _connectedDeviceName = null;
  }
}
