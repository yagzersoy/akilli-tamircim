import 'package:flutter/material.dart';
import 'main.dart' show VehicleType;
import 'ai_service.dart';
import 'scan_history_service.dart';
import 'obd_connection_manager.dart';
import 'connection_screen.dart';

// =========================================================================
// 2. HIZLI TARAMA EKRANI (Otomobil / Motosiklet Verileri Dinamik)
// =========================================================================
class QuickScanScreen extends StatefulWidget {
  final VehicleType vehicleType;
  const QuickScanScreen({super.key, required this.vehicleType});

  @override
  State<QuickScanScreen> createState() => _QuickScanScreenState();
}

class _QuickScanScreenState extends State<QuickScanScreen> {
  final AiService _aiService = AiService();
  
  String? selectedMake;
  String? selectedModel;
  String? selectedYear;
  
  bool _isLoading = false;
  bool showResults = false;
  List<ChronicIssue> _issues = [];
  String? _errorMessage;

  // ═══════════════════════════════════════════════════════════════
  //  TÜRKİYE PAZARI — OTOMOBİL VERİLERİ
  // ═══════════════════════════════════════════════════════════════
  final List<String> carMakes = [
    'Fiat', 'Renault', 'Ford', 'Toyota', 'Volkswagen', 'BMW', 'Mercedes-Benz',
    'Audi', 'Hyundai', 'Kia', 'Opel', 'Peugeot', 'Citroen', 'Dacia', 'Skoda',
    'Seat', 'Nissan', 'Honda', 'Volvo', 'Chevrolet', 'Mitsubishi', 'Mazda',
    'Suzuki', 'Tofaş', 'Togg', 'Chery', 'MG', 'Cupra',
  ];
  final Map<String, List<String>> carModels = {
    'Fiat': ['Egea Sedan', 'Egea HB', 'Egea Cross', 'Fiorino', 'Doblo', '500', '500X', 'Punto', 'Linea', 'Tipo', 'Panda', 'Bravo', 'Palio'],
    'Renault': ['Clio', 'Megane', 'Symbol', 'Kadjar', 'Captur', 'Taliant', 'Austral', 'Fluence', 'Laguna', 'Scenic', 'Kangoo', 'Latitude'],
    'Ford': ['Focus', 'Fiesta', 'Courier', 'Kuga', 'Puma', 'EcoSport', 'Mondeo', 'C-Max', 'S-Max', 'Ranger', 'Transit', 'Connect'],
    'Toyota': ['Corolla', 'Yaris', 'Yaris Cross', 'C-HR', 'RAV4', 'Auris', 'Camry', 'Land Cruiser', 'Hilux', 'Proace City', 'Supra', 'Aygo'],
    'Volkswagen': ['Golf', 'Polo', 'Passat', 'Tiguan', 'T-Roc', 'T-Cross', 'Caddy', 'Jetta', 'Arteon', 'Touareg', 'Taigo', 'ID.4', 'ID.3'],
    'BMW': ['1 Serisi', '2 Serisi', '3 Serisi', '4 Serisi', '5 Serisi', '7 Serisi', 'X1', 'X3', 'X5', 'X6', 'X7', 'iX3', 'i4'],
    'Mercedes-Benz': ['A Serisi', 'B Serisi', 'C Serisi', 'E Serisi', 'S Serisi', 'CLA', 'GLA', 'GLB', 'GLC', 'GLE', 'GLS', 'Vito', 'Sprinter'],
    'Audi': ['A1', 'A3', 'A4', 'A5', 'A6', 'A8', 'Q2', 'Q3', 'Q5', 'Q7', 'Q8', 'e-tron', 'TT'],
    'Hyundai': ['i10', 'i20', 'i30', 'Elantra', 'Tucson', 'Kona', 'Bayon', 'Santa Fe', 'Accent', 'Ioniq 5', 'Staria'],
    'Kia': ['Picanto', 'Rio', 'Ceed', 'XCeed', 'Sportage', 'Stonic', 'Sorento', 'Niro', 'EV6', 'Carnival', 'Proceed'],
    'Opel': ['Corsa', 'Astra', 'Insignia', 'Mokka', 'Crossland', 'Grandland', 'Combo', 'Vivaro', 'Zafira', 'Meriva'],
    'Peugeot': ['208', '308', '3008', '2008', '5008', '508', 'Partner', 'Rifter', '301', '207', '206', '407'],
    'Citroen': ['C3', 'C4', 'C5 Aircross', 'C-Elysee', 'Berlingo', 'C4 Cactus', 'C1', 'C4 Picasso', 'Jumpy', 'Nemo'],
    'Dacia': ['Sandero', 'Duster', 'Logan', 'Jogger', 'Spring', 'Dokker', 'Lodgy', 'Stepway'],
    'Skoda': ['Fabia', 'Octavia', 'Superb', 'Karoq', 'Kodiaq', 'Kamiq', 'Scala', 'Rapid', 'Yeti', 'Citigo'],
    'Seat': ['Ibiza', 'Leon', 'Arona', 'Ateca', 'Tarraco', 'Alhambra', 'Toledo', 'Mii'],
    'Nissan': ['Qashqai', 'Juke', 'X-Trail', 'Micra', 'Navara', 'Note', 'Pulsar', 'Leaf', 'Pathfinder'],
    'Honda': ['Civic', 'HR-V', 'CR-V', 'Jazz', 'City', 'Accord', 'ZR-V', 'e:Ny1'],
    'Volvo': ['S60', 'S90', 'V40', 'V60', 'XC40', 'XC60', 'XC90', 'C40', 'V90'],
    'Chevrolet': ['Aveo', 'Cruze', 'Captiva', 'Spark', 'Lacetti', 'Trax'],
    'Mitsubishi': ['L200', 'ASX', 'Outlander', 'Eclipse Cross', 'Colt', 'Lancer', 'Pajero'],
    'Mazda': ['3', '6', 'CX-3', 'CX-5', 'CX-30', 'CX-60', 'MX-5', 'MX-30'],
    'Suzuki': ['Vitara', 'S-Cross', 'Swift', 'Jimny', 'Ignis', 'Baleno', 'Across'],
    'Tofaş': ['Şahin', 'Doğan', 'Kartal', 'Murat 131', 'Serçe', 'Uno'],
    'Togg': ['T10X', 'T10F', 'T10S'],
    'Chery': ['Tiggo 4 Pro', 'Tiggo 7 Pro', 'Tiggo 8 Pro', 'Arrizo 6', 'Omoda 5'],
    'MG': ['ZS', 'HS', 'MG4', 'MG5', 'Marvel R'],
    'Cupra': ['Formentor', 'Leon', 'Born', 'Ateca', 'Tavascan'],
  };

