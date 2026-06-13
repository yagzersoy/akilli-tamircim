/// Groq API yapılandırması.
///
/// API anahtarı artık kodda hardcoded DEĞİLDİR.
/// Derleme zamanında `--dart-define` ile enjekte edilir:
///
/// ```bash
/// flutter run --dart-define=GROQ_API_KEY=gsk_xxx
/// flutter build apk --dart-define=GROQ_API_KEY=gsk_xxx
/// flutter build appbundle --dart-define=GROQ_API_KEY=gsk_xxx
/// ```
///
/// ⚠️ GÜVENLİK NOTU: API anahtarını ASLA kaynak koda yazmayın.
/// İdeal çözüm: Backend proxy (Cloud Functions) üzerinden istek yönlendirmek.
class ApiConfig {
  /// Groq API anahtarı — derleme zamanında `--dart-define` ile enjekte edilir.
  /// Kaynak kodda ASLA hardcoded olarak bulunmamalıdır.
  static const String apiKey = String.fromEnvironment(
    'GROQ_API_KEY',
    defaultValue: '',
  );

  /// Kullanılacak model (Örn: llama-3.3-70b-versatile, llama3-8b-8192)
  static const String model = String.fromEnvironment(
    'GROQ_MODEL',
    defaultValue: 'llama-3.3-70b-versatile',
  );

  /// Görsel analiz için Vision modeli (kamera görüntülerini AI'a göndermek için)
  static const String visionModel = String.fromEnvironment(
    'GROQ_VISION_MODEL',
    defaultValue: 'llama-3.2-11b-vision-preview',
  );

  /// Tam endpoint URL'i
  static String get chatEndpoint => 'https://api.groq.com/openai/v1/chat/completions';

  /// API anahtarının yapılandırılıp yapılandırılmadığını kontrol eder
  static bool get isConfigured => apiKey.isNotEmpty;
}
