import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Garaj araç modeli
class GarageVehicle {
  final String id;
  final String make;
  final String model;
  final String year;
  final String type; // 'otomobil' veya 'motosiklet'
  final DateTime addedAt;
  bool isDefault;

  GarageVehicle({
    required this.id,
    required this.make,
    required this.model,
    required this.year,
    required this.type,
    required this.addedAt,
    this.isDefault = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'make': make,
    'model': model,
    'year': year,
    'type': type,
    'addedAt': addedAt.toIso8601String(),
    'isDefault': isDefault,
  };

  factory GarageVehicle.fromJson(Map<String, dynamic> json) => GarageVehicle(
    id: json['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
    make: json['make'] ?? '',
    model: json['model'] ?? '',
    year: json['year'] ?? '',
    type: json['type'] ?? 'otomobil',
    addedAt: DateTime.tryParse(json['addedAt'] ?? '') ?? DateTime.now(),
    isDefault: json['isDefault'] ?? false,
  );

  String get displayName => '$year $make $model';
  bool get isMotorcycle => type == 'motosiklet';
}

/// shared_preferences ile araç profillerini yöneten servis
class GarageService {
  static const String _storageKey = 'garage_vehicles';

  /// Tüm araçları getir
  static Future<List<GarageVehicle>> getVehicles() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(_storageKey);
    if (jsonString == null) return [];

    try {
      final List<dynamic> jsonList = jsonDecode(jsonString);
      return jsonList.map((item) => GarageVehicle.fromJson(item)).toList();
    } catch (_) {
      return [];
    }
  }

  /// Yeni araç kaydet
  static Future<void> saveVehicle(GarageVehicle vehicle) async {
    final vehicles = await getVehicles();

    // Eğer ilk araçsa varsayılan yap
    if (vehicles.isEmpty) {
      vehicle.isDefault = true;
    }

    vehicles.add(vehicle);
    await _saveAll(vehicles);
  }

  /// Araç sil
  static Future<void> deleteVehicle(String id) async {
    final vehicles = await getVehicles();
    vehicles.removeWhere((v) => v.id == id);

    // Eğer silinen varsayılansa, kalan ilk aracı varsayılan yap
    if (vehicles.isNotEmpty && !vehicles.any((v) => v.isDefault)) {
      vehicles.first.isDefault = true;
    }

    await _saveAll(vehicles);
  }

  /// Varsayılan aracı değiştir
  static Future<void> setDefaultVehicle(String id) async {
    final vehicles = await getVehicles();
    for (var v in vehicles) {
      v.isDefault = (v.id == id);
    }
    await _saveAll(vehicles);
  }

  /// Varsayılan aracı getir
  static Future<GarageVehicle?> getDefaultVehicle() async {
    final vehicles = await getVehicles();
    try {
      return vehicles.firstWhere((v) => v.isDefault);
    } catch (_) {
      return vehicles.isNotEmpty ? vehicles.first : null;
    }
  }

  /// Tüm listeyi kaydet
  static Future<void> _saveAll(List<GarageVehicle> vehicles) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = jsonEncode(vehicles.map((v) => v.toJson()).toList());
    await prefs.setString(_storageKey, jsonString);
  }
}
