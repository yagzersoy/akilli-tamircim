import 'package:flutter/material.dart';
import 'main.dart' show VehicleType;
import 'vehicle_selection_screen.dart';
import 'quick_scan_screen.dart';
import 'ai_assistant_chat_screen.dart';
import 'smart_mechanic_screen.dart';
import 'live_dashboard_screen.dart';
import 'garage_screen.dart';
import 'scan_history_screen.dart';
import 'connection_screen.dart';
import 'mechanic_guide_screen.dart';

// =========================================================================
// 1. ANA EKRAN (Dinamik Bağlantı Durumu ile)
// =========================================================================
class DiagnosticHomeScreen extends StatefulWidget {
  final VehicleType vehicleType;

  const DiagnosticHomeScreen({super.key, required this.vehicleType});

  @override
  State<DiagnosticHomeScreen> createState() => _DiagnosticHomeScreenState();
}

class _DiagnosticHomeScreenState extends State<DiagnosticHomeScreen> {
  bool isDeviceConnected = false; 

  @override
  Widget build(BuildContext context) {
    String vehicleName = widget.vehicleType == VehicleType.otomobil ? "Otomobil" : "Motosiklet";
    IconData vehicleIcon = widget.vehicleType == VehicleType.otomobil ? Icons.directions_car : Icons.two_wheeler;

    return Scaffold(
      drawer: Drawer(
        backgroundColor: const Color(0xFF151A26),
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(
                color: const Color(0xFF0A0E1A),
                border: Border(bottom: BorderSide(color: Colors.cyanAccent.withValues(alpha: 0.3))),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(Icons.settings_input_component, color: Colors.cyanAccent, size: 40),
                  SizedBox(height: 10),
                  Text("Ayarlar ve Seçenekler", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.star, color: Colors.amber),
              title: const Text("PRO Plana Geç (Çok Yakında)", style: TextStyle(color: Colors.amber)),
              onTap: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PRO plan entegrasyonu çok yakında!')));
              },
            ),
            ListTile(
              leading: const Icon(Icons.menu_book, color: Colors.cyanAccent),
              title: const Text("Tamirci Rehberi", style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const MechanicGuideScreen()));
              },
            ),
            const Divider(color: Colors.white24),
            ListTile(
              leading: const Icon(Icons.directions_car, color: Colors.white54),
              title: const Text("Araç Tipini Değiştir", style: TextStyle(color: Colors.white70)),
              onTap: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const VehicleSelectionScreen())),
            ),
          ],
        ),
      ),
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(vehicleIcon, color: Colors.cyanAccent, size: 24),
            const SizedBox(width: 10),
            Text("$vehicleName Modu", style: const TextStyle(fontSize: 16)),
          ],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Merhaba Kullanıcı", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                      SizedBox(height: 5),
                      Text("Tanılama için hazır", style: TextStyle(fontSize: 14, color: Colors.grey)),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(color: Color(0xFF007BFF), shape: BoxShape.circle),
                    child: const Icon(Icons.person, color: Colors.white, size: 28),
                  )
                ],
              ),
              const SizedBox(height: 40),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildActionCard(
                    context: context, icon: Icons.search, title: "Hızlı Tarama",
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => QuickScanScreen(vehicleType: widget.vehicleType))),
                  ),
                  _buildActionCard(
                    context: context, icon: Icons.smart_toy_outlined, title: "Yapay Zeka\nAsistanı",
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AiAssistantChatScreen(vehicleType: widget.vehicleType))),
                  ),
                  _buildActionCard(
                    context: context, icon: Icons.camera_alt_outlined, title: "Akıllı Tamirci",
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SmartMechanicScreen(vehicleType: widget.vehicleType))),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildActionCard(
                    context: context, icon: Icons.dashboard_outlined, title: "Canlı\nGöstergeler",
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LiveDashboardScreen(vehicleType: widget.vehicleType))),
                  ),
                  _buildActionCard(
                    context: context, icon: Icons.garage_outlined, title: "Garajım",
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => GarageScreen(vehicleType: widget.vehicleType))),
                  ),
                  _buildActionCard(
                    context: context, icon: Icons.history, title: "Geçmiş\nTaramalar",
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ScanHistoryScreen())),
                  ),
                ],
              ),
              const SizedBox(height: 40),

              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF151A26), borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: isDeviceConnected ? Colors.greenAccent.withValues(alpha: 0.5) : Colors.orangeAccent.withValues(alpha: 0.3), width: 1),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("OBD Bağlantı Durumu", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                        Icon(Icons.circle, color: isDeviceConnected ? Colors.greenAccent : Colors.orange, size: 12),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: isDeviceConnected ? Colors.greenAccent.withValues(alpha: 0.2) : Colors.orange.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)),
                          child: Icon(isDeviceConnected ? Icons.bluetooth_connected : Icons.bluetooth, color: isDeviceConnected ? Colors.greenAccent : Colors.orange, size: 28),
                        ),
                        const SizedBox(width: 15),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(isDeviceConnected ? "ELM327 Bağlı" : "Bağlantı Yok", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                            const SizedBox(height: 4),
                            Text(isDeviceConnected ? "Gerçek zamanlı veri akıyor" : "Cihaz bulunamadı", style: const TextStyle(fontSize: 14, color: Colors.grey)),
                          ],
                        )
                      ],
                    ),
                    const SizedBox(height: 25),
                    SizedBox(
                      width: double.infinity, height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isDeviceConnected ? Colors.redAccent.withValues(alpha: 0.8) : const Color(0xFF0088FF),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                        ),
                        onPressed: () async {
                          if (isDeviceConnected) {
                            setState(() => isDeviceConnected = false);
                          } else {
                            final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => const ConnectionScreen()));
                            if (result == true) setState(() => isDeviceConnected = true);
                          }
                        },
                        child: Text(isDeviceConnected ? "Bağlantıyı Kes" : "Cihaza Bağlan", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                    )
                  ],
                ),
              )
            ],
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildActionCard({required BuildContext context, required IconData icon, required String title, required VoidCallback onTap}) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 5), padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(color: const Color(0xFF151A26), borderRadius: BorderRadius.circular(20)),
          child: Column(
            children: [
              Icon(icon, color: const Color(0xFF007BFF), size: 32),
              const SizedBox(height: 12),
              Text(title, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
