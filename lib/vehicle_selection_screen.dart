import 'package:flutter/material.dart';
import 'main.dart' show VehicleType;
import 'role_selection_screen.dart';
import 'diagnostic_home_screen.dart';

// =========================================================================
// 0. İLK GİRİŞ VE ARAÇ SEÇİM EKRANI
// =========================================================================
class VehicleSelectionScreen extends StatelessWidget {
  const VehicleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white54),
          onPressed: () => Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const RoleSelectionScreen()),
          ),
        ),
        title: const Text("Araç Tipi Seçimi", style: TextStyle(fontSize: 18)),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Şık Logo Alanı
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF151A26),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: Colors.cyanAccent.withValues(alpha: 0.2), blurRadius: 30, spreadRadius: 10),
                    ]
                  ),
                  child: const Icon(Icons.settings_input_component, size: 80, color: Colors.cyanAccent),
                ),
                const SizedBox(height: 20),
                const Text("AKILLI TAMİR", style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 2)),
                const Text("ASİSTANIM", style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: Colors.cyanAccent, letterSpacing: 2)),
                const SizedBox(height: 10),
                const Text("Yapay Zeka Destekli Araç Asistanınıza Hoş Geldiniz", style: TextStyle(color: Colors.grey, fontSize: 14), textAlign: TextAlign.center),
                
                const SizedBox(height: 60),
                const Text("Lütfen Tanılama Yapılacak Araç Tipini Seçin", style: TextStyle(color: Colors.white70, fontSize: 14)),
                const SizedBox(height: 20),

                // Seçim Butonları
                Row(
                  children: [
                    _buildSelectionCard(
                      context, 
                      icon: Icons.directions_car, 
                      title: "Otomobil", 
                      type: VehicleType.otomobil,
                      color: const Color(0xFF007BFF)
                    ),
                    const SizedBox(width: 20),
                    _buildSelectionCard(
                      context, 
                      icon: Icons.two_wheeler, 
                      title: "Motosiklet", 
                      type: VehicleType.motosiklet,
                      color: Colors.orangeAccent
                    ),
                  ],
                )
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

  Widget _buildSelectionCard(BuildContext context, {required IconData icon, required String title, required VehicleType type, required Color color}) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => DiagnosticHomeScreen(vehicleType: type)));
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 30),
          decoration: BoxDecoration(
            color: const Color(0xFF151A26),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.5), width: 2),
          ),
          child: Column(
            children: [
              Icon(icon, size: 60, color: color),
              const SizedBox(height: 15),
              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}
