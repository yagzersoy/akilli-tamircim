import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'ai_service.dart';

/// Tarama kaydı modeli
class ScanRecord {
  final String id;
  final String make;
  final String model;
  final String year;
  final String vehicleType;
  final DateTime scannedAt;
  final List<ChronicIssue> issues;

  ScanRecord({
    required this.id,
    required this.make,
    required this.model,
    required this.year,
    required this.vehicleType,
    required this.scannedAt,
    required this.issues,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'make': make,
    'model': model,
    'year': year,
    'vehicleType': vehicleType,
    'scannedAt': scannedAt.toIso8601String(),
    'issues': issues.map((i) => {
      'title': i.title,
      'description': i.description,
      'solution': i.solution,
      'severity': i.severity,
    }).toList(),
  };

  factory ScanRecord.fromJson(Map<String, dynamic> json) => ScanRecord(
    id: json['id'] ?? '',
    make: json['make'] ?? '',
    model: json['model'] ?? '',
    year: json['year'] ?? '',
    vehicleType: json['vehicleType'] ?? 'otomobil',
    scannedAt: DateTime.tryParse(json['scannedAt'] ?? '') ?? DateTime.now(),
    issues: (json['issues'] as List<dynamic>?)
        ?.map((i) => ChronicIssue.fromJson(i))
        .toList() ?? [],
  );

  String get displayName => '$year $make $model';
}

/// Geçmiş taramaları shared_preferences ile saklayan servis
class ScanHistoryService {
  static const String _storageKey = 'scan_history';
  static const int _maxRecords = 20;

  /// Tüm tarama geçmişini getir (en yeniden eskiye)
  static Future<List<ScanRecord>> getHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(_storageKey);
    if (jsonString == null) return [];

    try {
      final List<dynamic> jsonList = jsonDecode(jsonString);
      final records = jsonList.map((item) => ScanRecord.fromJson(item)).toList();
      records.sort((a, b) => b.scannedAt.compareTo(a.scannedAt));
      return records;
    } catch (_) {
      return [];
    }
  }

  /// Yeni tarama kaydet
  static Future<void> saveScan({
    required String make,
    required String model,
    required String year,
    required bool isMotorcycle,
    required List<ChronicIssue> issues,
  }) async {
    final records = await getHistory();

    final record = ScanRecord(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      make: make,
      model: model,
      year: year,
      vehicleType: isMotorcycle ? 'motosiklet' : 'otomobil',
      scannedAt: DateTime.now(),
      issues: issues,
    );

    records.insert(0, record);

    // Maksimum kayıt sayısını aşmamak için eski kayıtları sil
    while (records.length > _maxRecords) {
      records.removeLast();
    }

    final prefs = await SharedPreferences.getInstance();
    final jsonString = jsonEncode(records.map((r) => r.toJson()).toList());
    await prefs.setString(_storageKey, jsonString);
  }

  /// Belirli bir taramayı sil
  static Future<void> deleteScan(String id) async {
    final records = await getHistory();
    records.removeWhere((r) => r.id == id);

    final prefs = await SharedPreferences.getInstance();
    final jsonString = jsonEncode(records.map((r) => r.toJson()).toList());
    await prefs.setString(_storageKey, jsonString);
  }

  /// Tüm geçmişi temizle
  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}
