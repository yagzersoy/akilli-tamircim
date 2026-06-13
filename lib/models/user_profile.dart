import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore kullanıcı profil modeli
class UserProfile {
  final String uid;
  final String displayName;
  final String email;
  final bool isPremium;
  final DateTime createdAt;
  final DateTime? lastLoginAt;

  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    this.isPremium = false,
    required this.createdAt,
    this.lastLoginAt,
  });

  /// Firestore dokümanından oluştur
  factory UserProfile.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserProfile(
      uid: doc.id,
      displayName: data['displayName'] ?? '',
      email: data['email'] ?? '',
      isPremium: data['isPremium'] ?? false,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      lastLoginAt: (data['lastLoginAt'] as Timestamp?)?.toDate(),
    );
  }

  /// Firestore'a yazılacak Map
  Map<String, dynamic> toFirestore() {
    return {
      'displayName': displayName,
      'email': email,
      'isPremium': isPremium,
      'createdAt': Timestamp.fromDate(createdAt),
      'lastLoginAt': lastLoginAt != null ? Timestamp.fromDate(lastLoginAt!) : null,
    };
  }
}
