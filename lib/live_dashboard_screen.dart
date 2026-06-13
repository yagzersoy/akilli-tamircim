import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'obd_connection_manager.dart';

import 'main.dart' show VehicleType;

/// Canlı araç verileri dashboard'u.
/// OBD bağlantısı aktifken gerçek veri, yokken demo animasyonu gösterir.
class LiveDashboardScreen extends StatefulWidget {
  final VehicleType vehicleType;
  const LiveDashboardScreen({super.key, this.vehicleType = VehicleType.otomobil});

  @override
  State<LiveDashboardScreen> createState() => _LiveDashboardScreenState();
}

class _LiveDashboardScreenState extends State<LiveDashboardScreen> with TickerProviderStateMixin {
  final ObdConnectionManager _connectionManager = ObdConnectionManager();

  // Canlı değerler
  double _rpm = 0;
  double _speed = 0;
  double _coolantTemp = 0;
  double _fuelLevel = 0;
  double _throttle = 0;
  double _engineLoad = 0;

  // Animasyon
  late AnimationController _demoAnimController;
  Timer? _dataTimer;
  Timer? _connectionCheckTimer;
  bool _isDemoMode = true;
  bool _isClearingDTC = false;
  bool _isReadingDTC = false;
  bool _isPolling = false;
  List<String> _dtcList = [];

