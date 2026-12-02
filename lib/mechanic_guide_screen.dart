import 'package:flutter/material.dart';

class MechanicGuideScreen extends StatefulWidget {
  const MechanicGuideScreen({super.key});

  @override
  State<MechanicGuideScreen> createState() => _MechanicGuideScreenState();
}

class _MechanicGuideScreenState extends State<MechanicGuideScreen> {
  // Girdi değişkenleri
  int _selectedProfile = 55; // Yanak oranı (profil)
  int _selectedRimSize = 16; // Jant ölçüsü (inch)
  bool _isLoaded = false; // Yük durumu

  // Profil ve jant seçenekleri
  final List<int> _profileOptions = [30, 35, 40, 45, 50, 55, 60, 65, 70, 75, 80];
  final List<int> _rimOptions = [13, 14, 15, 16, 17, 18, 19, 20, 21, 22];

  /// Temel basınç hesaplama (jant + profil etkisi)
  double _calculateBasePressure() {
    double basePsi = 32.0;

    // Jant çapına göre değişim
    if (_selectedRimSize >= 19) {
      basePsi += 3.0;
    } else if (_selectedRimSize >= 17) {
      basePsi += 1.5;
    } else if (_selectedRimSize <= 14) {
      basePsi -= 2.0;
    }

    // Yanak oranına (profil) göre değişim
    if (_selectedProfile <= 40) {
      basePsi += 2.5;
    } else if (_selectedProfile <= 50) {
      basePsi += 1.0;
    } else if (_selectedProfile >= 65) {
      basePsi -= 1.0;
    }

    return basePsi;
  }

  /// Ön lastik basıncı (PSI)
  double get _frontPsi {
    double base = _calculateBasePressure();
    if (_isLoaded) base += 2.0;
    return base;
  }

  /// Arka lastik basıncı (PSI)
  double get _rearPsi {
    double base = _calculateBasePressure();
    if (_isLoaded) base += 4.0;
    return base;
  }

  /// PSI -> Bar dönüşümü
  double _psiToBar(double psi) => psi * 0.0689476;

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
            // Başlık
            const Text(
              "Lastik Basıncı Hesaplayıcı",
              style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              "Lastik ölçülerinize göre önerilen hava basıncını hesaplayın.",
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 14),
            ),
            const SizedBox(height: 28),

            // ───────── Girdi Kartı ─────────
            Card(
              color: const Color(0xFF151A26),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                  // Yanak Oranı
                  _buildDropdownRow(
                    icon: Icons.height,
                    label: "Yanak Oranı (Profil)",
                    value: _selectedProfile,
                    items: _profileOptions,
                    onChanged: (val) => setState(() => _selectedProfile = val!),
                  ),
                  const SizedBox(height: 18),
                  Divider(color: Colors.white.withValues(alpha: 0.08)),
                  const SizedBox(height: 18),

                  // Jant Ölçüsü
                  _buildDropdownRow(
                    icon: Icons.tire_repair,
                    label: "Jant Ölçüsü (İnch)",
                    value: _selectedRimSize,
                    items: _rimOptions,
                    suffix: "\"",
                    onChanged: (val) => setState(() => _selectedRimSize = val!),
                  ),
                  const SizedBox(height: 18),
                  Divider(color: Colors.white.withValues(alpha: 0.08)),
                  const SizedBox(height: 14),

                  // Yük Durumu
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.cyanAccent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          _isLoaded ? Icons.luggage : Icons.directions_car,
                          color: Colors.cyanAccent,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("Yük Durumu", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
                            const SizedBox(height: 2),
                            Text(
                              _isLoaded ? "Araç yüklü / dolu" : "Normal (boş)",
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _isLoaded,
                        activeThumbColor: Colors.cyanAccent,
                        inactiveThumbColor: Colors.white54,
                        inactiveTrackColor: Colors.white.withValues(alpha: 0.15),
                        onChanged: (val) => setState(() => _isLoaded = val),
                      ),
                    ],
                  ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 28),

            // ───────── Sonuç Kartları ─────────
            Row(
              children: [
                Expanded(
                  child: _buildResultCard(
                    title: "ÖN LASTİK",
                    psi: _frontPsi,
                    bar: _psiToBar(_frontPsi),
                    icon: Icons.arrow_upward_rounded,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _buildResultCard(
                    title: "ARKA LASTİK",
                    psi: _rearPsi,
                    bar: _psiToBar(_rearPsi),
                    icon: Icons.arrow_downward_rounded,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 28),

            // ───────── Bilgi Notu ─────────
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.25)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(Icons.info_outline, color: Colors.amber.withValues(alpha: 0.8), size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      "Not: Bu değerler standart binek araçlar için tahmini önerilerdir. "
                      "Kesin bilgi için aracınızın kapı eşiğindeki veya yakıt kapağındaki üretici etiketini kontrol edin.",
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ───────── Yardımcı Widget'lar ─────────

  /// Dropdown satırı oluşturur
  Widget _buildDropdownRow({
    required IconData icon,
    required String label,
    required int value,
    required List<int> items,
    String suffix = "",
    required ValueChanged<int?> onChanged,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.cyanAccent.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.cyanAccent, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.cyanAccent.withValues(alpha: 0.3)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: value,
              dropdownColor: const Color(0xFF1A2035),
              style: const TextStyle(color: Colors.cyanAccent, fontSize: 15, fontWeight: FontWeight.bold),
              icon: const Icon(Icons.arrow_drop_down, color: Colors.cyanAccent, size: 20),
              items: items.map((e) => DropdownMenuItem(value: e, child: Text("$e$suffix"))).toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  /// Sonuç kartı oluşturur
  Widget _buildResultCard({
    required String title,
    required double psi,
    required double bar,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.cyanAccent.withValues(alpha: 0.12),
            const Color(0xFF151A26),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.cyanAccent.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.cyanAccent.withValues(alpha: 0.7), size: 16),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            "${psi.toStringAsFixed(1)} PSI",
            style: const TextStyle(
              color: Colors.cyanAccent,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              "${bar.toStringAsFixed(1)} Bar",
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
