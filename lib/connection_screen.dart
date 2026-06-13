import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;
import 'package:permission_handler/permission_handler.dart';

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

  // Seçili sekme
  ConnectionType _selectedMethod = _isIOS ? ConnectionType.ble : ConnectionType.bluetooth;

  // === DURUM ===
  bool _isScanning = false;
  bool _isConnecting = false;
  String _statusMessage = '';

  // === BLUETOOTH CLASSIC (ANDROID) ===
  BluetoothService? _btService;
  List<dynamic> _pairedClassicDevices = [];
  final List<dynamic> _discoveredClassicDevices = [];
  StreamSubscription? _classicScanSub;

  // === BLE (IOS + ANDROID) ===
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
    _classicScanSub?.cancel();
    _bleScanSub?.cancel();
    _ipController.dispose();
    _portController.dispose();
    super.dispose();
  }

  // ================= İZİNLER VE BAŞLATMA =================

  Future<void> _checkPermissionsAndInit() async {
    if (!_isMobilePlatform) return;

    setState(() => _statusMessage = 'İzinler kontrol ediliyor...');

    Map<Permission, PermissionStatus> statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();

    if (!statuses.values.every((s) => s.isGranted)) {
      setState(() => _statusMessage = 'Bluetooth ve Konum izinleri reddedildi.');
      return;
    }

    if (!_isIOS) {
      // Android Classic BT Init
      _btService = _connectionManager.getBluetoothService();
      bool? isEnabled = await _btService?.isBluetoothEnabled();
      if (isEnabled != true) {
        await _btService?.requestEnableBluetooth();
      }
      await _loadPairedClassicDevices();
    }

    setState(() => _statusMessage = 'Hazır. Taramayı başlatabilirsiniz.');
  }

  // ================= TARAMA İŞLEMLERİ =================

  void _startScan() {
    if (_selectedMethod == ConnectionType.bluetooth) {
      _startClassicScan();
    } else if (_selectedMethod == ConnectionType.ble) {
      _startBleScan();
    }
  }

  void _stopScan() {
    if (_selectedMethod == ConnectionType.bluetooth) {
      _stopClassicScan();
    } else if (_selectedMethod == ConnectionType.ble) {
      _stopBleScan();
    }
  }

  // === CLASSIC ===
  void _startClassicScan() {
    if (_btService == null) return;
    setState(() {
      _isScanning = true;
      _discoveredClassicDevices.clear();
      _statusMessage = 'Classic cihazlar aranıyor...';
    });

    _classicScanSub = _btService!.startDiscovery()?.listen(
      (result) {
        if (!_discoveredClassicDevices.any((d) => d.device.address == result.device.address)) {
          setState(() => _discoveredClassicDevices.add(result));
        }
      },
      onDone: () => setState(() { _isScanning = false; _statusMessage = 'Tarama bitti.'; }),
      onError: (e) => setState(() { _isScanning = false; _statusMessage = 'Hata: $e'; }),
    );
  }

  void _stopClassicScan() async {
    await _btService?.stopDiscovery();
    _classicScanSub?.cancel();
    setState(() { _isScanning = false; _statusMessage = 'Tarama durduruldu.'; });
  }

  Future<void> _loadPairedClassicDevices() async {
    if (_btService == null) return;
    try {
      final devices = await _btService!.getPairedDevices();
      setState(() => _pairedClassicDevices = devices);
    } catch (_) {}
  }

  // === BLE ===
  void _startBleScan() {
    setState(() {
      _isScanning = true;
      _discoveredBleDevices.clear();
      _statusMessage = 'BLE cihazlar aranıyor...';
    });

    final bleService = _connectionManager.getBleService();
    _bleScanSub = bleService.scanForDevices().listen(
      (result) {
        if (!_discoveredBleDevices.any((d) => d.device.remoteId == result.device.remoteId)) {
          setState(() => _discoveredBleDevices.add(result));
        }
      },
      onDone: () => setState(() { _isScanning = false; _statusMessage = 'Tarama bitti.'; }),
      onError: (e) => setState(() { _isScanning = false; _statusMessage = 'Hata: $e'; }),
    );
  }

  void _stopBleScan() async {
    await _connectionManager.getBleService().stopScan();
    _bleScanSub?.cancel();
    setState(() { _isScanning = false; _statusMessage = 'Tarama durduruldu.'; });
  }

  // ================= BAĞLANTI İŞLEMLERİ =================

  Future<void> _connect(dynamic device, String name, ConnectionType type) async {
    _stopScan();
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
          _statusMessage = 'Bağlantı başarısız!';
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
          if ((_selectedMethod == ConnectionType.bluetooth || _selectedMethod == ConnectionType.ble) && !_isConnecting)
            IconButton(
              icon: Icon(_isScanning ? Icons.stop : Icons.search, color: Colors.cyanAccent),
              onPressed: _isScanning ? _stopScan : _startScan,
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

          // Sekmeler
          _buildMethodSelector(),

          // İçerik
          Expanded(child: _buildContent()),
        ],
      ),
    );
  }

  Widget _buildMethodSelector() {
    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: const Color(0xFF151A26), borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          if (!_isIOS)
            _buildTab('Classic', Icons.bluetooth, ConnectionType.bluetooth),
          _buildTab('BLE', Icons.bluetooth_connected, ConnectionType.ble),
          _buildTab('Wi-Fi', Icons.wifi, ConnectionType.wifi),
        ],
      ),
    );
  }

  Widget _buildTab(String title, IconData icon, ConnectionType type) {
    bool isSelected = _selectedMethod == type;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          _stopScan();
          setState(() => _selectedMethod = type);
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
              Text(title, style: TextStyle(color: isSelected ? Colors.white : Colors.grey, fontWeight: FontWeight.bold, fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_isConnecting) {
      return const Center(child: CircularProgressIndicator(color: Colors.cyanAccent));
    }

    if (_selectedMethod == ConnectionType.bluetooth) return _buildClassicList();
    if (_selectedMethod == ConnectionType.ble) return _buildBleList();
    return _buildWifiForm();
  }

  // === CLASSIC LİSTE ===
  Widget _buildClassicList() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildStatusBox(),
        if (_pairedClassicDevices.isNotEmpty) ...[
          _buildSectionTitle('Eşleşmiş Cihazlar', Icons.link, Colors.greenAccent),
          ..._pairedClassicDevices.map((d) => _buildDeviceTile(
            name: d.name ?? 'Bilinmeyen',
            subtitle: d.address,
            icon: Icons.bluetooth,
            onTap: () => _connect(d, d.name ?? 'Bilinmeyen', ConnectionType.bluetooth),
          )),
        ],
        if (_discoveredClassicDevices.isNotEmpty) ...[
          const SizedBox(height: 16),
          _buildSectionTitle('Keşfedilen Cihazlar', Icons.radar, Colors.orange),
          ..._discoveredClassicDevices.map((r) => _buildDeviceTile(
            name: r.device.name ?? 'Bilinmeyen',
            subtitle: '${r.device.address} (Sinyal: ${r.rssi} dBm)',
            icon: Icons.bluetooth_searching,
            onTap: () => _connect(r.device, r.device.name ?? 'Bilinmeyen', ConnectionType.bluetooth),
          )),
        ],
        _buildDemoButton(),
      ],
    );
  }

  // === BLE LİSTE ===
  Widget _buildBleList() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildStatusBox(),
        if (_discoveredBleDevices.isNotEmpty) ...[
          _buildSectionTitle('BLE Cihazları', Icons.bluetooth_connected, Colors.cyanAccent),
          ..._discoveredBleDevices.map((r) => _buildDeviceTile(
            name: r.device.platformName.isNotEmpty ? r.device.platformName : 'Bilinmeyen BLE Cihazı',
            subtitle: '${r.device.remoteId} (Sinyal: ${r.rssi} dBm)',
            icon: Icons.devices,
            onTap: () => _connect(r.device, r.device.platformName.isNotEmpty ? r.device.platformName : 'BLE Cihazı', ConnectionType.ble),
          )),
        ],
        _buildDemoButton(),
      ],
    );
  }

  // === Wİ-Fİ FORM ===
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

  Widget _buildStatusBox() {
    if (_statusMessage.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(color: const Color(0xFF151A26), borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.cyanAccent.withValues(alpha: 0.3))),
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
      child: Row(children: [Icon(icon, color: color, size: 18), const SizedBox(width: 8), Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color))]),
    );
  }

  Widget _buildDeviceTile({required String name, required String subtitle, required IconData icon, required VoidCallback onTap}) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(color: const Color(0xFF151A26), borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: Icon(icon, color: Colors.cyanAccent),
        title: Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Text(subtitle, style: const TextStyle(color: Colors.grey, fontSize: 12)),
        trailing: ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF007BFF), padding: const EdgeInsets.symmetric(horizontal: 16)),
          onPressed: onTap,
          child: const Text('Bağlan', style: TextStyle(color: Colors.white, fontSize: 12)),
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
}
