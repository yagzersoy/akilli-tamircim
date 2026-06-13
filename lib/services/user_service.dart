import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_profile.dart';

/// Firestore üzerinden kullanıcı profil ve tarama geçmişi CRUD işlemleri.
class UserService {
  static final UserService _instance = UserService._internal();
  factory UserService() => _instance;
  UserService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Kullanıcı profilini getir
  Future<UserProfile?> getUserProfile(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists) {
        return UserProfile.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      debugPrint('[UserService] Profil getirme hatası: $e');
      return null;
    }
  }

  /// Abonelik durumunu güncelle
  Future<void> updateSubscriptionStatus(String uid, bool isPremium) async {
    try {
      await _firestore.collection('users').doc(uid).update({
        'isPremium': isPremium,
      });
    } catch (e) {
      debugPrint('[UserService] Abonelik güncelleme hatası: $e');
    }
  }

  /// Pro durumunu Firestore'dan kontrol et
  Future<bool> checkPremiumStatus(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      return doc.data()?['isPremium'] ?? false;
    } catch (e) {
      debugPrint('[UserService] Premium kontrol hatası: $e');
      return false;
    }
  }

  /// İsme göre arama yapıp kullanıcıyı PRO yapar
  Future<bool> grantPremiumByName(String displayName) async {
    try {
      // Büyük-küçük harf duyarlılığı olabilir, o yüzden genelde tam eşleşme ararız
      final querySnapshot = await _firestore
          .collection('users')
          .where('displayName', isEqualTo: displayName.trim())
          .get();

      if (querySnapshot.docs.isEmpty) {
        return false; // Kullanıcı bulunamadı
      }

      // Bulunan tüm kullanıcıların (aynı isimli olabilir) Premium durumunu güncelle
      for (var doc in querySnapshot.docs) {
        await doc.reference.update({'isPremium': true});
      }
      return true;
    } catch (e) {
      debugPrint('[UserService] İsme göre PRO yapma hatası: $e');
      return false;
    }
  }

  /// Tarama geçmişine kayıt ekle
  Future<void> saveScanToHistory(String uid, Map<String, dynamic> scanData) async {
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('scan_history')
          .add({
        ...scanData,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('[UserService] Tarama kaydetme hatası: $e');
    }
  }

  /// Tarama geçmişini getir (son 50 kayıt)
  Future<List<Map<String, dynamic>>> getScanHistory(String uid) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(uid)
          .collection('scan_history')
          .orderBy('timestamp', descending: true)
          .limit(50)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      debugPrint('[UserService] Tarama geçmişi hatası: $e');
      return [];
    }
  }
}