  @override
  void initState() {
    super.initState();
    _isDemoMode = !_connectionManager.isConnected;

    _demoAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..addListener(_updateDemoValues);

    if (_isDemoMode) {
      _demoAnimController.repeat(reverse: true);
    } else {
      _startLiveDataPolling();
    }

    // Bağlantı durumunu düzenli olarak kontrol et
    _connectionCheckTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      _checkConnectionState();
    });
  }

  @override
  void dispose() {
    _demoAnimController.dispose();
    _dataTimer?.cancel();
    _connectionCheckTimer?.cancel();
    super.dispose();
  }

  /// Bağlantı durumu değişikliğini kontrol et ve demo/canlı modu değiştir
  void _checkConnectionState() {
    if (!mounted) return;
    final connected = _connectionManager.isConnected;

    if (_isDemoMode && connected) {
      // OBD bağlandı → demo modundan canlı moda geç
      debugPrint('[LiveDash] OBD bağlantısı algılandı → CANLI moda geçiliyor');
      _demoAnimController.stop();
      setState(() {
        _isDemoMode = false;
        // Değerleri sıfırla
        _rpm = 0;
        _speed = 0;
        _coolantTemp = 0;
        _fuelLevel = 0;
        _throttle = 0;
        _engineLoad = 0;
      });
      _startLiveDataPolling();
    } else if (!_isDemoMode && !connected) {
      // OBD bağlantısı koptu → demo moduna geri dön
      debugPrint('[LiveDash] OBD bağlantısı koptu → DEMO moda geçiliyor');
      _dataTimer?.cancel();
      _dataTimer = null;
      setState(() {
        _isDemoMode = true;
      });
      _demoAnimController.repeat(reverse: true);
    }
  }

  void _updateDemoValues() {
    if (!mounted) return;
    final v = _demoAnimController.value;
    final isMoto = widget.vehicleType == VehicleType.motosiklet;
    setState(() {
      _rpm = 800 + (v * (isMoto ? 11200 : 5200)); // Moto: 800-12000, Auto: 800-6000
      _speed = v * (isMoto ? 280 : 180); // Moto: 0-280, Auto: 0-180 km/h
      _coolantTemp = 60 + (v * 35); // 60-95°C
      _fuelLevel = 30 + ((1 - v) * 45); // 30-75%
      _throttle = v * 85;
      _engineLoad = 15 + (v * 60);
    });
  }

  void _startLiveDataPolling() {
    // Eski timer'ı temizle
    _dataTimer?.cancel();

    _dataTimer = Timer.periodic(const Duration(milliseconds: 800), (_) async {
      if (_isPolling || !_connectionManager.isConnected) return;
      _isPolling = true;

      try {
        // RPM (01 0C)
        String rpmHex = await _connectionManager.sendCommandAndReceive('010C');
        int rpm = _parseOBDResponse(rpmHex, '010C');
        if (rpm >= 0 && mounted) setState(() => _rpm = rpm.toDouble());

        // Hız (01 0D)
        String speedHex = await _connectionManager.sendCommandAndReceive('010D');
        int speed = _parseOBDResponse(speedHex, '010D');
        if (speed >= 0 && mounted) setState(() => _speed = speed.toDouble());

        // Gaz Kelebeği (01 11)
        String throttleHex = await _connectionManager.sendCommandAndReceive('0111');
        int throttle = _parseOBDResponse(throttleHex, '0111');
        if (throttle >= 0 && mounted) setState(() => _throttle = throttle.toDouble());

        // Motor Sıcaklığı (01 05)
        String tempHex = await _connectionManager.sendCommandAndReceive('0105');
        int temp = _parseOBDResponse(tempHex, '0105');
        if (temp >= -40 && mounted) setState(() => _coolantTemp = temp.toDouble());

        // Motor Yükü (01 04)
        String loadHex = await _connectionManager.sendCommandAndReceive('0104');
        int load = _parseOBDResponse(loadHex, '0104');
        if (load >= 0 && mounted) setState(() => _engineLoad = load.toDouble());

        // Yakıt Seviyesi (01 2F)
        String fuelHex = await _connectionManager.sendCommandAndReceive('012F');
        int fuel = _parseOBDResponse(fuelHex, '012F');
        if (fuel >= 0 && mounted) setState(() => _fuelLevel = fuel.toDouble());

      } catch (e) {
        debugPrint('[LiveDash] Polling hatası: $e');
      }

      _isPolling = false;
    });
  }

  /// ELM327/obdsim'den gelen hex yanıtı parse eder (Echo ve çöp veri toleranslı)
  /// PID artık boşluksuz gönderiliyor (Örn: '010C', '010D')
  int _parseOBDResponse(String rawData, String requestedPid) {
    debugPrint('[LiveDash] PID=$requestedPid Ham="$rawData"');

    if (rawData.isEmpty) return -1;

    // Satırlara böl ve echo/AT/boş satırları filtrele
    List<String> lines = rawData.split(RegExp(r'[\r\n]+'));
    String cleanHex = '';
    String pidNoSpace = requestedPid.replaceAll(' ', '').toUpperCase();

    for (String line in lines) {
      line = line.trim().toUpperCase();
      if (line.isEmpty) continue;
      // Echo satırı (gönderilen komutun kendisi), AT komutları, SEARCHING vb. atla
      if (line.replaceAll(' ', '') == pidNoSpace ||
          line.startsWith('AT') ||
          line.contains('SEARCHING') ||
          line.contains('NO DATA') ||
          line.contains('ERROR') ||
          line.contains('UNABLE') ||
          line.contains('STOPPED') ||
          line.contains('?') ||
          line == '>') {
        continue;
      }
      cleanHex += line.replaceAll(' ', '');
    }

    // Sadece hex karakterleri bırak
    cleanHex = cleanHex.replaceAll(RegExp(r'[^0-9A-F]'), '');

    // PID kodundan prefix hesapla: '010C' → '41' + '0C' = '410C'
    String pidHex = pidNoSpace.length >= 4 ? pidNoSpace.substring(2) : pidNoSpace;
    String expectedPrefix = '41$pidHex';
    int index = cleanHex.indexOf(expectedPrefix);

    debugPrint('[LiveDash] PID=$requestedPid Clean="$cleanHex" prefix=$expectedPrefix idx=$index');

    if (index != -1 && cleanHex.length >= index + expectedPrefix.length + 2) {
      String dataStr = cleanHex.substring(index + expectedPrefix.length);

      try {
        // RPM: ((A*256)+B)/4
        if (pidHex == '0C' && dataStr.length >= 4) {
          int a = int.parse(dataStr.substring(0, 2), radix: 16);
          int b = int.parse(dataStr.substring(2, 4), radix: 16);
          int result = ((a * 256) + b) ~/ 4;
          debugPrint('[LiveDash] RPM hesaplandı: A=$a B=$b → $result');
          return result;
        }
        // Hız: A
        else if (pidHex == '0D' && dataStr.length >= 2) {
          int result = int.parse(dataStr.substring(0, 2), radix: 16);
          debugPrint('[LiveDash] Hız hesaplandı: $result km/h');
          return result;
        }
        // Motor Sıcaklığı: A - 40
        else if (pidHex == '05' && dataStr.length >= 2) {
          int result = int.parse(dataStr.substring(0, 2), radix: 16) - 40;
          debugPrint('[LiveDash] Sıcaklık hesaplandı: $result °C');
          return result;
        }
        // Gaz Kelebeği / Motor Yükü / Yakıt: (A * 100) / 255
        else if ((pidHex == '11' || pidHex == '04' || pidHex == '2F') && dataStr.length >= 2) {
          int a = int.parse(dataStr.substring(0, 2), radix: 16);
          int result = (a * 100) ~/ 255;
          debugPrint('[LiveDash] Yüzdelik hesaplandı (PID=$pidHex): $result%');
          return result;
        }
      } catch (e) {
        debugPrint('[LiveDash] Parse hatası PID=$requestedPid: $e');
        return -1;
      }
    }
    debugPrint('[LiveDash] PID=$requestedPid → Geçerli veri bulunamadı');
    return -1;
  }

  Future<void> _readDTC() async {
    setState(() => _isReadingDTC = true);

    final dtcs = await _connectionManager.readDTCodes();

    if (mounted) {
      setState(() {
        _isReadingDTC = false;
        _dtcList = dtcs;
      });

      if (dtcs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('✅ Araçta herhangi bir arıza kodu bulunamadı.', style: TextStyle(color: Colors.white)),
          backgroundColor: Colors.green.shade800,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ));
      }
    }
  }

  Future<void> _clearDTC() async {
    setState(() => _isClearingDTC = true);

    final success = await _connectionManager.clearDTCodes();

    if (mounted) {
      setState(() {
        _isClearingDTC = false;
        if (success) _dtcList.clear(); // Temizlenince listeyi boşalt
      });

      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          success ? '✅ Arıza kodları temizlendi! Motor arıza ışığı söndürüldü.' : '❌ Arıza kodları temizlenemedi. Bağlantıyı kontrol edin.',
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: success ? Colors.green.shade800 : Colors.red.shade800,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMoto = widget.vehicleType == VehicleType.motosiklet;
    final double maxRpm = isMoto ? 14000 : 8000;
    final double dangerRpm = isMoto ? 12000 : 6000;
    final double maxSpeed = isMoto ? 300 : 240;
    final double dangerSpeed = isMoto ? 250 : 200;

    return Scaffold(
      appBar: AppBar(
        title: Text(isMoto ? 'Motosiklet Gösterge Paneli' : 'Otomobil Gösterge Paneli'),
        actions: [
          // Demo/Canlı badge
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _isDemoMode ? Colors.orange.withValues(alpha: 0.2) : Colors.greenAccent.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _isDemoMode ? Colors.orange : Colors.greenAccent, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 8, color: _isDemoMode ? Colors.orange : Colors.greenAccent),
                const SizedBox(width: 6),
                Text(
                  _isDemoMode ? 'DEMO' : 'CANLI',
                  style: TextStyle(
                    color: _isDemoMode ? Colors.orange : Colors.greenAccent,
                    fontSize: 12, fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Ana göstergeler (RPM + Hız)
            Row(
              children: [
                Expanded(
                  child: _buildGaugeCard(
                    title: 'RPM',
                    value: _rpm,
                    maxValue: maxRpm,
                    unit: '',
                    primaryColor: const Color(0xFF00E676),
                    dangerColor: Colors.redAccent,
                    dangerThreshold: dangerRpm,
                    icon: Icons.speed,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildGaugeCard(
                    title: 'HIZ',
                    value: _speed,
                    maxValue: maxSpeed,
                    unit: 'km/h',
                    primaryColor: const Color(0xFF00B0FF),
                    dangerColor: Colors.redAccent,
                    dangerThreshold: dangerSpeed,
                    icon: Icons.speed,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Küçük göstergeler
            Row(
              children: [
                Expanded(child: _buildMiniGauge(title: 'Motor Sıcaklığı', value: _coolantTemp, maxValue: 130, unit: '°C', color: _coolantTemp > 100 ? Colors.redAccent : const Color(0xFF00E676), icon: Icons.thermostat)),
                const SizedBox(width: 10),
                Expanded(child: _buildMiniGauge(title: 'Yakıt', value: _fuelLevel, maxValue: 100, unit: '%', color: _fuelLevel < 20 ? Colors.redAccent : const Color(0xFF00B0FF), icon: Icons.local_gas_station)),
                const SizedBox(width: 10),
                Expanded(child: _buildMiniGauge(title: 'Gaz Kelebeği', value: _throttle, maxValue: 100, unit: '%', color: Colors.orangeAccent, icon: Icons.air)),
              ],
            ),
            const SizedBox(height: 16),

            // Motor Yükü barı
            _buildProgressBar(title: 'Motor Yükü', value: _engineLoad, maxValue: 100, color: const Color(0xFF7C4DFF)),

            const SizedBox(height: 24),

            // Arıza Kodları (DTC) Kartı
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF151A26),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.3)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.orangeAccent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.build, color: Colors.orangeAccent, size: 24),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Arıza Taraması', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                            SizedBox(height: 4),
                            Text('Araçtaki mevcut arıza kodlarını okuyun (Örn: P0103)', style: TextStyle(color: Colors.grey, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_dtcList.isNotEmpty) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Bulunan Arızalar:', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _dtcList.map((dtc) => Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.redAccent,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(dtc, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            )).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _connectionManager.isConnected ? Colors.orangeAccent : Colors.grey.shade800,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: _isReadingDTC
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Icon(Icons.search, color: Colors.white),
                      label: Text(
                        _isReadingDTC ? 'Okunuyor...' : (_connectionManager.isConnected ? 'Arıza Kodlarını Oku' : 'OBD Bağlantısı Gerekli'),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                      onPressed: (_connectionManager.isConnected && !_isReadingDTC) ? _readDTC : null,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Clear DTC butonu
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF151A26),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.warning_amber, color: Colors.redAccent, size: 24),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Arıza Kodu Silme', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                            SizedBox(height: 4),
                            Text('Motor arıza ışığını söndürür ve tüm arıza kodlarını temizler', style: TextStyle(color: Colors.grey, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _connectionManager.isConnected ? Colors.redAccent : Colors.grey.shade800,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: _isClearingDTC
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Icon(Icons.delete_sweep, color: Colors.white),
                      label: Text(
                        _isClearingDTC ? 'Temizleniyor...' : (_connectionManager.isConnected ? 'Arıza Kodlarını Sil' : 'OBD Bağlantısı Gerekli'),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                      onPressed: (_connectionManager.isConnected && !_isClearingDTC) ? _clearDTC : null,
                    ),
                  ),
                ],
              ),
            ),

            // Demo modu notu
            if (_isDemoMode) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.orange, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Demo modu aktif. OBD2 cihazına bağlanarak gerçek araç verilerini görebilirsiniz.',
                        style: TextStyle(color: Colors.orange, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Ana gauge kartı (RPM ve Hız için)
  Widget _buildGaugeCard({
    required String title,
    required double value,
    required double maxValue,
    required String unit,
    required Color primaryColor,
    required Color dangerColor,
    required double dangerThreshold,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF151A26),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: primaryColor.withValues(alpha: 0.08), blurRadius: 20, spreadRadius: 2),
        ],
      ),
      child: Column(
        children: [
          // Başlık
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: primaryColor, size: 16),
              const SizedBox(width: 6),
              Text(title, style: TextStyle(color: primaryColor, fontSize: 13, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),

          // Gauge
          SizedBox(
            width: 140,
            height: 140,
            child: CustomPaint(
              painter: _GaugePainter(
                value: value,
                maxValue: maxValue,
                primaryColor: primaryColor,
                dangerColor: dangerColor,
                dangerThreshold: dangerThreshold,
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      value.toInt().toString(),
                      style: TextStyle(
                        color: value > dangerThreshold ? dangerColor : Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (unit.isNotEmpty)
                      Text(unit, style: TextStyle(color: Colors.grey.withValues(alpha: 0.7), fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Mini gösterge kartı
  Widget _buildMiniGauge({
    required String title,
    required double value,
    required double maxValue,
    required String unit,
    required Color color,
    required IconData icon,
  }) {
    final percentage = (value / maxValue).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF151A26),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          Text('${value.toInt()}$unit', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          // Dikey bar
          Container(
            width: double.infinity,
            height: 6,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(3),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: percentage,
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                  boxShadow: [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 6)],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(title, style: const TextStyle(color: Colors.grey, fontSize: 10), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  /// Yatay ilerleme barı
  Widget _buildProgressBar({
    required String title,
    required double value,
    required double maxValue,
    required Color color,
  }) {
    final percentage = (value / maxValue).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF151A26),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
              Text('${value.toInt()}%', style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            height: 10,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(5),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: percentage,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color.withValues(alpha: 0.7), color],
                  ),
                  borderRadius: BorderRadius.circular(5),
                  boxShadow: [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 8)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// CustomPaint ile cyberpunk temalı gauge çizimi
class _GaugePainter extends CustomPainter {
  final double value;
  final double maxValue;
  final Color primaryColor;
  final Color dangerColor;
  final double dangerThreshold;

  _GaugePainter({
    required this.value,
    required this.maxValue,
    required this.primaryColor,
    required this.dangerColor,
    required this.dangerThreshold,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2 - 8;

    // Başlangıç ve bitiş açıları (aşağıdan saat yönünde 270 derecelik yay)
    const startAngle = 135.0 * (pi / 180); // Sol alttan başla
    const sweepAngle = 270.0 * (pi / 180); // 270 derecelik yay

    // Arka plan yayı
    final bgPaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      bgPaint,
    );

    // Değer yayı
    final percentage = (value / maxValue).clamp(0.0, 1.0);
    final dangerPercentage = dangerThreshold / maxValue;
    final isInDanger = percentage > dangerPercentage;

    final valuePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;

    if (isInDanger) {
      // Tehlike bölgesinde renk geçişi
      valuePaint.shader = SweepGradient(
        startAngle: startAngle,
        endAngle: startAngle + sweepAngle * percentage,
        colors: [primaryColor, dangerColor],
        stops: [dangerPercentage / percentage, 1.0].map((s) => s.clamp(0.0, 1.0).toDouble()).toList(),
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    } else {
      valuePaint.color = primaryColor;
    }

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle * percentage,
      false,
      valuePaint,
    );

    // Glow efekti
    final glowPaint = Paint()
      ..color = (isInDanger ? dangerColor : primaryColor).withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle * percentage,
      false,
      glowPaint,
    );

    // İbre ucu noktası
    final needleAngle = startAngle + sweepAngle * percentage;
    final needleX = center.dx + radius * cos(needleAngle);
    final needleY = center.dy + radius * sin(needleAngle);

    final dotPaint = Paint()
      ..color = isInDanger ? dangerColor : primaryColor
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(needleX, needleY), 5, dotPaint);

    // Dot glow
    final dotGlowPaint = Paint()
      ..color = (isInDanger ? dangerColor : primaryColor).withValues(alpha: 0.4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    canvas.drawCircle(Offset(needleX, needleY), 8, dotGlowPaint);

    // Ölçek çizgileri
    for (int i = 0; i <= 10; i++) {
      final tickAngle = startAngle + (sweepAngle * i / 10);
      final isMajor = i % 2 == 0;
      final innerRadius = radius - (isMajor ? 16 : 10);

      final outerX = center.dx + radius * cos(tickAngle);
      final outerY = center.dy + radius * sin(tickAngle);
      final innerX = center.dx + innerRadius * cos(tickAngle);
      final innerY = center.dy + innerRadius * sin(tickAngle);

      final tickPaint = Paint()
        ..color = (i / 10 > dangerPercentage) ? dangerColor.withValues(alpha: 0.5) : Colors.white.withValues(alpha: isMajor ? 0.4 : 0.2)
        ..strokeWidth = isMajor ? 2 : 1
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(Offset(innerX, innerY), Offset(outerX, outerY), tickPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) {
    return oldDelegate.value != value;
  }
}
