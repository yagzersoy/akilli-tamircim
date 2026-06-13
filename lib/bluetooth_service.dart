import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';

/// ELM327 OBD2 cihazıyla Bluetooth Classic üzerinden iletişim kuran servis.
class BluetoothService {
  BluetoothConnection? _connection;
  bool _isConnected = false;
  String? _connectedDeviceName;
  String? _connectedDeviceAddress;

  // Veri akışı kontrolü
  StreamController<Uint8List>? _dataStreamController;
  StreamSubscription? _btSubscription;

  bool get isConnected => _isConnected;
  String? get connectedDeviceName => _connectedDeviceName;
  String? get connectedDeviceAddress => _connectedDeviceAddress;
  BluetoothConnection? get connection => _connection;

  /// Bluetooth adaptörünün açık olup olmadığını kontrol eder
  Future<bool?> isBluetoothEnabled() async {
    return await FlutterBluetoothSerial.instance.isEnabled;
  }

  /// Bluetooth'u açmayı ister
  Future<bool?> requestEnableBluetooth() async {
    return await FlutterBluetoothSerial.instance.requestEnable();
  }

  /// Önceden eşleşmiş cihazların listesini döndürür
  Future<List<BluetoothDevice>> getPairedDevices() async {
    return await FlutterBluetoothSerial.instance.getBondedDevices();
  }

  /// Yeni cihaz taraması başlatır (Stream olarak keşfedilen cihazları döndürür)
  Stream<BluetoothDiscoveryResult>? startDiscovery() {
    return FlutterBluetoothSerial.instance.startDiscovery();
  }

  /// Taramayı durdurur
  Future<void> stopDiscovery() async {
    await FlutterBluetoothSerial.instance.cancelDiscovery();
  }

  /// Belirtilen MAC adresine bağlanır (otomatik yeniden deneme ile)
  Future<bool> connectToDevice(String address, String name) async {
    const int maxRetries = 3;
    Exception? lastError;

    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        debugPrint('[BT] Bağlantı denemesi $attempt/$maxRetries → $name ($address)');

        // Önceki bağlantı kalıntılarını temizle
        try {
          _connection?.close();
        } catch (_) {}
        _connection = null;

        // Her yeniden denemeden önce Bluetooth soketinin serbest kalması için bekle
        if (attempt > 1) {
          await Future.delayed(Duration(milliseconds: 500 * attempt));
        }

        _connection = await BluetoothConnection.toAddress(address)
            .timeout(const Duration(seconds: 10), onTimeout: () {
          throw Exception('Bağlantı zaman aşımına uğradı (${10}s)');
        });

        _isConnected = true;
        _connectedDeviceName = name;
        _connectedDeviceAddress = address;

        // Veri akışı kontrolcüsünü oluştur
        _dataStreamController = StreamController<Uint8List>.broadcast();
        _btSubscription = _connection!.input!.listen(
          (Uint8List data) {
            _dataStreamController?.add(data);
          },
          onError: (error) {
            _isConnected = false;
            _dataStreamController?.addError(error);
          },
          onDone: () {
            disconnect();
          },
        );

        // ELM327 cihazını başlat
        await _initializeELM327();

        debugPrint('[BT] Bağlantı başarılı! (Deneme $attempt)');
        return true;
      } catch (e) {
        debugPrint('[BT_ERROR] Deneme $attempt başarısız: $e');
        lastError = Exception(e.toString());

        // Bağlantı kaynaklarını temizle
        try {
          _connection?.close();
        } catch (_) {}
        _connection = null;
        _isConnected = false;

        // Son deneme değilse bekle ve tekrar dene
        if (attempt < maxRetries) {
          debugPrint('[BT] ${500 * (attempt + 1)}ms sonra tekrar denenecek...');
          continue;
        }
      }
    }

    // Tüm denemeler başarısız oldu
    _connectedDeviceName = null;
    _connectedDeviceAddress = null;

    String cleanError = lastError.toString()
        .replaceAll('Exception: Exception: ', '')
        .replaceAll('Exception: ', '');

    // Kullanıcı dostu hata mesajı
    if (cleanError.contains('read failed') || cleanError.contains('socket might closed')) {
      throw Exception(
        '$name cihazına bağlanılamadı.\n\n'
        'Olası sebepler:\n'
        '• Cihaz Bluetooth menzilinde olmayabilir\n'
        '• Cihaz eşleştirmesi bozulmuş olabilir — Ayarlar\'dan yeniden eşleştirin\n'
        '• Cihaz başka bir uygulama tarafından kullanılıyor olabilir\n'
        '• PC bağlantısı için: COM port üzerinde dinleyen bir uygulama çalışıyor olmalı'
      );
    }

    throw Exception(cleanError);
  }

  /// ELM327'yi başlatır (ATZ reset komutu gönderir)
  Future<void> _initializeELM327() async {
    try {
      await sendCommand('ATZ'); // Reset
      await Future.delayed(const Duration(seconds: 1));
      await sendCommand('ATE0'); // Echo off
      await Future.delayed(const Duration(milliseconds: 500));
      await sendCommand('ATL0'); // Linefeed off
      await Future.delayed(const Duration(milliseconds: 500));
      await sendCommand('ATS0'); // Spaces off
      await Future.delayed(const Duration(milliseconds: 500));
      await sendCommand('ATSP0'); // Auto protocol
    } catch (_) {
      // Başlatma hatalarını yoksay, bağlantı yine de geçerli
    }
  }

  /// ELM327'ye komut gönderir
  Future<void> sendCommand(String command) async {
    if (_connection != null && _isConnected) {
      _connection!.output.add(Uint8List.fromList(utf8.encode('$command\r')));
      await _connection!.output.allSent;
    }
  }

  /// Komut gönder ve yanıt bekle
  Future<String> sendCommandAndReceive(String command, {Duration timeout = const Duration(seconds: 3)}) async {
    if (_connection == null || !_isConnected) return '';

    final completer = Completer<String>();
    final buffer = StringBuffer();
    StreamSubscription? sub;
    Timer? timeoutTimer;

    sub = _dataStreamController?.stream.listen((data) {
      final text = utf8.decode(data, allowMalformed: true);
      buffer.write(text);
      // ELM327 yanıtı '>' karakteri ile biter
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

  /// ELM327'den gelen veri akışını dinler
  Stream<Uint8List>? getDataStream() {
    return _dataStreamController?.stream;
  }

  /// Arıza kodlarını sil (Clear DTC — OBD "04" komutu)
  /// Check Engine ışığını söndürür ve tüm arıza kodlarını temizler
  Future<void> clearDTCodes() async {
    if (_connection != null && _isConnected) {
      await sendCommand('04');
      await Future.delayed(const Duration(seconds: 1));
    }
  }

  /// Bağlantıyı kapatır
  Future<void> disconnect() async {
    try {
      _btSubscription?.cancel();
      await _connection?.close();
    } catch (_) {}
    _connection = null;
    _isConnected = false;
    _connectedDeviceName = null;
    _connectedDeviceAddress = null;
    _dataStreamController?.close();
    _dataStreamController = null;
  }

  /// Kaynakları temizler
  void dispose() {
    disconnect();
  }
}
