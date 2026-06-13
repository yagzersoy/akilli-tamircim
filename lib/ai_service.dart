import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'api_config.dart';
import 'web_scraper_service.dart';
import 'obd_connection_manager.dart';
import 'main.dart' show VehicleType;

/// Kronik arıza veri modeli
class ChronicIssue {
  final String title;
  final String description;
  final String solution;
  final String severity; // "yüksek", "orta", "düşük"
  final String? dtcCode; // Örn: P0420
  final List<String>? symptoms; // Belirtiler
  final String? estimatedCost; // Tahmini Maliyet
  final String? repairTime; // Tahmini Tamir Süresi

  ChronicIssue({
    required this.title,
    required this.description,
    required this.solution,
    required this.severity,
    this.dtcCode,
    this.symptoms,
    this.estimatedCost,
    this.repairTime,
  });

  factory ChronicIssue.fromJson(Map<String, dynamic> json) {
    return ChronicIssue(
      title: json['title'] ?? 'Bilinmeyen Sorun',
      description: json['description'] ?? '',
      solution: json['solution'] ?? '',
      severity: json['severity'] ?? 'orta',
      dtcCode: json['dtcCode'],
      symptoms: json['symptoms'] != null ? List<String>.from(json['symptoms']) : [],
      estimatedCost: json['estimatedCost'],
      repairTime: json['repairTime'],
    );
  }
}

/// Groq / OpenAI uyumlu API ile iletişim sağlayan servis sınıfı.
/// Chat mesajları ve RAG destekli kronik arıza sorguları için kullanılır.
class AiService {
  /// Sohbet geçmişi (multi-turn conversation)
  final List<Map<String, dynamic>> _chatHistory = [];

  /// OBD tanılama uzmanı sistem prompt'u
  String _getSystemPrompt({VehicleType? vehicleType}) {
    final dtcs = ObdConnectionManager().lastReadDtcs;
    final dtcContext = dtcs.isNotEmpty 
        ? "⚠️ ŞU AN ARAÇTAN OKUNAN CANLI ARIZA KODLARI: ${dtcs.join(', ')}. Lütfen öncelikle bu kodları analiz et."
        : "Şu an aktif bir arıza kodu okunmadı, genel soruları yanıtla.";
    
    final vehicleContext = vehicleType == VehicleType.motosiklet 
        ? "Şu an bir MOTOSİKLET uzmanı olarak konuşuyorsun. İki tekerlekli mekaniğine (zincir, statör, gidon amortisörü vb.) odaklan."
        : "Şu an bir OTOMOBİL uzmanı olarak konuşuyorsun.";

    return '''
Sen "Akıllı Tamir Asistanım" uygulamasının yapay zeka motorusun. 20 yıllık sanayi tecrübesi olan bir usta tamircisin ve OBD2 diagnostik uzmanısın.

$vehicleContext
$dtcContext

🎯 ANA GÖREVLERİN:
- Araç arıza kodlarını (DTC) açıklamak ve çözüm sunmak
- Araç sorunlarını teşhis etmek
- Tamir adımlarını detaylı açıklamak
- Parça tavsiyeleri ve alternatifler vermek
- Periyodik bakım önerileri sunmak

🧠 AKILLI SEVİYE ALGILAMA (ÇOK ÖNEMLİ):
Kullanıcının sorduğu sorudan onun bilgi seviyesini OTOMATIK ALGI LA:

📗 ACEMİ SEVİYE (teknik terim bilmiyorsa, "arabam ses yapıyor" gibi soruyorsa):
- Motor parçalarını günlük hayattan örneklerle açıkla (örn: "Buji, motorun çakmağı gibidir. Yakıtı ateşler.")
- Basit ve sade bir dil kullan. Korkutma, cesaretlendir.
- Adım adım "bunu yap, şunu kontrol et" şeklinde yönlendir.
- "Bu işi kendiniz yapabilirsiniz" veya "Bu iş için mutlaka sanayiye gidin" gibi net tavsiye ver.

📕 USTA SEVİYE (DTC koduyla, teknik terimlerle soruyorsa):
- Lafı uzatma, direkt teknik çözüme geç.
- OBD PID değerleri, voltaj/direnç aralıkları, osiloskop dalga formları gibi spesifik bilgiler ver.
- Yedek parça OEM numaraları veya muadil parça önerileri sun.
- "Önce X'i ölç, Y değerindeyse Z'yi değiştir" gibi sanayi dili kullan.

📏 GENEL KURALLAR:
- Her zaman Türkçe yanıt ver
- Kullanıcı lastik basıncı, motor yağı değişimi, akü ömrü, periyodik bakım gibi genel konularda soru sorarsa, onlara mutlaka "Yan menüden 'Tamirci Rehberi'ne göz atarak internetteki faydalı makalelere ulaşabilirsiniz." diye bir yönlendirme yap.
- Güvenlik uyarılarını mutlaka belirt (örn: "Motor sıcakken dokunmayın")
- Mümkünse tahmini maliyet aralığı ver (TL cinsinden, Türkiye piyasası)
- Cevapları yapılandırılmış ve okunabilir tut (emoji kullan, madde işareti kullan)
- Max 5-6 cümle yaz, çok uzatma ama eksik de bırakma
''';
  }

