import 'package:flutter/material.dart';
import 'garage_service.dart';
import 'main.dart' show VehicleType;

/// Garajım ekranı — kayıtlı araçları listeler ve yeni araç eklemeye izin verir
class GarageScreen extends StatefulWidget {
  final VehicleType vehicleType;
  const GarageScreen({super.key, required this.vehicleType});

  @override
  State<GarageScreen> createState() => _GarageScreenState();
}

class _GarageScreenState extends State<GarageScreen> {
  List<GarageVehicle> _vehicles = [];
  bool _isLoading = true;

  // Otomobil Verileri
  final List<String> _carMakes = ['Fiat', 'Renault', 'Ford', 'Toyota', 'Volkswagen', 'BMW', 'Mercedes', 'Audi', 'Hyundai', 'Kia'];
  final Map<String, List<String>> _carModels = {
    'Fiat': ['Egea', 'Fiorino', 'Doblo', '500', 'Punto'],
    'Renault': ['Clio', 'Megane', 'Symbol', 'Kadjar', 'Captur'],
    'Ford': ['Focus', 'Fiesta', 'Courier', 'Kuga', 'Puma'],
    'Toyota': ['Corolla', 'Yaris', 'Auris', 'RAV4', 'C-HR'],
    'Volkswagen': ['Golf', 'Polo', 'Passat', 'Tiguan', 'T-Roc'],
    'BMW': ['3 Serisi', '5 Serisi', 'X1', 'X3', 'X5'],
    'Mercedes': ['A Serisi', 'C Serisi', 'E Serisi', 'GLA', 'GLC'],
    'Audi': ['A3', 'A4', 'A6', 'Q3', 'Q5'],
    'Hyundai': ['i20', 'i30', 'Tucson', 'Kona', 'Bayon'],
    'Kia': ['Ceed', 'Sportage', 'Stonic', 'Picanto', 'XCeed'],
  };

  // Motosiklet Verileri
  final List<String> _motoMakes = ['Yamaha', 'Honda', 'Kawasaki', 'Suzuki', 'KTM', 'Ducati'];
  final Map<String, List<String>> _motoModels = {
    'Yamaha': ['MT-07', 'YZF-R6', 'Tracer 900', 'NMAX', 'XMAX'],
    'Honda': ['CBR650R', 'Africa Twin', 'PCX 125', 'Dio', 'CB500F'],
    'Kawasaki': ['Ninja 400', 'Z900', 'Versys', 'Z650', 'Ninja 650'],
    'Suzuki': ['GSX-R600', 'V-Strom 650', 'SV650', 'Burgman'],
    'KTM': ['Duke 390', 'Duke 200', 'RC 390', 'Adventure 390'],
    'Ducati': ['Monster', 'Panigale V2', 'Scrambler', 'Multistrada'],
  };

  final List<String> _years = List.generate(15, (index) => (2026 - index).toString());

  @override
  void initState() {
    super.initState();
    _loadVehicles();
  }

  Future<void> _loadVehicles() async {
    setState(() => _isLoading = true);
    final vehicles = await GarageService.getVehicles();
    setState(() {
      _vehicles = vehicles;
      _isLoading = false;
    });
  }

  void _showAddVehicleSheet() {
    bool isMoto = widget.vehicleType == VehicleType.motosiklet;
    String? selectedMake;
    String? selectedModel;
    String? selectedYear;
    List<String> currentMakes = isMoto ? _motoMakes : _carMakes;
    Map<String, List<String>> currentModels = isMoto ? _motoModels : _carModels;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF151A26),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 24, right: 24, top: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Başlık
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.cyanAccent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          isMoto ? Icons.two_wheeler : Icons.directions_car,
                          color: Colors.cyanAccent, size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        isMoto ? 'Yeni Motosiklet Ekle' : 'Yeni Araç Ekle',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Marka
                  _buildSheetDropdown(
                    hint: 'Marka Seçin', value: selectedMake, items: currentMakes,
                    onChanged: (val) => setModalState(() {
                      selectedMake = val;
                      selectedModel = null;
                    }),
                  ),
                  const SizedBox(height: 14),

                  // Model
                  _buildSheetDropdown(
                    hint: 'Model Seçin', value: selectedModel,
                    items: selectedMake != null ? (currentModels[selectedMake] ?? []) : [],
                    onChanged: (val) => setModalState(() => selectedModel = val),
                  ),
                  const SizedBox(height: 14),

