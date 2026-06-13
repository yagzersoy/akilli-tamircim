import 'package:flutter/material.dart';
import 'ai_service.dart';
import 'smart_mechanic_screen.dart';
import 'main.dart' show VehicleType;
import 'freemium_config.dart';
import 'services/user_service.dart';
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool _isVipActive = FreemiumConfig.isProUser;

  Future<void> _toggleVipStatus() async {
    final newStatus = !_isVipActive;
    await FreemiumConfig.setProStatus(newStatus);
    setState(() => _isVipActive = newStatus);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isVipActive ? '👑 VIP Üyelik Aktifleştirildi!' : '❌ VIP Üyelik İptal Edildi.'),
          backgroundColor: _isVipActive ? Colors.green : Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
  bool _isGrantingPro = false;
  final TextEditingController _usernameController = TextEditingController();

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _grantProToUser() async {
    final name = _usernameController.text.trim();
    if (name.isEmpty) return;

    setState(() => _isGrantingPro = true);
    final success = await UserService().grantPremiumByName(name);
    setState(() => _isGrantingPro = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success ? '✅ $name artık PRO!' : '❌ Kullanıcı bulunamadı.'),
          backgroundColor: success ? Colors.green : Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      if (success) _usernameController.clear();
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      appBar: AppBar(
        title: const Text("Yönetim ve Test Paneli", style: TextStyle(color: Colors.orangeAccent)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.orangeAccent),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Üst Bilgi Kartı
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orangeAccent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.3)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.admin_panel_settings, color: Colors.orangeAccent, size: 40),
                    SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("Geliştirici Modu", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                          SizedBox(height: 4),
                          Text("Bu panel üzerinden üyelikleri yönetebilir ve sahte arızalarla AR Hologram yeteneklerini OBD cihazı olmadan test edebilirsiniz.", style: TextStyle(color: Colors.white70, fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              // Üyelik Modülü
              const Text("Kullanıcı Yönetimi", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: _isVipActive 
                        ? [Colors.purple.withValues(alpha: 0.2), Colors.blue.withValues(alpha: 0.2)]
                        : [Colors.white10, Colors.white10],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _isVipActive ? Colors.purpleAccent.withValues(alpha: 0.5) : Colors.white24),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _isVipActive ? Colors.purpleAccent.withValues(alpha: 0.2) : Colors.white12,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.workspace_premium, color: _isVipActive ? Colors.purpleAccent : Colors.white54, size: 30),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("Mevcut Plan: ${_isVipActive ? 'PRO / VIP' : 'Ücretsiz'}", style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                          Text("Tüm özellikleri ve limitsiz AI sorgularını açar.", style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12)),
                        ],
                      ),
                    ),
                    Switch(
                      value: _isVipActive,
                      onChanged: (val) => _toggleVipStatus(),
                      activeThumbColor: Colors.purpleAccent,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),
              const Text("İsme Göre PRO Yetkisi Ver", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _usernameController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: "Kullanıcı Adı Girin...",
                        hintStyle: const TextStyle(color: Colors.white54),
                        filled: true,
                        fillColor: Colors.white10,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purpleAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: _isGrantingPro
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.star, color: Colors.white, size: 20),
                    label: const Text("PRO Ver", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    onPressed: _isGrantingPro ? null : _grantProToUser,
                  ),
                ],
              ),
              const SizedBox(height: 40),

              // Hologram Test Modülü
              const Text("Hologram ve AR Senaryoları", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              
              _buildTestCard(
                context: context,
                title: "🚨 Patlak Lastik Algılandı!",
                subtitle: "Patlak lastik tamir rehberi — Hologram video ile adım adım yönlendirme.",
                icon: Icons.tire_repair,
                guide: _createMockTireGuide(),
              ),
              const SizedBox(height: 16),
              _buildTestCard(
                context: context,
                title: "🛢️ Motor Yağ Eksiltme Uyarısı",
                subtitle: "Yağ tüketimi teşhisi — Hologram video ile adım adım yönlendirme.",
                icon: Icons.oil_barrel,
                guide: _createMockOilGuide(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTestCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required ARRepairGuide guide,
  }) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SmartMechanicScreen(
              vehicleType: VehicleType.otomobil,
              initialGuide: guide,
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF151A26),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.cyanAccent.withValues(alpha: 0.3)),
          boxShadow: [
            BoxShadow(
              color: Colors.cyanAccent.withValues(alpha: 0.05),
              blurRadius: 10,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.cyanAccent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: Colors.cyanAccent, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.play_circle_fill, color: Colors.cyanAccent, size: 32),
          ],
        ),
      ),
    );
  }

  // --- MOCK GUIDES WITH REALISTIC VIDEOS ---

  ARRepairGuide _createMockTireGuide() {
    return ARRepairGuide(
      partName: "Sol Ön Lastik",
      partDescription: "Aracın yola temasını sağlayan ve sürüş güvenliği için en önemli parçalardan biridir.",
      condition: "Yırtık/Patlak (Basınç kaybetmiş)",
      possibleIssues: ["Çivi batması", "Yanak yırtılması", "Sibop arızası"],
      estimatedCost: "250 TL (Yama) - 2500 TL (Yeni)",
      difficulty: "Kolay",
      safetyNotes: [
        "Aracı düz ve güvenli bir zemine çekin.",
        "El frenini sıkıca çekin ve dörtlü flaşörleri yakın."
      ],
      repairSteps: [
        const ARRepairStep(
          step: 1,
          title: "Güvenlik Önlemleri",
          description: "Aracın arkasına reflektör yerleştirin. Yedek lastiği ve krikoyu bagajdan çıkarın.",
          warning: "Trafik akış yönünde durmamaya özen gösterin.",
          videoAsset: "assets/videos/bana_patlak_lastik_seneryosund.mp4",
        ),
        const ARRepairStep(
          step: 2,
          title: "Kriko Yerleşimi ve Araç Kaldırma",
          description: "Krikoyu aracın sol ön tekerleğinin hemen arkasındaki şasi (kaldırma) noktasına yerleştirin. Aracı güvenli yüksekliğe kaldırın.",
          warning: "Krikoyu plastik marşpiyele değil, metal şasiye oturttuğunuzdan emin olun.",
          videoAsset: "assets/videos/bana_patlak_lastik_seneryosund.mp4",
        ),
        const ARRepairStep(
          step: 3,
          title: "Bijonların Sökülmesi",
          description: "Tekerlek bijonlarını tamamen söküp patlak lastiği çıkarın.",
          warning: null,
          videoAsset: "assets/videos/bana_patlak_lastik_seneryosund.mp4",
        ),
      ],
    );
  }



  ARRepairGuide _createMockOilGuide() {
    return ARRepairGuide(
      partName: "Motor Yağı Sistemi",
      partDescription: "Motorun iç parçalarını yağlayarak sürtünmeyi azaltan ve motoru soğutan hayati sistemdir.",
      condition: "Yağ Seviyesi Düşük / Aşırı Tüketim",
      possibleIssues: [
        "Piston segmanı aşınması",
        "Supap keçesi sertleşmesi",
        "Karter contası sızıntısı",
        "Turbo yağ kaçağı",
      ],
      estimatedCost: "500 TL (Yağ değişimi) - 15.000 TL (Üst revizyon)",
      difficulty: "Orta",
      safetyNotes: [
        "Motor sıcakken yağ kapağını açmayın, ciddi yanık riski vardır.",
        "Atık yağı doğaya dökmeyin, geri dönüşüm noktasına teslim edin.",
      ],
      repairSteps: [
        const ARRepairStep(
          step: 1,
          title: "Yağ Seviye Kontrolü",
          description: "Aracı düz zemine park edin, motoru durdurup 5 dakika bekleyin. Yağ çubuğunu çıkarın, silin ve tekrar takıp seviyeyi kontrol edin. MIN çizgisinin altındaysa acil yağ ikmali gerekir.",
          warning: "Motor çalışırken yağ çubuğuna dokunmayın.",
          videoAsset: "assets/videos/bana_yag_eksilten_bi_arabanin.mp4",
        ),
        const ARRepairStep(
          step: 2,
          title: "Egzoz Duman Kontrolü",
          description: "Motoru çalıştırın ve egzozdan çıkan dumanı gözlemleyin. Mavimsi duman yağ yanması, beyaz duman su/antifriz karışımı anlamına gelir. Duman rengi arızanın kaynağını belirler.",
          warning: "Egzoz gazı solumayın, açık alanda kontrol edin.",
          videoAsset: "assets/videos/bana_yag_eksilten_bi_arabanin.mp4",
        ),
        const ARRepairStep(
          step: 3,
          title: "Alt Karter ve Conta Kontrolü",
          description: "Aracın altına bakarak karter bölgesinde yağ sızıntısı olup olmadığını kontrol edin. Conta birleşim yerlerinde ıslak veya yağlı bölgeler sızıntı işaretidir.",
          warning: "Aracı kesinlikle kriko üzerindeyken altına girmeyin, sehpa kullanın.",
          videoAsset: "assets/videos/bana_yag_eksilten_bi_arabanin.mp4",
        ),
      ],
    );
  }
}
