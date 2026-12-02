import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;
import 'package:permission_handler/permission_handler.dart';
import 'package:device_info_plus/device_info_plus.dart';

import 'bluetooth_service.dart';
import 'obd_connection_manager.dart';
import 'services/demo_mode_manager.dart';

/// Platform kontrolleri
bool get _isMobilePlatform {
  if (kIsWeb) return false;
  return defaultTargetPlatform == TargetPlatform.android ||
         defaultTargetPlatform == TargetPlatform.iOS;
}

bool get _isIOS {
  if (kIsWeb) return false;
  return defaultTargetPlatform == TargetPlatform.iOS;
}

class ConnectionScreen extends StatefulWidget {
  const ConnectionScreen({super.key});

  @override
  State<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends State<ConnectionScreen> {
  final ObdConnectionManager _connectionManager = ObdConnectionManager();

  // Seçili sekme: Bluetooth veya Wi-Fi
  _ConnectionTab _selectedTab = _ConnectionTab.bluetooth;

  // === DURUM ===
  bool _isScanning = false;
  bool _isConnecting = false;
  String _statusMessage = '';

  // === BLUETOOTH CLASSIC (ANDROID — eşleşmiş cihazlar) ===
  BluetoothService? _btService;
  List<dynamic> _pairedClassicDevices = [];

  // === BLE (hem iOS hem Android — tarama) ===
  final List<fbp.ScanResult> _discoveredBleDevices = [];
  StreamSubscription? _bleScanSub;

  // === WI-FI ===
  final _ipController = TextEditingController(text: '192.168.0.10');
  final _portController = TextEditingController(text: '35000');

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndInit();
  }

  @override
  void dispose() {
    _bleScanSub?.cancel();
    _ipController.dispose();
    _portController.dispose();
    super.dispose();
  }

  // ================= İZİNLER VE BAŞLATMA =================

  Future<void> _checkPermissionsAndInit() async {
    if (!_isMobilePlatform) return;

    setState(() => _statusMessage = 'İzinler kontrol ediliyor...');

    List<String> deniedPermissions = [];

    if (Platform.isAndroid) {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      final sdkInt = androidInfo.version.sdkInt;

      if (sdkInt >= 31) {
        // Android 12+ : Sadece bluetoothScan ve bluetoothConnect yeterli
        final statuses = await [
          Permission.bluetoothScan,
          Permission.bluetoothConnect,
        ].request();

        for (var entry in statuses.entries) {
          if (!entry.value.isGranted) {
            deniedPermissions.add(entry.key.toString());
          }
        }
      } else {
        // Android 11 ve altı: Eski bluetooth + konum izni gerekli
        final statuses = await [
          Permission.bluetooth,
          Permission.locationWhenInUse,
        ].request();

        for (var entry in statuses.entries) {
          if (!entry.value.isGranted) {
            deniedPermissions.add(entry.key.toString());
          }
        }
      }
    } else if (Platform.isIOS) {
      final status = await Permission.bluetooth.request();
      if (!status.isGranted) {
        deniedPermissions.add('bluetooth');
      }
    }

    if (deniedPermissions.isNotEmpty) {
      debugPrint('[İzin] Reddedilen izinler: $deniedPermissions');
      if (!mounted) return;
      setState(() => _statusMessage = 'Bluetooth izinleri reddedildi. Lütfen ayarlardan izin verin.');
      _showPermissionDeniedDialog();
      return;
    }

    // Android'de Classic BT eşleşmiş cihazları yükle
    if (!_isIOS) {
      _btService = _connectionManager.getBluetoothService();
      bool? isEnabled = await _btService?.isBluetoothEnabled();
      if (isEnabled != true) {
        await _btService?.requestEnableBluetooth();
      }
      await _loadPairedClassicDevices();
    }

    if (!mounted) return;
    setState(() => _statusMessage = 'Hazır. Cihazlar taranıyor...');

    // İzinler alındıktan sonra otomatik BLE taraması başlat
    _startBleScan();
  }

