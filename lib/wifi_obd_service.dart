import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Wi-Fi üzerinden ELM327 OBD2 cihazıyla TCP Socket bağlantısı kuran servis.
/// iOS cihazlarda Bluetooth Classic desteklenmediği için Wi-Fi OBD tercih edilir.
class WifiObdService {
  Socket? _socket;
  bool _isConnected = false;
  String _host = '192.168.0.10';
  int _port = 35000;

  // Veri akışı kontrolü
  StreamController<Uint8List>? _dataStreamController;
  StreamSubscription? _socketSubscription;

  bool get isConnected => _isConnected;
  String get host => _host;
  int get port => _port;

  /// Bağlantı ayarlarını günceller
  void configure({String? host, int? port}) {
    if (host != null) _host = host;
    if (port != null) _port = port;
  }

  /// Wi-Fi OBD2 cihazına TCP Socket üzerinden bağlanır
  Future<bool> connect({String? host, int? port}) async {
    if (host != null) _host = host;
    if (port != null) _port = port;

    try {
      _socket = await Socket.connect(
        _host,
        _port,
        timeout: const Duration(seconds: 10),
      );

      _isConnected = true;

      // Veri akışı kontrolcüsünü oluştur
      _dataStreamController = StreamController<Uint8List>.broadcast();

      _socketSubscription = _socket!.listen(
        (Uint8List data) {
          _dataStreamController?.add(data);
        },
        onError: (error) {
          _isConnected = false;
          _dataStreamController?.addError(error);
        },
        onDone: () {
          _isConnected = false;
          _dataStreamController?.close();
        },
      );

      // ELM327 cihazını başlat
      await _initializeELM327();

      return true;
    } catch (e) {
      _isConnected = false;
      _socket = null;
      return false;
    }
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
    if (_socket != null && _isConnected) {
      _socket!.add(utf8.encode('$command\r'));
      await _socket!.flush();
    }
  }

  /// Komut gönder ve yanıt bekle
  Future<String> sendCommandAndReceive(String command, {Duration timeout = const Duration(seconds: 3)}) async {
    if (_socket == null || !_isConnected) return '';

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

  /// Gelen veri akışını dinler
  Stream<Uint8List>? getDataStream() {
    return _dataStreamController?.stream;
  }

  /// Bağlantıyı kapatır
  Future<void> disconnect() async {
    try {
      _socketSubscription?.cancel();
      await _socket?.close();
    } catch (_) {}
    _socket = null;
    _isConnected = false;
    _dataStreamController?.close();
    _dataStreamController = null;
  }

  /// Kaynakları temizler
  void dispose() {
    disconnect();
  }
}