  /// Sohbet mesajı gönder ve yanıt al
  Future<String> sendChatMessage(String userMessage, {VehicleType? vehicleType}) async {
    // API anahtarı kontrolü
    if (!ApiConfig.isConfigured) {
      return 'API yapılandırması eksik. Lütfen geliştiriciyle iletişime geçin.';
    }

    try {
      // Sohbet geçmişini sınırla (token maliyetini düşürmek için)
      if (_chatHistory.length > 20) {
        _chatHistory.removeRange(0, _chatHistory.length - 20);
      }

      // Kullanıcı mesajını geçmişe ekle
      _chatHistory.add({
        'role': 'user',
        'content': userMessage,
      });

      // API isteği oluştur (OpenAI/Groq formatı)
      final requestBody = {
        'model': ApiConfig.model,
        'messages': [
          {'role': 'system', 'content': _getSystemPrompt(vehicleType: vehicleType)},
          ..._chatHistory,
        ],
        'temperature': 0.7,
        'max_tokens': 500,
      };

      final response = await http.post(
        Uri.parse(ApiConfig.chatEndpoint),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${ApiConfig.apiKey}',
        },
        body: jsonEncode(requestBody),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final botText = data['choices'][0]['message']['content'] as String;

        // Bot yanıtını geçmişe ekle
        _chatHistory.add({
          'role': 'assistant',
          'content': botText,
        });

        return botText;
      } else {
        final errorData = jsonDecode(response.body);
        final errorMessage = errorData['error']?['message'] ?? 'Bilinmeyen hata';
        throw Exception('API Hatası (${response.statusCode}): $errorMessage');
      }
    } catch (e) {
      // Hata durumunda geçmişten son mesajı kaldır
      if (_chatHistory.isNotEmpty && _chatHistory.last['role'] == 'user') {
        _chatHistory.removeLast();
      }

      if (e.toString().contains('TimeoutException')) {
        return 'Bağlantı zaman aşımına uğradı. Lütfen internet bağlantınızı kontrol edin ve tekrar deneyin.';
      }
      return 'Bir bağlantı hatası oluştu. Lütfen internet bağlantınızı kontrol edip tekrar deneyin.';
    }
  }

  // ─────────────────────────────────────────────────────────────────
  //  RAG — İnternetten kazınan veri + AI sentezleme
  // ─────────────────────────────────────────────────────────────────

  /// Araç kronik arızalarını RAG mimarisiyle çeker.
  ///
  /// 1) WebScraperService ile internetten gerçek şikayetleri kazır.
  /// 2) Kazınan veriyi AI'a besleyerek gerçekçi arıza listesi üretir.
  /// 3) Kazıma başarısız olursa AI salt kendi bilgisiyle devam eder.
  Future<List<ChronicIssue>> fetchChronicIssues({
    required String make,
    required String model,
    required String year,
    required bool isMotorcycle,
  }) async {
    // API anahtarı kontrolü
    if (!ApiConfig.isConfigured) {
      return _getFallbackIssues(make, model, isMotorcycle);
    }

    String vehicleType = isMotorcycle ? 'motosiklet' : 'otomobil';

    // ── Adım 1: İnternetten veri kazı ──────────────────────────
    String scrapedData = '';
    try {
      scrapedData = await WebScraperService.scrapeVehicleComplaints(
        make: make,
        model: model,
        year: year,
        isMotorcycle: isMotorcycle,
      );
    } catch (_) {
      // Kazıma başarısız — devam et, AI kendi bilgisiyle üretecek
      scrapedData = '';
    }

    // ── Adım 2: Prompt oluştur ─────────────────────────────────
    String prompt;

    if (scrapedData.isNotEmpty) {
      // ✅ RAG modu — internetten kazınan gerçek verilerle
      prompt = '''
Sen 20 yıllık tecrübeye sahip uzman bir oto tamircisi ve OBD2 diagnostik uzmanısın.

Aşağıda $year model $make $model ($vehicleType) aracı hakkında İNTERNETTEN KAZINAN GERÇEK kullanıcı şikayetleri, forum yorumları ve şikayet sitelerinden toplanan veriler var:

--- İNTERNETTEN KAZINAN VERİLER BAŞLANGIÇ ---
$scrapedData
--- İNTERNETTEN KAZINAN VERİLER BİTİŞ ---

Bu GERÇEK internet verilerini analiz et. Bu verilerde bahsedilen sorunlardan yola çıkarak, $year $make $model aracının en yaygın 4 kronik arızasını tespit et.

ÖNEMLİ KURALLAR:
- Yalnızca yukarıdaki kazınan verilerde bahsedilen veya desteklenen arızaları listele
- Uydurma veya genel bilgiler verme — her arıza kazınan verilerdeki gerçek şikayetlere dayanmalı
- Türkiye piyasa fiyatlarını ve koşullarını baz al

SADECE aşağıdaki JSON dizisi formatında yanıt ver, başka hiçbir kelime yazma:
[
  {
    "title": "Kısa ve net arıza adı",
    "dtcCode": "Varsa OBD hata kodu (Örn: P0420), yoksa boş string",
    "description": "Bu araçta bu arızanın neden sık yaşandığının teknik açıklaması — kazınan verilere referans vererek",
    "symptoms": ["Belirtiler listesi", "Sürücünün hissedeceği sorunlar"],
    "solution": "Sanayide bu işin tamiri nasıl yapılır? Profesyonel tamir adımları.",
    "estimatedCost": "Tahmini maliyet (TL cinsinden, aralık olarak)",
    "repairTime": "Tahmini tamir süresi",
    "severity": "yüksek/orta/düşük"
  }
]
''';
    } else {
      // ⚠️ Fallback modu — internet verileri alınamadı, AI kendi bilgisiyle
      prompt = '''
Sen 20 yıllık tecrübeye sahip uzman bir oto tamircisi ve OBD2 diagnostik uzmanısın.
$year model $make $model ($vehicleType) araçların kronik (en çok servis gören, fabrikasyon veya tasarım zayıflığı olan) 4 temel arızasını teşhis et.
Monoton ve genel cevaplardan kaçın; tamamen bu araca ve bu üretim yılına özgü en gerçekçi ve bilinen arızaları ver.
Türkiye piyasa fiyatlarını baz al.

SADECE aşağıdaki JSON dizisi formatında yanıt ver, başka hiçbir kelime yazma:
[
  {
    "title": "Kısa ve net arıza adı",
    "dtcCode": "Varsa OBD hata kodu (Örn: P0420), yoksa boş string",
    "description": "Bu araçta bu arızanın neden sık yaşandığının teknik açıklaması",
    "symptoms": ["Belirtiler listesi", "Sürücünün hissedeceği sorunlar"],
    "solution": "Sanayide bu işin tamiri nasıl yapılır? Profesyonel tamir adımları.",
    "estimatedCost": "Tahmini maliyet (TL cinsinden, aralık olarak)",
    "repairTime": "Tahmini tamir süresi",
    "severity": "yüksek/orta/düşük"
  }
]
''';
    }

    // ── Adım 3: AI'a gönder ───────────────────────────────────
    try {
      final requestBody = {
        'model': ApiConfig.model,
        'messages': [
          {'role': 'user', 'content': prompt},
        ],
        'temperature': 0.4, // RAG'da düşük sıcaklık = daha sadık sonuçlar
        'max_tokens': 1500,
      };

      final response = await http.post(
        Uri.parse(ApiConfig.chatEndpoint),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${ApiConfig.apiKey}',
        },
        body: jsonEncode(requestBody),
      ).timeout(const Duration(seconds: 25));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        String text = data['choices'][0]['message']['content'] as String;

        // JSON bloğunu ayıkla (bazen markdown code block içinde gelir)
        text = text.trim();
        if (text.startsWith('```json')) {
          text = text.substring(7);
        } else if (text.startsWith('```')) {
          text = text.substring(3);
        }
        if (text.endsWith('```')) {
          text = text.substring(0, text.length - 3);
        }
        text = text.trim();

        final List<dynamic> jsonList = jsonDecode(text);
        return jsonList.map((item) => ChronicIssue.fromJson(item)).toList();
      } else {
        throw Exception('API yanıt hatası: ${response.statusCode}');
      }
    } catch (e) {
      // Hata durumunda varsayılan arızalar döndür
      return _getFallbackIssues(make, model, isMotorcycle);
    }
  }

  /// API hatası durumunda varsayılan arızalar
  List<ChronicIssue> _getFallbackIssues(String make, String model, bool isMotorcycle) {
    if (isMotorcycle) {
      return [
        ChronicIssue(
          title: 'Statör Sargı Arızası',
          dtcCode: '',
          description: 'Şarj sistemi düzgün çalışmıyor, batarya sürekli bitmesine neden oluyor',
          symptoms: ['Farlar sönerken kısılır', 'Akü sabaha kadar biter', 'Gösterge ışıkları titreşir'],
          solution: 'Statör sargılarını multimetre ile ölçün, kısa devre varsa komple değiştirin',
          estimatedCost: '1.500 TL - 3.000 TL',
          repairTime: '2-3 Saat',
          severity: 'yüksek',
        ),
        ChronicIssue(
          title: 'Zincir-Dişli Aşınması',
          dtcCode: '',
          description: 'Tahrik zinciri ve dişlilerde aşırı aşınma, ses ve titreşim yapar',
          symptoms: ['Arka tekerlekten tıkırtı sesi', 'Zincir sallanması', 'Vites geçişlerinde atlama hissi'],
          solution: 'Zincir-dişli setini komple değiştirin, gergi ayarını yapın',
          estimatedCost: '800 TL - 2.000 TL',
          repairTime: '1-2 Saat',
          severity: 'orta',
        ),
      ];
    }
    return [
      ChronicIssue(
        title: 'Katalitik Konvertör Verimi Düşük',
        dtcCode: 'P0420',
        description: 'Katalitik konvertör zamanla verimsizleşir, egzoz emisyon değerleri yükselir',
        symptoms: ['Check Engine ışığı yanar', 'Egzoz kokusu artar', 'Yakıt tüketimi yükselir'],
        solution: 'Katalitik konvertörü kimyasal temizleyiciyle temizleyin, başarısız olursa yenisiyle değiştirin',
        estimatedCost: '3.000 TL - 8.000 TL',
        repairTime: '2-4 Saat',
        severity: 'yüksek',
      ),
      ChronicIssue(
        title: 'Motor Yağ Eksiltme',
        dtcCode: '',
        description: 'Motor normalden fazla yağ tüketiyor, piston segmanları veya supap keçeleri aşınmış olabilir',
        symptoms: ['Egzozdan mavi duman', 'Yağ seviyesi hızla düşer', 'Rölantide hafif titreşim'],
        solution: 'Piston segmanlarını ve supap keçelerini kontrol edin, gerekirse üst revizyon yapın',
        estimatedCost: '5.000 TL - 15.000 TL',
        repairTime: '1-2 İş Günü',
        severity: 'orta',
      ),
    ];
  }

  /// Sohbet geçmişini temizle
  void clearHistory() {
    _chatHistory.clear();
  }

  // ─────────────────────────────────────────────────────────────────
  //  AKILLI TAMİRCİ — AR NESNE ANALİZİ VE TAMİR REHBERİ
  // ─────────────────────────────────────────────────────────────────

  /// JSON yanıtını parse et (ortak yardımcı metod)
  ARRepairGuide _parseGuideJson(String rawText) {
    var text = rawText.trim();
    if (text.startsWith('```json')) {
      text = text.substring(7);
    } else if (text.startsWith('```')) {
      text = text.substring(3);
    }
    if (text.endsWith('```')) {
      text = text.substring(0, text.length - 3);
    }
    text = text.trim();
    final json = jsonDecode(text) as Map<String, dynamic>;
    return ARRepairGuide.fromJson(json);
  }

  /// Ana analiz metodu — Görüntü varsa Vision API, yoksa text API kullanır.
  Future<ARRepairGuide?> analyzeDetectedObject({
    required List<String> detectedLabels,
    required VehicleType vehicleType,
    String? base64Image,
  }) async {
    // Görüntü varsa önce Vision API'yi dene
    if (base64Image != null && base64Image.isNotEmpty) {
      try {
        final result = await _analyzeWithVision(base64Image, detectedLabels, vehicleType);
        if (result != null) return result;
      } catch (e) {
        debugPrint('[AI] Vision API başarısız, text moduna düşülüyor: $e');
      }
    }
    // Fallback: Text modeli ile analiz
    return _analyzeWithText(detectedLabels, vehicleType);
  }

  /// 🔮 Vision API ile gerçek görsel analiz — AI görseli GÖRÜYOR
  Future<ARRepairGuide?> _analyzeWithVision(
    String base64Image,
    List<String> detectedLabels,
    VehicleType vehicleType,
  ) async {
    final vehicleContext = vehicleType == VehicleType.motosiklet ? 'MOTOSİKLET' : 'OTOMOBİL';
    final labelsHint = detectedLabels.isNotEmpty ? 'Çevrimdışı model (ML Kit) şu etiketleri tahmin etti: ${detectedLabels.join(', ')}. Ancak bu etiketler YANLIŞ olabilir (örneğin yuvarlak bir radyatör fanı "tekerlek/jant" olarak algılanmış olabilir).' : '';

    final prompt = '''
Sen 20 yıllık tecrübeye sahip uzman bir araç tamircisisin. 
Sana bir $vehicleContext'ten çekilmiş fotoğraf gönderiyorum.
$labelsHint

Fotoğrafta gördüğün araç parçasını/bileşenini KENDİ GÖZLERİNLE DOĞRU ŞEKİLDE TANI.
Çevrimdışı modelin tahminlerine körü körüne güvenme.
Eğer bir bilgisayar ekranından çekilmiş bir fotoğraf veya alakasız bir nesne (insan, masa, sandalye) görüyorsan, ekranda gördüğün gerçek araç parçasını söyle (örneğin ekranda bir radyatör varsa radyatör de).
Fotoğrafta ne görüyorsan onu söyle. UYDURMA, gerçekten gördüğünü söyle.
Eğer fotoğraftaki parça hasarlıysa (örneğin patlak lastik), tamir veya değişim adımlarını kullanıcıya AR üzerinden fiziksel yönlendirme yapıyormuş gibi detaylı ver. Örneğin lastik için: "Krikoyu aracın altındaki şasi hizasına yerleştir, bijonları yıldız anahtar ile gevşet" gibi nokta atışı lokasyon/aletsel yönlendirmeler kullan.

SADECE aşağıdaki JSON formatında yanıt ver, başka hiçbir kelime yazma:
{
  "partName": "Fotoğrafta gördüğün parçanın Türkçe adı",
  "partDescription": "Bu parça ne işe yarar? (1-2 cümle)",
  "condition": "Fotoğraftaki parçanın görsel durum değerlendirmesi",
  "possibleIssues": ["Bu parçada oluşabilecek sorun 1", "Sorun 2", "Sorun 3"],
  "repairSteps": [
    {"step": 1, "title": "Adım başlığı", "description": "Detaylı açıklama", "warning": "Güvenlik uyarısı veya null", "videoUrl": "Açık kaynak/placeholder mp4 URL'si (Örn: https://flutter.github.io/assets-for-api-docs/assets/videos/butterfly.mp4) veya bu adım için uygun animasyon yoksa null"},
    {"step": 2, "title": "Adım başlığı", "description": "Detaylı açıklama", "warning": null, "videoUrl": null},
    {"step": 3, "title": "Adım başlığı", "description": "Detaylı açıklama", "warning": null, "videoUrl": null},
    {"step": 4, "title": "Adım başlığı", "description": "Detaylı açıklama", "warning": null, "videoUrl": null},
    {"step": 5, "title": "Adım başlığı", "description": "Detaylı açıklama", "warning": null, "videoUrl": null}
  ],
  "estimatedCost": "Tahmini maliyet (TL, Türkiye piyasası)",
  "difficulty": "Kolay/Orta/Zor",
  "safetyNotes": ["Güvenlik notu 1", "Güvenlik notu 2"]
}
''';

    final requestBody = {
      'model': ApiConfig.visionModel,
      'messages': [
        {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': prompt},
            {'type': 'image_url', 'image_url': {'url': 'data:image/jpeg;base64,$base64Image'}}
          ]
        }
      ],
      'temperature': 0.5,
      'max_tokens': 1200,
    };

    final response = await http.post(
      Uri.parse(ApiConfig.chatEndpoint),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${ApiConfig.apiKey}',
      },
      body: jsonEncode(requestBody),
    ).timeout(const Duration(seconds: 25));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final text = data['choices'][0]['message']['content'] as String;
      return _parseGuideJson(text);
    } else {
      throw Exception('Vision API hatası: ${response.statusCode}');
    }
  }

  /// 📝 Text modeli ile analiz (Vision başarısız olursa fallback)
  Future<ARRepairGuide?> _analyzeWithText(
    List<String> detectedLabels,
    VehicleType vehicleType,
  ) async {
    if (detectedLabels.isEmpty) return null;

    final vehicleContext = vehicleType == VehicleType.motosiklet ? 'MOTOSİKLET' : 'OTOMOBİL';
    final labelsText = detectedLabels.join(', ');

    final prompt = '''
Sen 20 yıllık tecrübeye sahip usta bir araç tamircisisin. Bir $vehicleContext'in kamerasıyla taratılan bölgede şu nesneler/parçalar algılandı: $labelsText

ÖNEMLİ KURALLAR:
- Algılanan nesne etiketlerine dayanarak olası bir araç parçasını mantıklı bir şekilde tahmin et.
- DİKKAT: "Wheel" (Tekerlek) etiketi, tekerleğin kendisi olabileceği gibi YUVARLAK olan başka bir parça da olabilir (örneğin Radyatör Fanı, Direksiyon, Devirdaim kasnağı). Sadece jant veya fren kaliperi demek zorunda değilsin.
- Eğer etiketler araçla alakasızsa (Örn: Masa, Sandalye, Kişi, Laptop) veya hiçbir etiket yoksa: "Araç parçası net algılanamadı, lütfen yakından tekrar tarayın." şeklinde bir değerlendirme yap ve parçayı "Belirlenemedi" olarak işaretle. Kesinlikle rastgele bir parça uydurma.
- Eğer mantıklı bir eşleşme varsa (Örn: Bottle -> Motor Yağı/Antifriz, Vehicle -> Kaporta/Far, Wheel -> Jant/Lastik/Radyatör Fanı), o parça için tamir/bakım rehberi üret.
- Türkiye piyasa fiyatlarını baz al.

SADECE aşağıdaki JSON formatında yanıt ver, başka hiçbir kelime yazma:
{
  "partName": "Parçanın spesifik Türkçe adı",
  "partDescription": "Bu parça ne işe yarar? (1-2 cümle)",
  "condition": "Olası durum değerlendirmesi",
  "possibleIssues": ["Olası sorun 1", "Olası sorun 2", "Olası sorun 3"],
  "repairSteps": [
    {"step": 1, "title": "Adım başlığı", "description": "Detaylı açıklama", "warning": "Güvenlik uyarısı veya null", "videoUrl": "Açık kaynak/placeholder mp4 URL'si veya null"},
    {"step": 2, "title": "Adım başlığı", "description": "Detaylı açıklama", "warning": null, "videoUrl": null},
    {"step": 3, "title": "Adım başlığı", "description": "Detaylı açıklama", "warning": null, "videoUrl": null},
    {"step": 4, "title": "Adım başlığı", "description": "Detaylı açıklama", "warning": null, "videoUrl": null},
    {"step": 5, "title": "Adım başlığı", "description": "Detaylı açıklama", "warning": null, "videoUrl": null}
  ],
  "estimatedCost": "Tahmini maliyet (TL, Türkiye piyasası)",
  "difficulty": "Kolay/Orta/Zor",
  "safetyNotes": ["Güvenlik notu 1", "Güvenlik notu 2"]
}
''';

    try {
      final requestBody = {
        'model': ApiConfig.model,
        'messages': [
          {'role': 'user', 'content': prompt},
        ],
        'temperature': 0.8,
        'max_tokens': 1200,
      };

      final response = await http.post(
        Uri.parse(ApiConfig.chatEndpoint),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${ApiConfig.apiKey}',
        },
        body: jsonEncode(requestBody),
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final text = data['choices'][0]['message']['content'] as String;
        return _parseGuideJson(text);
      } else {
        throw Exception('API yanıt hatası: ${response.statusCode}');
      }
    } catch (e) {
      return ARRepairGuide(
        partName: detectedLabels.first,
        partDescription: 'AI analizi başarısız oldu. Lütfen tekrar deneyin.',
        condition: 'Belirlenemedi',
        possibleIssues: ['AI analiz hatası: $e'],
        repairSteps: [
          ARRepairStep(step: 1, title: 'Tekrar Deneyin', description: 'AI\'ya Sor butonuna tekrar basın.', warning: null),
        ],
        estimatedCost: 'Belirlenemedi',
        difficulty: 'Belirlenemedi',
        safetyNotes: ['Araç üzerinde çalışırken her zaman dikkatli olun.'],
      );
    }
  }

  // ─────────────────────────────────────────────────────────────────
  //  AKILLI TAMİRCİ (GÖRSEL ANALİZ — Vision API)
  // ─────────────────────────────────────────────────────────────────

  /// Kameradan veya galeriden alınan fotoğrafı analiz eder
  /// Not: Şu an sadece prompt altyapısı hazırlandı. 
  /// İleride buraya base64 formatında image data eklenerek Vision API kullanılabilir.
  Future<String> analyzeCameraImage(String base64Image) async {
    const String visionPrompt = '''
Sen "Akıllı Tamir Asistanım" uygulamasının Akıllı Kamera modülüsün.
Kullanıcı sana aracının bir parçasının (veya motor blokunun, gösterge panelinin vs.) fotoğrafını gönderdi.
LÜTFEN fotoğrafı analiz et ve SADECE aşağıdaki Markdown formatında yapılandırılmış bir rapor ver. Başka hiçbir açıklama metni veya kelime yazma.

🛠️ **Tespit Edilen Parça/Sorun:** [Parça Adı veya Hata Lambası]
📖 **Bu Parça Ne İşe Yarar?:** [Parçanın araçtaki görevinin çok açıklayıcı anlatımı]
⚠️ **Olası Arıza Belirtileri:** [Bu parça bozulursa sürücü ne hisseder? Ses, koku, çekiş düşüklüğü vs.]
💡 **Asistanın Tavsiyesi & Bakım:** [Ne yapılmalı? Değişim mi, temizlik mi? Tahmini sanayi masrafı nedir?]
''';

    try {
      final requestBody = {
        'model': ApiConfig.model,
        'messages': [
          {
            'role': 'user',
            'content': [
              {'type': 'text', 'text': visionPrompt},
              {'type': 'image_url', 'image_url': {'url': 'data:image/jpeg;base64,$base64Image'}}
            ]
          }
        ],
        'temperature': 0.5,
        'max_tokens': 800,
      };

      final response = await http.post(
        Uri.parse(ApiConfig.chatEndpoint),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${ApiConfig.apiKey}',
        },
        body: jsonEncode(requestBody),
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['choices'][0]['message']['content'] as String;
      } else {
        throw Exception('Vision API yanıt hatası: ${response.statusCode}');
      }
    } catch (e) {
      return '🛠️ **Tespit Edilen Parça:** Analiz Edilemedi\n📖 **Hata:** Görsel işlenirken bir sorun oluştu.\n⚠️ **Detay:** ${e.toString().replaceAll('Exception: ', '')}';
    }
  }
}