  // ═══════════════════════════════════════════════════════════════
  //  TÜRKİYE PAZARI — MOTOSİKLET VERİLERİ
  // ═══════════════════════════════════════════════════════════════
  final List<String> motoMakes = [
    'Yamaha', 'Honda', 'Kawasaki', 'Suzuki', 'KTM', 'Ducati',
    'BMW', 'Bajaj', 'CF Moto', 'TVS', 'Kuba', 'Mondial',
    'Benelli', 'Aprilia', 'Harley-Davidson', 'Royal Enfield',
  ];
  final Map<String, List<String>> motoModels = {
    'Yamaha': ['MT-07', 'MT-09', 'MT-15', 'YZF-R1', 'YZF-R3', 'YZF-R6', 'YZF-R15', 'Tracer 900', 'Tracer 700', 'NMAX 125', 'NMAX 155', 'XMAX 300', 'TMAX', 'XSR 700', 'Tenere 700', 'Ray ZR'],
    'Honda': ['CBR650R', 'CBR500R', 'CBR250R', 'CB500F', 'CB500X', 'Africa Twin', 'Forza 350', 'PCX 125', 'SH125i', 'Dio', 'ADV 150', 'X-ADV', 'NC750X', 'Rebel 500'],
    'Kawasaki': ['Ninja 400', 'Ninja 650', 'Ninja ZX-6R', 'Ninja ZX-10R', 'Z400', 'Z650', 'Z900', 'Z H2', 'Versys 650', 'Versys 1000', 'Vulcan S', 'KLX 250'],
    'Suzuki': ['GSX-R600', 'GSX-R750', 'GSX-R1000', 'GSX-S750', 'GSX-S1000', 'V-Strom 650', 'V-Strom 1050', 'SV650', 'Hayabusa', 'Burgman 400', 'Address 125'],
    'KTM': ['Duke 125', 'Duke 200', 'Duke 390', 'Duke 790', 'Duke 890', 'RC 125', 'RC 390', 'Adventure 390', 'Adventure 890', '1290 Super Duke', '1290 Super Adventure'],
    'Ducati': ['Monster', 'Monster 937', 'Panigale V2', 'Panigale V4', 'Scrambler', 'Multistrada V4', 'Diavel', 'Hypermotard', 'DesertX', 'Streetfighter V4'],
    'BMW': ['G 310 R', 'G 310 GS', 'F 900 R', 'F 900 XR', 'F 850 GS', 'R 1250 GS', 'R 1250 RT', 'S 1000 RR', 'S 1000 XR', 'R NineT', 'C 400 X'],
    'Bajaj': ['Pulsar NS200', 'Pulsar 200', 'Pulsar RS200', 'Dominar 400', 'Avenger 220', 'Platina', 'CT 125', 'Discover 150'],
    'CF Moto': ['250NK', '300NK', '400NK', '650NK', '650MT', '700CL-X', '800MT', 'Papio', 'SR-250', '300SR'],
    'TVS': ['Apache RTR 200', 'Apache RTR 160', 'Apache RR 310', 'Ntorq 125', 'Jupiter 125', 'Raider 125', 'Star City'],
    'Kuba': ['Superlight 200', 'CG 100', 'Trendy 125', 'RX9 250', 'Asya 150', 'Viper 150'],
    'Mondial': ['RX3 250', 'KT 250', 'SMX 250', 'Drift 125', 'Venture 150', 'MH Naked 250'],
    'Benelli': ['TNT 135', 'TNT 250', 'TNT 302S', 'Leoncino 500', 'TRK 502', 'TRK 502X', 'Imperiale 400', '752S'],
    'Aprilia': ['RS 125', 'RS 660', 'Tuono 660', 'RSV4', 'Tuono V4', 'SR GT 200', 'SR Max'],
    'Harley-Davidson': ['Iron 883', 'Sportster S', 'Fat Bob', 'Street Bob', 'Road King', 'Road Glide', 'Pan America', 'Nightster', 'Breakout'],
    'Royal Enfield': ['Classic 350', 'Meteor 350', 'Hunter 350', 'Himalayan', 'Continental GT 650', 'Interceptor 650', 'Super Meteor 650'],
  };