  /// İzin reddedildiğinde kullanıcıya ayarlara gitme diyaloğu gösterir
  void _showPermissionDeniedDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151A26),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent, size: 28),
            SizedBox(width: 10),
            Expanded(
              child: Text('Bluetooth İzni Gerekli',
                  style: TextStyle(color: Colors.white, fontSize: 16)),
            ),
          ],
        ),
        content: const Text(
          'Bluetooth cihazlarını tarayabilmek ve bağlanabilmek için gerekli izinleri vermeniz gerekiyor.\n\n'
          'Lütfen uygulama ayarlarından Bluetooth iznini açın.',
          style: TextStyle(color: Colors.white70, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF007BFF),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              openAppSettings();
            },
            child: const Text('Ayarlara Git', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // ================= TARAMA İŞLEMLERİ =================

  void _startBleScan() {
    setState(() {
      _isScanning = true;
      _discoveredBleDevices.clear();
      _statusMessage = 'Bluetooth cihazlar aranıyor...';
    });

    final bleService = _connectionManager.getBleService();
    _bleScanSub = bleService.scanForDevices(timeout: const Duration(seconds: 12)).listen(
      (result) {
        // Aynı cihazı tekrar ekleme
        final existingIndex = _discoveredBleDevices.indexWhere(
          (d) => d.device.remoteId == result.device.remoteId,
        );
        if (existingIndex == -1) {
          setState(() => _discoveredBleDevices.add(result));
        } else {
          // Sinyal gücünü güncelle
          setState(() => _discoveredBleDevices[existingIndex] = result);
        }
      },
      onDone: () {
        if (mounted) {
          setState(() {
            _isScanning = false;
            _statusMessage = _discoveredBleDevices.isEmpty && _pairedClassicDevices.isEmpty
                ? 'Cihaz bulunamadı. Tekrar taramak için arama ikonuna basın.'
                : 'Tarama tamamlandı. ${_discoveredBleDevices.length} cihaz bulundu.';
          });
        }
      },
      onError: (e) {
        if (mounted) {
          setState(() {
            _isScanning = false;
            _statusMessage = 'Tarama hatası: $e';
          });
        }
      },
    );
  }

  void _stopBleScan() async {
    await _connectionManager.getBleService().stopScan();
    _bleScanSub?.cancel();
    if (mounted) {
      setState(() {
        _isScanning = false;
        _statusMessage = _discoveredBleDevices.isEmpty && _pairedClassicDevices.isEmpty
            ? 'Tarama durduruldu. Cihaz bulunamadı.'
            : 'Tarama durduruldu. ${_discoveredBleDevices.length} cihaz bulundu.';
      });
    }
  }

  Future<void> _loadPairedClassicDevices() async {
    if (_btService == null) return;
    try {
      final devices = await _btService!.getPairedDevices();
      if (mounted) {
        setState(() => _pairedClassicDevices = devices);
      }
    } catch (_) {}
  }

  // ================= BAĞLANTI İŞLEMLERİ =================

  Future<void> _connect(dynamic device, String name, ConnectionType type) async {
    _stopBleScan();
    setState(() {
      _isConnecting = true;
      _statusMessage = '$name bağlanıyor...';
    });

    bool success = false;
    try {
      if (type == ConnectionType.bluetooth) {
        success = await _connectionManager.connectBluetooth(device.address, name);
      } else if (type == ConnectionType.ble) {
        success = await _connectionManager.connectBle(device, name);
      } else if (type == ConnectionType.wifi) {
        final ip = _ipController.text.trim();
        final port = int.tryParse(_portController.text.trim()) ?? 35000;
        success = await _connectionManager.connectWifi(host: ip, port: port);
      } else if (type == ConnectionType.mock) {
        await DemoModeManager().enableDemoMode();
        success = true;
      }

      if (success) {
        setState(() {
          _isConnecting = false;
          _statusMessage = 'Bağlantı başarılı!';
        });
        await Future.delayed(const Duration(seconds: 1));
        if (mounted) Navigator.pop(context, true);
      } else {
        setState(() {
          _isConnecting = false;
          _statusMessage = 'Bağlantı başarısız! Lütfen tekrar deneyin.';
        });
      }
    } catch (e) {
      setState(() {
        _isConnecting = false;
        _statusMessage = 'Hata: $e';
      });
    }
  }

  // ================= UI OLUŞTURMA =================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      appBar: AppBar(
        title: const Text('Cihaz Bağlantısı'),
        actions: [
          // Bluetooth sekmesinde tarama butonu
          if (_selectedTab == _ConnectionTab.bluetooth && !_isConnecting)
            IconButton(
              icon: Icon(
                _isScanning ? Icons.stop_circle_outlined : Icons.search,
                color: Colors.cyanAccent,
              ),
              tooltip: _isScanning ? 'Taramayı Durdur' : 'Cihaz Tara',
              onPressed: _isScanning ? _stopBleScan : _startBleScan,
            ),
        ],
      ),
      body: Column(
        children: [
          // Demo Banner
          if (DemoModeManager().isDemoMode)
            Container(
              width: double.infinity,
              color: Colors.orange.shade800,
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: const Text(
                '🎮 DEMO MODU AKTİF (Sahte Veriler Gösteriliyor)',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),

          // Sekmeler: Bluetooth | Wi-Fi
          _buildTabSelector(),

          // İçerik
          Expanded(child: _buildContent()),
        ],
      ),
    );
  }

  Widget _buildTabSelector() {
    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF151A26),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          _buildTab('Bluetooth', Icons.bluetooth, _ConnectionTab.bluetooth),
          _buildTab('Wi-Fi', Icons.wifi, _ConnectionTab.wifi),
        ],
      ),
    );
  }

  Widget _buildTab(String title, IconData icon, _ConnectionTab tab) {
    bool isSelected = _selectedTab == tab;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_selectedTab != tab) {
            if (_selectedTab == _ConnectionTab.bluetooth) _stopBleScan();
            setState(() => _selectedTab = tab);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF007BFF) : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: isSelected ? Colors.white : Colors.grey, size: 18),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.grey,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_isConnecting) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Colors.cyanAccent),
            const SizedBox(height: 16),
            Text(_statusMessage, style: const TextStyle(color: Colors.white70)),
          ],
        ),
      );
    }

    if (_selectedTab == _ConnectionTab.bluetooth) return _buildBluetoothList();
    return _buildWifiForm();
  }

  // ================= BLUETOOTH BİRLEŞİK LİSTE =================

  Widget _buildBluetoothList() {
    final bool hasAnyDevice = _pairedClassicDevices.isNotEmpty || _discoveredBleDevices.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Durum kutusu
        _buildStatusBox(),

        // Taranıyor animasyonu
        if (_isScanning)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(
              children: [
                SizedBox(
                  width: 40, height: 40,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: Colors.cyanAccent.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Bluetooth cihazlar aranıyor...',
                  style: TextStyle(color: Colors.white54, fontSize: 13),
                ),
              ],
            ),
          ),

        // --- Android Eşleşmiş Classic Cihazlar ---
        if (_pairedClassicDevices.isNotEmpty) ...[
          _buildSectionTitle('Eşleşmiş Cihazlar', Icons.link, Colors.greenAccent),
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Daha önce telefonunuzla eşleştirilmiş OBD cihazları',
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
          ),
          ..._pairedClassicDevices.map((d) => _buildDeviceTile(
            name: d.name ?? 'Bilinmeyen Cihaz',
            subtitle: d.address ?? '',
            icon: Icons.bluetooth,
            signalIcon: Icons.link,
            signalColor: Colors.greenAccent,
            onTap: () => _connect(d, d.name ?? 'Bilinmeyen', ConnectionType.bluetooth),
          )),
          const SizedBox(height: 20),
        ],

        // --- BLE Taranan Cihazlar ---
        if (_discoveredBleDevices.isNotEmpty) ...[
          _buildSectionTitle('Bulunan Cihazlar', Icons.radar, Colors.cyanAccent),
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Yakındaki Bluetooth cihazları (OBD2 / ELM327)',
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
          ),
          ..._discoveredBleDevices.map((r) {
            final name = r.device.platformName.isNotEmpty
                ? r.device.platformName
                : 'Bilinmeyen BLE Cihazı';
            final rssi = r.rssi;
            return _buildDeviceTile(
              name: name,
              subtitle: '${r.device.remoteId}  •  Sinyal: $rssi dBm',
              icon: Icons.bluetooth_connected,
              signalIcon: _getSignalIcon(rssi),
              signalColor: _getSignalColor(rssi),
              onTap: () => _connect(
                r.device,
                name,
                ConnectionType.ble,
              ),
            );
          }),
        ],

        // Cihaz bulunamadıysa yardım mesajı
        if (!_isScanning && !hasAnyDevice)
          _buildEmptyState(),

        // Demo butonu
        _buildDemoButton(),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF151A26),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          Icon(Icons.bluetooth_disabled, size: 48, color: Colors.white.withValues(alpha: 0.3)),
          const SizedBox(height: 16),
          const Text(
            'Bluetooth cihaz bulunamadı',
            style: TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          const Text(
            '• OBD2 cihazınızın açık olduğundan emin olun\n'
            '• Cihazı araca takın ve LED\'in yandığını kontrol edin\n'
            '• Telefonunuzun Bluetooth\'u açık olmalı\n'
            '• Tekrar taramak için üstteki 🔍 ikonuna basın',
            style: TextStyle(color: Colors.white38, fontSize: 13, height: 1.6),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF007BFF),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.search, color: Colors.white),
              label: const Text('Tekrar Tara', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              onPressed: _startBleScan,
            ),
          ),
        ],
      ),
    );
  }

  // ================= Wİ-Fİ FORM =================

  Widget _buildWifiForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildStatusBox(),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: const Color(0xFF151A26), borderRadius: BorderRadius.circular(20)),
            child: Column(
              children: [
                TextField(
                  controller: _ipController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'IP Adresi',
                    prefixIcon: const Icon(Icons.language, color: Colors.cyanAccent),
                    filled: true,
                    fillColor: const Color(0xFF0B111E),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _portController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Port',
                    prefixIcon: const Icon(Icons.numbers, color: Colors.cyanAccent),
                    filled: true,
                    fillColor: const Color(0xFF0B111E),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF007BFF), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                    onPressed: () => _connect(null, 'Wi-Fi OBD', ConnectionType.wifi),
                    child: const Text('Wi-Fi ile Bağlan', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
          _buildDemoButton(),
        ],
      ),
    );
  }

  // ================= ORTAK WIDGET'LAR =================

  Widget _buildStatusBox() {
    if (_statusMessage.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF151A26),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.cyanAccent.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(_isScanning ? Icons.radar : Icons.info_outline, color: Colors.cyanAccent),
          const SizedBox(width: 12),
          Expanded(child: Text(_statusMessage, style: const TextStyle(color: Colors.white70, fontSize: 13))),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Widget _buildDeviceTile({
    required String name,
    required String subtitle,
    required IconData icon,
    required IconData signalIcon,
    required Color signalColor,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF151A26),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: signalColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: signalColor, size: 22),
        ),
        title: Text(
          name,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: Colors.grey, fontSize: 11),
        ),
        trailing: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF007BFF),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: onTap,
          child: const Text('Bağlan', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }

  Widget _buildDemoButton() {
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Colors.orange),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        ),
        icon: const Icon(Icons.sports_esports, color: Colors.orange),
        label: const Text('Simülasyonu Başlat (Demo)', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
        onPressed: () => _connect(null, 'Demo OBD', ConnectionType.mock),
      ),
    );
  }

  // ================= YARDIMCI METODLAR =================

  /// Sinyal gücüne göre ikon döndür
  IconData _getSignalIcon(int rssi) {
    if (rssi >= -60) return Icons.signal_cellular_4_bar;
    if (rssi >= -75) return Icons.signal_cellular_alt;
    return Icons.signal_cellular_alt_1_bar;
  }

  /// Sinyal gücüne göre renk döndür
  Color _getSignalColor(int rssi) {
    if (rssi >= -60) return Colors.greenAccent;
    if (rssi >= -75) return Colors.orangeAccent;
    return Colors.redAccent;
  }
}

/// Bağlantı sekmesi
enum _ConnectionTab { bluetooth, wifi }
