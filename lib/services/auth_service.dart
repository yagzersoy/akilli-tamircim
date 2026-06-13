import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Firebase Authentication servis katmanı.
/// Google Sign-In, E-posta/Şifre girişi ve admin doğrulaması sağlar.
class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Mevcut oturum açmış kullanıcı
  User? get currentUser => _auth.currentUser;

  /// Oturum açık mı?
  bool get isLoggedIn => _auth.currentUser != null;

  /// Oturum durumu değişiklik akışı
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // ─────────────────────────────────────────────────────────────────
  //  GOOGLE İLE GİRİŞ
  // ─────────────────────────────────────────────────────────────────

  /// Google hesabıyla giriş yapar.
  /// Başarılıysa [User] döner, başarısızsa hata fırlatır.
  Future<User?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null; // Kullanıcı iptal etti

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      final user = userCredential.user;

      // İlk girişte Firestore profili oluştur
      if (user != null && userCredential.additionalUserInfo?.isNewUser == true) {
        await _createUserProfile(user);
      } else if (user != null) {
        await _updateLastLogin(user.uid);
      }

      return user;
    } catch (e) {
      debugPrint('[AuthService] Google Sign-In hatası: $e');
      rethrow;
    }
  }

  // ─────────────────────────────────────────────────────────────────
  //  E-POSTA / ŞİFRE GİRİŞİ
  // ─────────────────────────────────────────────────────────────────

  /// E-posta ve şifre ile giriş yapar
  Future<User?> signInWithEmail(String email, String password) async {
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = userCredential.user;
      if (user != null) {
        await _updateLastLogin(user.uid);
      }
      return user;
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseError(e.code);
    }
  }

  /// E-posta ve şifre ile yeni kayıt
  Future<User?> signUpWithEmail(
      String email, String password, String displayName) async {
    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = userCredential.user;

      if (user != null) {
        // Kullanıcı adını güncelle
        await user.updateDisplayName(displayName);
        await user.reload();
        // Firestore profili oluştur
        await _createUserProfile(_auth.currentUser ?? user);
      }

      return user;
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseError(e.code);
    }
  }

  /// Şifre sıfırlama e-postası gönder
  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseError(e.code);
    }
  }

  // ─────────────────────────────────────────────────────────────────
  //  ÇIKIŞ
  // ─────────────────────────────────────────────────────────────────

  /// Oturumu kapat (hem Firebase hem Google)
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  // ─────────────────────────────────────────────────────────────────
  //  ADMİN DOĞRULAMASI
  // ─────────────────────────────────────────────────────────────────

  /// Mevcut kullanıcının admin olup olmadığını kontrol eder.
  ///
  /// Öncelik sırası:
  /// 1. Firestore `admins` koleksiyonunda UID kontrolü (ÜRETİM)
  /// 2. Geliştirme modu e-posta fallback (Firestore erişilemezse)
  ///
  /// ⚠️ ÜRETİME ÇIKARKEN: Aşağıdaki `_devAdminEmails` listesini BOŞALTIN
  /// ve tüm admin yetkilerini Firestore üzerinden yönetin.
  /// Firebase Console → Firestore → admins → {uid} → role: "admin"
  
  /// Geliştirme modu admin e-postaları — ÜRETİMDE BOŞALTIN!
  static const List<String> _devAdminEmails = [
    'admin@akillitamircim.com',
    // Geliştirme sırasında kendi e-postanızı ekleyebilirsiniz
  ];

  Future<bool> isAdmin() async {
    final user = _auth.currentUser;
    if (user == null) return false;

    // 1. Öncelikli kontrol: Firestore admins koleksiyonu
    try {
      final doc = await _firestore.collection('admins').doc(user.uid).get();
      if (doc.exists && doc.data()?['role'] == 'admin') {
        return true;
      }
    } catch (e) {
      debugPrint('[AuthService] Firestore admin kontrol hatası: $e');
      // Firestore erişilemezse geliştirme moduna düş
    }

    // 2. Geliştirme modu fallback — e-posta kontrolü
    // ⚠️ Bu sadece GELİŞTİRME içindir, üretime çıkarken kaldırın
    if (_devAdminEmails.contains(user.email)) {
      debugPrint('[AuthService] ⚠️ DEV MODU: Admin e-posta fallback aktif');
      return true;
    }

    return false;
  }

  // ─────────────────────────────────────────────────────────────────
  //  YARDIMCI METODLAR
  // ─────────────────────────────────────────────────────────────────

  /// Firestore'da kullanıcı profili oluştur
  Future<void> _createUserProfile(User user) async {
    try {
      await _firestore.collection('users').doc(user.uid).set({
        'displayName': user.displayName ?? '',
        'email': user.email ?? '',
        'isPremium': false,
        'createdAt': FieldValue.serverTimestamp(),
        'lastLoginAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('[AuthService] Profil oluşturma hatası: $e');
    }
  }

  /// Son giriş zamanını güncelle
  Future<void> _updateLastLogin(String uid) async {
    try {
      await _firestore.collection('users').doc(uid).update({
        'lastLoginAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      // Doküman yoksa oluştur
      if (e is FirebaseException) {
        final user = _auth.currentUser;
        if (user != null) await _createUserProfile(user);
      }
    }
  }

  /// Firebase hata kodlarını Türkçe mesajlara çevir
  String _mapFirebaseError(String code) {
    switch (code) {
      case 'user-not-found':
        return 'Bu e-posta adresiyle kayıtlı bir hesap bulunamadı.';
      case 'wrong-password':
        return 'Girdiğiniz şifre yanlış.';
      case 'invalid-email':
        return 'Geçersiz e-posta adresi.';
      case 'user-disabled':
        return 'Bu hesap devre dışı bırakılmış.';
      case 'email-already-in-use':
        return 'Bu e-posta adresi zaten kullanılıyor.';
      case 'weak-password':
        return 'Şifre çok zayıf. En az 6 karakter kullanın.';
      case 'too-many-requests':
        return 'Çok fazla deneme yapıldı. Lütfen biraz bekleyin.';
      case 'invalid-credential':
        return 'E-posta veya şifre hatalı.';
      default:
        return 'Giriş hatası oluştu. Lütfen tekrar deneyin.';
    }
  }
}