  final List<String> years = List.generate(30, (index) => (2026 - index).toString());

  void _openVideoDialog(String title) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF151A26), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(children: [Icon(Icons.play_circle_fill, color: Colors.redAccent, size: 30), SizedBox(width: 10), Text("YouTube'da Aç", style: TextStyle(color: Colors.white, fontSize: 18))]),
          content: Text("'$title' sorununun çözüm videosu YouTube'da açılacaktır. Devam edilsin mi?", style: const TextStyle(color: Colors.white70)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("İptal", style: TextStyle(color: Colors.grey))),
            ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent), onPressed: () => Navigator.pop(context), child: const Text("Videoyu İzle", style: TextStyle(color: Colors.white))),
          ],
        );
      },
    );
  }

  Future<void> _startScan() async {
    if (selectedMake == null || selectedModel == null || selectedYear == null) return;
    
    setState(() {
      _isLoading = true;
      showResults = false;
      _errorMessage = null;
    });

    try {
      bool isMoto = widget.vehicleType == VehicleType.motosiklet;
      final issues = await _aiService.fetchChronicIssues(
        make: selectedMake!,
        model: selectedModel!,
        year: selectedYear!,
        isMotorcycle: isMoto,
      );
      
      setState(() {
        _issues = issues;
        showResults = true;
        _isLoading = false;
      });

      // Tarama geçmişine kaydet
      await ScanHistoryService.saveScan(
        make: selectedMake!,
        model: selectedModel!,
        year: selectedYear!,
        isMotorcycle: isMoto,
        issues: issues,
      );
    } catch (e) {
      setState(() {
        _errorMessage = 'Veriler çekilirken bir hata oluştu. Lütfen tekrar deneyin.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isMoto = widget.vehicleType == VehicleType.motosiklet;
    List<String> currentMakes = isMoto ? motoMakes : carMakes;
    Map<String, List<String>> currentModels = isMoto ? motoModels : carModels;

    return Scaffold(
      appBar: AppBar(title: Text(isMoto ? "Motosiklet Taraması" : "Otomobil Taraması")),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Bilgilendirme kartı
            Container(
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [const Color(0xFF007BFF).withValues(alpha: 0.12), const Color(0xFF00C6FF).withValues(alpha: 0.06)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF007BFF).withValues(alpha: 0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF007BFF).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.info_outline, color: Color(0xFF007BFF), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Nasıl Çalışır?",
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Bu alanda araçların marka ve modellerine göre kronik sorunlar internet ortamından (forum, şikayet siteleri) toplanarak yapay zeka tarafından analiz edilmektedir. Sonuçlar gerçek kullanıcı deneyimlerine dayanır.",
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Text("${isMoto ? 'Motosiklet' : 'Araç'} Bilgilerinizi Girin", style: const TextStyle(fontSize: 16, color: Colors.grey)),
            const SizedBox(height: 20),
            
            _buildDropdown(hint: "Marka Seçin", value: selectedMake, items: currentMakes, onChanged: (val) => setState(() { selectedMake = val; selectedModel = null; showResults = false; })),
            const SizedBox(height: 15),
            _buildDropdown(hint: "Model Seçin", value: selectedModel, items: selectedMake != null ? currentModels[selectedMake]! : [], onChanged: (val) => setState(() { selectedModel = val; showResults = false; })),
            const SizedBox(height: 15),
            _buildDropdown(hint: "Yıl Seçin", value: selectedYear, items: years, onChanged: (val) => setState(() { selectedYear = val; showResults = false; })),
            const SizedBox(height: 25),

            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF007BFF), padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
              onPressed: _isLoading ? null : _startScan,
              child: _isLoading 
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text("Yapay Zeka ile Taramayı Başlat", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
            ),
            const SizedBox(height: 20),

            if (_errorMessage != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.redAccent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                child: Text(_errorMessage!, style: const TextStyle(color: Colors.redAccent)),
              ),

            if (showResults && _issues.isNotEmpty)
              Expanded(
                child: ListView(
                  children: [
                    const Text("Kronik Arızalar ve Çözümler (AI)", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                    const SizedBox(height: 10),
                    
                    ..._issues.map((issue) => _buildIssueCard(issue)),
                    
                    const SizedBox(height: 20),
                    _buildObdStatusCard(),
                  ],
                ),
              )
          ],
        ),
      ),
    );
  }

  Widget _buildDropdown({required String hint, required String? value, required List<String> items, required Function(String?) onChanged}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15), decoration: BoxDecoration(color: const Color(0xFF151A26), borderRadius: BorderRadius.circular(15)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true, dropdownColor: const Color(0xFF151A26),
          hint: Text(hint, style: const TextStyle(color: Colors.grey)), value: value, style: const TextStyle(color: Colors.white, fontSize: 16),
          icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white),
          items: items.map((String item) { return DropdownMenuItem<String>(value: item, child: Text(item)); }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildIssueCard(ChronicIssue issue) {
    Color iconColor = issue.severity == 'yüksek' ? Colors.redAccent : 
                      (issue.severity == 'orta' ? Colors.orange : Colors.yellow);
    IconData icon = issue.severity == 'yüksek' ? Icons.warning : Icons.warning_amber_rounded;
                      
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8), padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF151A26), 
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: iconColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: iconColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: iconColor, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(issue.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                    if (issue.dtcCode != null && issue.dtcCode!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text("DTC: ${issue.dtcCode}", style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 13)),
                      ),
                  ],
                ),
              ),
              IconButton(icon: const Icon(Icons.play_circle_fill, color: Colors.redAccent, size: 28), onPressed: () => _openVideoDialog(issue.title), padding: EdgeInsets.zero, constraints: const BoxConstraints())
            ],
          ),
          const SizedBox(height: 12),
          Text(issue.description, style: const TextStyle(fontSize: 14, color: Colors.white70)),
          
          if (issue.symptoms != null && issue.symptoms!.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text("Belirtiler:", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 4),
            ...issue.symptoms!.map((s) => Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                children: [
                  const Icon(Icons.arrow_right, color: Colors.orangeAccent, size: 16),
                  Expanded(child: Text(s, style: const TextStyle(color: Colors.white54, fontSize: 13))),
                ],
              ),
            )),
          ],

          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.greenAccent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.build, color: Colors.greenAccent, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(issue.solution, style: const TextStyle(fontSize: 13, color: Colors.greenAccent))),
              ],
            ),
          ),

          if ((issue.estimatedCost != null && issue.estimatedCost!.isNotEmpty) || (issue.repairTime != null && issue.repairTime!.isNotEmpty)) ...[
            const SizedBox(height: 12),
            const Divider(color: Colors.white12),
            const SizedBox(height: 4),
            Row(
              children: [
                if (issue.estimatedCost != null && issue.estimatedCost!.isNotEmpty) ...[
                  const Icon(Icons.attach_money, color: Colors.grey, size: 16),
                  const SizedBox(width: 4),
                  Text(issue.estimatedCost!, style: const TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(width: 16),
                ],
                if (issue.repairTime != null && issue.repairTime!.isNotEmpty) ...[
                  const Icon(Icons.access_time, color: Colors.grey, size: 16),
                  const SizedBox(width: 4),
                  Text(issue.repairTime!, style: const TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ],
            ),
          ]
        ],
      ),
    );
  }

  /// OBD bağlantı durumuna göre dinamik kart
  Widget _buildObdStatusCard() {
    final connectionManager = ObdConnectionManager();
    final isConnected = connectionManager.isConnected;

    if (isConnected) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [const Color(0xFF00C853).withValues(alpha: 0.12), const Color(0xFF00B0FF).withValues(alpha: 0.08)],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF00C853).withValues(alpha: 0.5), width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00C853).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.check_circle, color: Color(0xFF00C853), size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("OBD Bağlantısı Aktif", style: TextStyle(color: Color(0xFF00C853), fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(
                        connectionManager.connectedDeviceName ?? 'OBD2 Cihazı',
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00C853).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 8, color: Color(0xFF00C853)),
                      SizedBox(width: 4),
                      Text("CANLI", style: TextStyle(color: Color(0xFF00C853), fontSize: 11, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0B111E),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF00B0FF))),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      "Araç ECU taranıyor... Okunan hata kodları (DTC) yukarıdaki kronik arıza listesiyle karşılaştırılıyor.",
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [const Color(0xFF007BFF).withValues(alpha: 0.1), const Color(0xFF151A26)],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF007BFF).withValues(alpha: 0.4), width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF007BFF).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.cable, color: Color(0xFF007BFF), size: 24),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Kesin Teşhis İçin OBD'ye Bağlanın", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                      SizedBox(height: 4),
                      Text("Yukarıdaki arızalar yapay zeka tahminidir. Kesin tespit ve DTC okuma için OBD2 portuna bağlanın.",
                          style: TextStyle(color: Colors.white54, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF007BFF),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.bluetooth_searching, color: Colors.white, size: 20),
                label: const Text("OBD Cihazına Bağlan", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const ConnectionScreen()));
                },
              ),
            ),
          ],
        ),
      );
    }
  }
}