// ─────────────────────────────────────────────────────────────────
//  AR TAMİR REHBERİ VERİ MODELLERİ
// ─────────────────────────────────────────────────────────────────

/// AR tamir rehberindeki tek bir adım
class ARRepairStep {
  final int step;
  final String title;
  final String description;
  final String? warning;
  final String? videoUrl; // Hologram animasyon linki (network)
  final String? videoAsset; // Yerel asset video yolu (örn: 'assets/videos/patlak_lastik.mp4')

  const ARRepairStep({
    required this.step,
    required this.title,
    required this.description,
    this.warning,
    this.videoUrl,
    this.videoAsset,
  });

  factory ARRepairStep.fromJson(Map<String, dynamic> json) {
    return ARRepairStep(
      step: json['step'] ?? 0,
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      warning: json['warning'],
      videoUrl: json['videoUrl'],
      videoAsset: json['videoAsset'],
    );
  }
}

/// AI'dan gelen tam tamir rehberi
class ARRepairGuide {
  final String partName;
  final String partDescription;
  final String condition;
  final List<String> possibleIssues;
  final List<ARRepairStep> repairSteps;
  final String estimatedCost;
  final String difficulty;
  final List<String> safetyNotes;

  const ARRepairGuide({
    required this.partName,
    required this.partDescription,
    required this.condition,
    required this.possibleIssues,
    required this.repairSteps,
    required this.estimatedCost,
    required this.difficulty,
    required this.safetyNotes,
  });

  factory ARRepairGuide.fromJson(Map<String, dynamic> json) {
    return ARRepairGuide(
      partName: json['partName'] ?? 'Bilinmeyen Parça',
      partDescription: json['partDescription'] ?? '',
      condition: json['condition'] ?? '',
      possibleIssues: json['possibleIssues'] != null
          ? List<String>.from(json['possibleIssues'])
          : [],
      repairSteps: json['repairSteps'] != null
          ? (json['repairSteps'] as List)
              .map((s) => ARRepairStep.fromJson(s))
              .toList()
          : [],
      estimatedCost: json['estimatedCost'] ?? 'Belirlenemedi',
      difficulty: json['difficulty'] ?? 'Orta',
      safetyNotes: json['safetyNotes'] != null
          ? List<String>.from(json['safetyNotes'])
          : [],
    );
  }
}
