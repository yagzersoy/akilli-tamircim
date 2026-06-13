import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class MechanicGuideScreen extends StatelessWidget {
  const MechanicGuideScreen({super.key});

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      debugPrint("URL açılamadı: $url");
    }
  }

  Widget _buildGuideCard(BuildContext context, String title, String subtitle, String url, IconData icon) {
    return Card(
      color: const Color(0xFF151A26),
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 4,
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.cyanAccent.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Colors.cyanAccent, size: 28),
        ),
        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13)),
        ),
        trailing: const Icon(Icons.open_in_new, color: Colors.white54),
        onTap: () => _launchUrl(url),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      appBar: AppBar(
        title: const Text("Tamirci Rehberi", style: TextStyle(color: Colors.cyanAccent)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.cyanAccent),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              "Araç Bakım & Tamir Kılavuzları",
              style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              "Aşağıdaki bağlantılar üzerinden aracınızla ilgili en güvenilir bilgilere hızlıca ulaşabilirsiniz.",
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 14),
            ),
            const SizedBox(height: 30),

            _buildGuideCard(
              context,
              "Lastik Basıncı Ne Olmalı?",
              "Aracınızın lastik hava basınç değerlerini ve ne zaman kontrol etmeniz gerektiğini öğrenin.",
              "https://www.michelin.com.tr/auto/tavsiyeler/lastik-bakimi/lastik-basinci",
              Icons.tire_repair,
            ),
            _buildGuideCard(
              context,
              "Motor Yağı Seçimi ve Değişimi",
              "Aracınıza uygun motor yağını nasıl seçeceğinizi ve ne zaman değiştireceğinizi öğrenin.",
              "https://www.castrol.com/tr_tr/turkey/home/car-engine-oil-and-fluids/engine-oils/engine-oil-faqs.html",
              Icons.oil_barrel,
            ),
            _buildGuideCard(
              context,
              "Akü Bakımı ve Ömrü",
              "Akü ömrünü uzatmanın yolları ve akü bittiğinde yapılması gerekenler.",
              "https://www.mutlu.com.tr/aku-bakimi",
              Icons.battery_charging_full,
            ),
            _buildGuideCard(
              context,
              "Periyodik Bakım Cetveli",
              "10.000, 60.000 ve 120.000 km bakımlarında neler değişmeli?",
              "https://www.arabam.com/blog/danisman/periyodik-bakim-nedir-neler-yapilir/",
              Icons.build_circle,
            ),
          ],
        ),
      ),
    );
  }
}