                  // Yıl
                  _buildSheetDropdown(
                    hint: 'Yıl Seçin', value: selectedYear, items: _years,
                    onChanged: (val) => setModalState(() => selectedYear = val),
                  ),
                  const SizedBox(height: 24),

                  // Kaydet butonu
                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF007BFF),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      ),
                      onPressed: (selectedMake != null && selectedModel != null && selectedYear != null)
                          ? () async {
                              final vehicle = GarageVehicle(
                                id: DateTime.now().millisecondsSinceEpoch.toString(),
                                make: selectedMake!,
                                model: selectedModel!,
                                year: selectedYear!,
                                type: isMoto ? 'motosiklet' : 'otomobil',
                                addedAt: DateTime.now(),
                              );
                              await GarageService.saveVehicle(vehicle);
                              if (!context.mounted) return;
                              Navigator.pop(context);
                              await _loadVehicles();
                            }
                          : null,
                      child: const Text('Garaja Ekle', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSheetDropdown({required String hint, required String? value, required List<String> items, required Function(String?) onChanged}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      decoration: BoxDecoration(
        color: const Color(0xFF0B111E),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true, dropdownColor: const Color(0xFF151A26),
          hint: Text(hint, style: const TextStyle(color: Colors.grey)),
          value: value, style: const TextStyle(color: Colors.white, fontSize: 16),
          icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white54),
          items: items.map((item) => DropdownMenuItem<String>(value: item, child: Text(item))).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Future<void> _deleteVehicle(GarageVehicle vehicle) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF151A26),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Aracı Sil', style: TextStyle(color: Colors.white)),
        content: Text(
          '${vehicle.displayName} aracını garajdan silmek istediğinize emin misiniz?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await GarageService.deleteVehicle(vehicle.id);
      await _loadVehicles();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Garajım')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF007BFF),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Araç Ekle', style: TextStyle(color: Colors.white)),
        onPressed: _showAddVehicleSheet,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.cyanAccent))
          : _vehicles.isEmpty
              ? _buildEmptyState()
              : _buildVehicleList(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.garage_outlined, size: 80, color: Colors.grey.withValues(alpha: 0.4)),
          const SizedBox(height: 20),
          const Text('Garajınız Boş', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white54)),
          const SizedBox(height: 10),
          const Text('Araç ekleyerek hızlı tarama yapabilirsiniz', style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildVehicleList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _vehicles.length,
      itemBuilder: (context, index) {
        final vehicle = _vehicles[index];
        bool isMoto = vehicle.isMotorcycle;
        Color accentColor = vehicle.isDefault ? Colors.cyanAccent : (isMoto ? Colors.orangeAccent : const Color(0xFF007BFF));

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF151A26),
            borderRadius: BorderRadius.circular(18),
            border: vehicle.isDefault ? Border.all(color: Colors.cyanAccent.withValues(alpha: 0.5), width: 1.5) : null,
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            leading: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(isMoto ? Icons.two_wheeler : Icons.directions_car, color: accentColor, size: 28),
            ),
            title: Text(vehicle.displayName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            subtitle: Row(
              children: [
                Text(isMoto ? 'Motosiklet' : 'Otomobil', style: const TextStyle(color: Colors.grey, fontSize: 13)),
                if (vehicle.isDefault) ...[
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.cyanAccent.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text('Varsayılan', style: TextStyle(color: Colors.cyanAccent, fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
                ],
              ],
            ),
            trailing: PopupMenuButton<String>(
              color: const Color(0xFF1E2535),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              icon: const Icon(Icons.more_vert, color: Colors.grey),
              onSelected: (value) async {
                if (value == 'default') {
                  await GarageService.setDefaultVehicle(vehicle.id);
                  await _loadVehicles();
                } else if (value == 'delete') {
                  await _deleteVehicle(vehicle);
                }
              },
              itemBuilder: (context) => [
                if (!vehicle.isDefault)
                  const PopupMenuItem(value: 'default', child: Row(children: [Icon(Icons.star, color: Colors.cyanAccent, size: 18), SizedBox(width: 8), Text('Varsayılan Yap', style: TextStyle(color: Colors.white))])),
                const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete, color: Colors.redAccent, size: 18), SizedBox(width: 8), Text('Sil', style: TextStyle(color: Colors.redAccent))])),
              ],
            ),
          ),
        );
      },
    );
  }
}
