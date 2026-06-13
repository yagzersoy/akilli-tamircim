import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:permission_handler/permission_handler.dart';
import 'main.dart' show VehicleType;
import 'ai_service.dart';
import 'freemium_config.dart';
import 'dart:convert';


// camera paketi — sadece mobilde kullanılır
import 'package:camera/camera.dart';
import 'package:video_player/video_player.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

/// Platform kontrolü: Kamera sadece Android/iOS'ta çalışır
bool get _isMobilePlatform {
  if (kIsWeb) return false;
  return defaultTargetPlatform == TargetPlatform.android ||
         defaultTargetPlatform == TargetPlatform.iOS;
}

/// ML Kit Image Labeling + Object Detection etiketlerini Türkçe'ye çeviren harita
const Map<String, String> _labelTranslations = {
  // Araç & Taşıt Etiketleri (Image Labeling 400+ modelden)
  'Car': 'Araç', 'Vehicle': 'Araç', 'Land vehicle': 'Kara Taşıtı',
  'Motor vehicle': 'Motorlu Taşıt', 'Automotive design': 'Otomotiv',
  'Vehicle door': 'Araç Kapısı', 'Automotive exterior': 'Dış Kaporta',
  'Automotive lighting': 'Araç Aydınlatma', 'Automotive tire': 'Araç Lastiği',
  'Automotive wheel system': 'Tekerlek Sistemi',
  'Bumper': 'Tampon', 'Grille': 'Panjur', 'Hood': 'Motor Kaputu',
  'Fender': 'Çamurluk', 'Trunk': 'Bagaj',
  'Wheel': 'Jant/Tekerlek', 'Tire': 'Lastik', 'Rim': 'Jant',
  'Truck': 'Kamyon', 'Bus': 'Otobüs', 'Van': 'Minibüs',
  // Motor & Mekanik
  'Engine': 'Motor', 'Machine': 'Makine', 'Auto part': 'Oto Parça',
  'Exhaust': 'Egzoz', 'Pipe': 'Boru',
  // İki Tekerlekli
  'Motorcycle': 'Motosiklet', 'Bicycle': 'Bisiklet',
  'Bicycle wheel': 'Bisiklet Tekerleği',
  // Diğer (sık algılananlar)
  'Person': 'Kişi', 'Bottle': 'Şişe/Kap', 'Dog': 'Köpek', 'Cat': 'Kedi',
  'Phone': 'Telefon', 'Laptop': 'Laptop',
  // Genel
  'Metal': 'Metal', 'Steel': 'Çelik', 'Aluminium': 'Alüminyum',
  'Headlamp': 'Far', 'Light': 'Işık/Lamba',
  'Mirror': 'Ayna', 'Glass': 'Cam', 'Window': 'Pencere/Cam',
  'Tool': 'Alet', 'Wrench': 'Anahtar', 'Screw': 'Vida',
};

/// Etiket rengini belirle (Image Labeling etiketleri için genişletildi)
Color _getLabelColor(String label) {
  final l = label.toLowerCase();
  // Araç genel
  if (l.contains('car') || l.contains('vehicle') || l.contains('truck') || l.contains('bus') || l.contains('van') || l.contains('automotive')) {
    return Colors.cyanAccent;
  }
  // Tekerlek / Lastik
  if (l.contains('wheel') || l.contains('tire') || l.contains('rim')) {
    return Colors.orangeAccent;
  }
  // Motor / Mekanik
  if (l.contains('engine') || l.contains('machine') || l.contains('auto part') || l.contains('exhaust')) {
    return Colors.redAccent;
  }
  // Kaporta parçaları
  if (l.contains('bumper') || l.contains('hood') || l.contains('fender') || l.contains('trunk') || l.contains('grille') || l.contains('door')) {
    return Colors.tealAccent;
  }
  // Aydınlatma
  if (l.contains('headlamp') || l.contains('light') || l.contains('lamp')) {
    return Colors.yellowAccent;
  }
  // İki tekerlekli
  if (l.contains('motorcycle') || l.contains('bicycle')) {
    return Colors.greenAccent;
  }
  // Kişi
  if (l == 'person') {
    return Colors.blueAccent;
  }
  return Colors.amber;
}

// ═══════════════════════════════════════════════════════════════
//  AR GRID OVERLAY PAINTER — Holografik grid çizer
// ═══════════════════════════════════════════════════════════════
class _ARGridPainter extends CustomPainter {
  final double opacity;
  
  _ARGridPainter({this.opacity = 0.08});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.cyanAccent.withValues(alpha: opacity)
      ..strokeWidth = 0.5;

    // Yatay çizgiler
    final hCount = 12;
    for (int i = 1; i < hCount; i++) {
      final y = size.height * i / hCount;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    // Dikey çizgiler
    final vCount = 8;
    for (int i = 1; i < vCount; i++) {
      final x = size.width * i / vCount;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ═══════════════════════════════════════════════════════════════
//  SCAN LINE PAINTER — Tarama çizgisi animasyonu
// ═══════════════════════════════════════════════════════════════
class _ScanLinePainter extends CustomPainter {
  final double progress; // 0.0 - 1.0
  final Color color;

  _ScanLinePainter({required this.progress, this.color = Colors.cyanAccent});

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * progress;
    
    // Ana çizgi
    final mainPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.transparent,
          color.withValues(alpha: 0.8),
          color,
          color.withValues(alpha: 0.8),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, y - 1, size.width, 2));
    canvas.drawRect(Rect.fromLTWH(0, y - 1, size.width, 2), mainPaint);

    // Glow efekti
    final glowPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          color.withValues(alpha: 0.15),
          color.withValues(alpha: 0.05),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, y - 40, size.width, 80));
    canvas.drawRect(Rect.fromLTWH(0, y - 40, size.width, 80), glowPaint);
  }

  @override
  bool shouldRepaint(_ScanLinePainter oldDelegate) => oldDelegate.progress != progress;
}


/// Gerçek kamera önizlemesi ile AR Akıllı Tamirci ekranı.
class SmartMechanicScreen extends StatefulWidget {
  final VehicleType vehicleType;
  final ARRepairGuide? initialGuide;

  const SmartMechanicScreen({super.key, required this.vehicleType, this.initialGuide});

  @override
  State<SmartMechanicScreen> createState() => _SmartMechanicScreenState();
}

class _SmartMechanicScreenState extends State<SmartMechanicScreen> 
    with WidgetsBindingObserver, TickerProviderStateMixin {
  bool _isCameraOpen = false;
  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  bool _isCameraInitializing = false;
  String? _cameraError;

  // ML Kit Object Detection + Image Labeling
  ObjectDetector? _objectDetector;
  ImageLabeler? _imageLabeler;
  bool _isBusy = false;
  List<DetectedObject> _detectedObjects = [];
  List<ImageLabel> _imageLabels = [];
  int _frameSkipCounter = 0;
  String? _detectionError;

  // Performans: setState throttle — UI güncellemelerini sınırla
  DateTime _lastUIUpdate = DateTime.now();

  // Otomatik hologram tetikleme — algılanan etiketlere göre
  bool _autoGuideTriggered = false;
  DateTime? _lastAutoTrigger;
  
  // AI Analiz Durumu
  final AiService _aiService = AiService();
  bool _isAnalyzing = false;
  ARRepairGuide? _repairGuide;
  String? _aiPartName;
  bool _visionUsed = false; // Vision API kullanıldı mı?
  
  // AR Tamir Rehberi Adım Kontrolü
  int _currentRepairStep = 0;
  bool _showRepairSteps = false;

  // Hologram Video Player
  VideoPlayerController? _videoController;
  bool _isVideoLoading = false;
  String? _currentVideoUrl; // Mevcut yüklü video URL'sini takip eder


  // Animasyon Kontrolleri
  late AnimationController _scanLineController;
  late AnimationController _pulseController;
  late Animation<double> _scanAnimation;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    
    // Tarama çizgisi animasyonu
    _scanLineController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    )..repeat();
    _scanAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _scanLineController, curve: Curves.linear),
    );

    // Nabız animasyonu
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _initializeDetector();

    // Admin modu (Hologram Testi)
    if (widget.initialGuide != null) {
      _repairGuide = widget.initialGuide;
      _aiPartName = _repairGuide!.partName;
      _showRepairSteps = true;
      _currentRepairStep = 0;
      _visionUsed = true;
      
      // Kamerayı gerçekten başlat ki AR hissi oluşsun
      Future.microtask(() => _openCamera());
      
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _updateHologramVideo();
      });
    }
  }

  void _initializeDetector() {
    try {
      // Object Detection — bounding box pozisyonları için
      final odOptions = ObjectDetectorOptions(
        mode: DetectionMode.stream,
        classifyObjects: true,
        multipleObjects: true,
      );
      _objectDetector = ObjectDetector(options: odOptions);

      // Image Labeling — gerçek etiketler için (400+ kategori: Car, Wheel, Engine...)
      final ilOptions = ImageLabelerOptions(confidenceThreshold: 0.4);
      _imageLabeler = ImageLabeler(options: ilOptions);
    } catch (e) {
      debugPrint('[SmartMechanic] ML Kit başlatılamadı: $e');
      if (mounted) {
        setState(() => _detectionError = 'ML Kit başlatılamadı: $e');
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _objectDetector?.close();
    _imageLabeler?.close();
    _cameraController?.dispose();
    _videoController?.dispose();
    _currentVideoUrl = null;
    _scanLineController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isMobilePlatform) return;
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;

    if (state == AppLifecycleState.inactive) {
      _cameraController?.dispose();
      _cameraController = null;
    } else if (state == AppLifecycleState.resumed) {
      if (_isCameraOpen) _initializeCamera();
    }
  }

  Future<void> _openCamera() async {
    if (!_isMobilePlatform) {
      setState(() => _isCameraOpen = true);
      return;
    }

    setState(() { _isCameraInitializing = true; _cameraError = null; });

    PermissionStatus cameraStatus = await Permission.camera.request();
    if (cameraStatus != PermissionStatus.granted) {
      setState(() {
        _isCameraInitializing = false;
        _cameraError = 'Kamera izni reddedildi.\nAyarlardan kamera iznini etkinleştirin.';
      });
      return;
    }
    await _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        setState(() { _isCameraInitializing = false; _cameraError = 'Kullanılabilir kamera bulunamadı.'; });
        return;
      }

      CameraDescription selectedCamera = _cameras.firstWhere(
        (cam) => cam.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras.first,
      );

      // ✅ ML Kit için düşük çözünürlük — batarya ve performans optimizasyonu
      // Preview yüksek çözünürlükte görünür, ML inference düşük çözünürlükte çalışır
      _cameraController = CameraController(
        selectedCamera, ResolutionPreset.low,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
      );

      await _cameraController!.initialize();
      if (!mounted) return;
      await _cameraController!.startImageStream(_processCameraImage);

      setState(() { _isCameraOpen = true; _isCameraInitializing = false; });
    } catch (e) {
      setState(() { _isCameraInitializing = false; _cameraError = 'Kamera başlatılamadı: $e'; });
    }
  }

  Future<void> _processCameraImage(CameraImage image) async {
    if (_isBusy) return;
    _frameSkipCounter++;
    // ✅ Frame skip: 6 frame'de 1'i işle (~5 FPS ML inference @ 30 FPS kamera)
    // Batarya tüketimini ve cihaz ısınmasını önemli ölçüde azaltır
    if (_frameSkipCounter % 6 != 0) return;
    _isBusy = true;

    final inputImage = _inputImageFromCameraImage(image);
    if (inputImage == null) { _isBusy = false; return; }

    try {
      // 1) Object Detection — bounding box pozisyonları
      List<DetectedObject> objects = [];
      if (_objectDetector != null) {
        objects = await _objectDetector!.processImage(inputImage);
      }

      // 2) Image Labeling — gerçek etiketler (Car, Wheel, Engine...)
      List<ImageLabel> labels = [];
      if (_imageLabeler != null) {
        labels = await _imageLabeler!.processImage(inputImage);
      }

      // ✅ setState throttle: UI güncellemelerini 200ms'de bir sınırla
      // Her frame'de setState çağırmak UI jank'a neden olur
      if (mounted) {
        final now = DateTime.now();
        if (now.difference(_lastUIUpdate).inMilliseconds >= 200) {
          _lastUIUpdate = now;
          setState(() {
            _detectedObjects = objects;
            _imageLabels = labels;
            _detectionError = null;
          });

          // ✅ Otomatik hologram tetikleme — lastik/motor algılanınca
          _checkAutoHologramTrigger(labels);
        }
      }
    } catch (e) {
      if (mounted) setState(() => _detectionError = 'Algılama hatası: $e');
    }
    _isBusy = false;
  }

  /// ML Kit etiketlerine göre otomatik hologram tetikleme diyaloğu
  /// - Lastik/Tire algılanırsa → "Patlak lastik algılandı!" diyaloğu
  /// - Motor/Engine/Hood algılanırsa → "Motor algılandı!" diyaloğu
  void _checkAutoHologramTrigger(List<ImageLabel> labels) {
    // Zaten bir rehber açıksa veya analiz devam ediyorsa tetikleme
    if (_showRepairSteps || _isAnalyzing || _repairGuide != null) return;

    // Son tetiklemeden 10 saniye geçmemişse tekrar tetikleme (spam engeli)
    final now = DateTime.now();
    if (_lastAutoTrigger != null && now.difference(_lastAutoTrigger!).inSeconds < 10) return;

    // Etiketleri tara — yüksek güvenilirlikle algılananları kontrol et
    for (final label in labels) {
      final name = label.label.toLowerCase();
      final confidence = label.confidence;

      // Minimum %50 güvenilirlik gerekli
      if (confidence < 0.50) continue;

      // LASTIK / TEKERLEK algılanırsa → Onay diyaloğu göster
      if (name.contains('tire') || name.contains('wheel') || name.contains('automotive tire') || name.contains('automotive wheel')) {
        _lastAutoTrigger = now;
        _showHologramConfirmDialog(
          title: '🔧 Patlak Lastik Algılandı!',
          message: 'Kamera ile lastik/tekerlek algılandı.\nTamir hologramı açılsın mı?',
          guide: _createAutoTireGuide(),
        );
        return;
      }

      // MOTOR / KAPUT algılanırsa → Onay diyaloğu göster
      if (name.contains('engine') || name.contains('hood') || name.contains('motor') || name.contains('machine') || name.contains('auto part')) {
        _lastAutoTrigger = now;
        _showHologramConfirmDialog(
          title: '🛢️ Motor / Kaput Altı Algılandı!',
          message: 'Kamera ile motor bölgesi algılandı.\nYağ kontrol hologramı açılsın mı?',
          guide: _createAutoOilGuide(),
        );
        return;
      }
    }
  }

  /// Kullanıcıya hologram açma onayı soran diyalog
  void _showHologramConfirmDialog({
    required String title,
    required String message,
    required ARRepairGuide guide,
  }) {
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151A26),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.cyanAccent.withValues(alpha: 0.5), width: 1.5),
        ),
        title: Text(
          title,
          style: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.cyanAccent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.view_in_ar, color: Colors.cyanAccent, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      message,
                      style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${guide.partName} — ${guide.difficulty} seviye',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Hayır',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontWeight: FontWeight.w600),
            ),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.cyanAccent.withValues(alpha: 0.2),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              side: const BorderSide(color: Colors.cyanAccent, width: 1),
            ),
            icon: const Icon(Icons.play_circle_filled, color: Colors.cyanAccent, size: 20),
            label: const Text('Evet, Aç', style: TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold)),
            onPressed: () {
              Navigator.pop(ctx);
              _triggerAutoGuide(guide);
            },
          ),
        ],
      ),
    );
  }

  /// Otomatik rehberi aktifleştir ve hologram videoyu başlat
  void _triggerAutoGuide(ARRepairGuide guide) {
    if (!mounted) return;
    setState(() {
      _repairGuide = guide;
      _aiPartName = guide.partName;
      _showRepairSteps = true;
      _currentRepairStep = 0;
      _autoGuideTriggered = true;
    });
    _updateHologramVideo();
  }

  /// Otomatik tetikleme için lastik tamiri rehberi
  ARRepairGuide _createAutoTireGuide() {
    return ARRepairGuide(
      partName: "Lastik / Tekerlek",
      partDescription: "Aracın yola temasını sağlayan ve sürüş güvenliği için kritik parça.",
      condition: "Patlak / Hasar Algılandı",
      possibleIssues: ["Çivi batması", "Yanak yırtılması", "Sibop arızası"],
      estimatedCost: "250 TL (Yama) - 2.500 TL (Yeni Lastik)",
      difficulty: "Kolay",
      safetyNotes: [
        "Aracı düz ve güvenli bir zemine çekin.",
        "El frenini sıkıca çekin ve dörtlü flaşörleri yakın.",
      ],
      repairSteps: [
        const ARRepairStep(
          step: 1,
          title: "Güvenlik Önlemleri",
          description: "Aracın arkasına reflektör yerleştirin. Yedek lastiği ve krikoyu bagajdan çıkarın.",
          warning: "Trafik akış yönünde durmamaya özen gösterin.",
          videoAsset: "assets/videos/bana_patlak_lastik_seneryosund.mp4",
        ),
        const ARRepairStep(
          step: 2,
          title: "Kriko Yerleşimi ve Araç Kaldırma",
          description: "Krikoyu şasi kaldırma noktasına yerleştirin. Aracı güvenli yüksekliğe kaldırın.",
          warning: "Krikoyu plastik marşpiyele değil, metal şasiye oturtun.",
          videoAsset: "assets/videos/bana_patlak_lastik_seneryosund.mp4",
        ),
        const ARRepairStep(
          step: 3,
          title: "Bijonların Sökülmesi",
          description: "Bijonları tamamen söküp patlak lastiği çıkarın. Yedek lastiği takın.",
          videoAsset: "assets/videos/bana_patlak_lastik_seneryosund.mp4",
        ),
      ],
    );
  }

  /// Otomatik tetikleme için yağ kontrol rehberi
  ARRepairGuide _createAutoOilGuide() {
    return ARRepairGuide(
      partName: "Motor Yağı Sistemi",
      partDescription: "Motorun iç parçalarını yağlayarak sürtünmeyi azaltan ve motoru soğutan hayati sistem.",
      condition: "Motor / Kaput Altı Algılandı",
      possibleIssues: [
        "Piston segmanı aşınması",
        "Supap keçesi sertleşmesi",
        "Karter contası sızıntısı",
      ],
      estimatedCost: "500 TL (Yağ değişimi) - 15.000 TL (Üst revizyon)",
      difficulty: "Orta",
      safetyNotes: [
        "Motor sıcakken yağ kapağını açmayın, yanık riski vardır.",
        "Atık yağı doğaya dökmeyin, geri dönüşüm noktasına teslim edin.",
      ],
      repairSteps: [
        const ARRepairStep(
          step: 1,
          title: "Yağ Seviye Kontrolü",
          description: "Aracı düz zemine park edin, motoru durdurup 5 dakika bekleyin. Yağ çubuğunu çıkarıp seviyeyi kontrol edin.",
          warning: "Motor çalışırken yağ çubuğuna dokunmayın.",
          videoAsset: "assets/videos/bana_yag_eksilten_bi_arabanin.mp4",
        ),
        const ARRepairStep(
          step: 2,
          title: "Egzoz Duman Kontrolü",
          description: "Motoru çalıştırın ve egzozdan çıkan dumanı gözlemleyin. Mavimsi duman yağ yanması anlamına gelir.",
          warning: "Egzoz gazı solumayın, açık alanda kontrol edin.",
          videoAsset: "assets/videos/bana_yag_eksilten_bi_arabanin.mp4",
        ),
        const ARRepairStep(
          step: 3,
          title: "Alt Karter ve Conta Kontrolü",
          description: "Aracın altında karter bölgesinde yağ sızıntısı olup olmadığını kontrol edin.",
          warning: "Kriko üzerindeyken altına girmeyin, sehpa kullanın.",
          videoAsset: "assets/videos/bana_yag_eksilten_bi_arabanin.mp4",
        ),
      ],
    );
  }

  InputImage? _inputImageFromCameraImage(CameraImage image) {
    if (_cameraController == null) return null;
    final camera = _cameraController!.description;
    final sensorOrientation = camera.sensorOrientation;
    
    final orientations = {
      DeviceOrientation.portraitUp: 0, DeviceOrientation.landscapeLeft: 90,
      DeviceOrientation.portraitDown: 180, DeviceOrientation.landscapeRight: 270,
    };

    InputImageRotation? rotation;
    if (Platform.isIOS) {
      rotation = InputImageRotationValue.fromRawValue(sensorOrientation);
    } else if (Platform.isAndroid) {
      var comp = orientations[_cameraController!.value.deviceOrientation];
      if (comp == null) return null;
      if (camera.lensDirection == CameraLensDirection.front) {
        comp = (sensorOrientation + comp) % 360;
      } else {
        comp = (sensorOrientation - comp + 360) % 360;
      }
      rotation = InputImageRotationValue.fromRawValue(comp);
    }
    if (rotation == null) return null;

    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (image.planes.isEmpty) return null;

    return InputImage.fromBytes(
      bytes: image.planes[0].bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format ?? InputImageFormat.nv21,
        bytesPerRow: image.planes[0].bytesPerRow,
      ),
    );
  }

  void _closeCamera() {
    _cameraController?.dispose();
    _cameraController = null;
    _videoController?.dispose();
    _videoController = null;
    _currentVideoUrl = null;
    setState(() {
      _isCameraOpen = false;
      _detectedObjects = [];
      _imageLabels = [];
      _repairGuide = null;
      _aiPartName = null;
      _showRepairSteps = false;
      _currentRepairStep = 0;
      _visionUsed = false;
      _isVideoLoading = false;
      _autoGuideTriggered = false;
      _lastAutoTrigger = null;
    });
  }

  /// 📸 Fotoğraf çekip AI Vision'a gönder
  Future<void> _captureAndAnalyze() async {
    setState(() {
      _isAnalyzing = true;
      _repairGuide = null;
      _aiPartName = null;
      _showRepairSteps = false;
      _currentRepairStep = 0;
      _visionUsed = false;
      _updateHologramVideo();
    });

    try {
      String? base64Image;

      // Mobilde gerçek fotoğraf çek
      if (_isMobilePlatform && _cameraController != null && _cameraController!.value.isInitialized) {
        try {
          // Image stream'i durdur, fotoğraf çek, stream'i tekrar başlat
          await _cameraController!.stopImageStream();
          final XFile photo = await _cameraController!.takePicture();
          final bytes = await photo.readAsBytes();
          
          // Görüntüyü boyutlandır/sıkıştır ki API sınırlarına takılmasın (Vision API genelde 4MB altı ister)
          final img.Image? capturedImage = img.decodeImage(bytes);
          if (capturedImage != null) {
            // Maksimum 800 piksele boyutlandır
            final img.Image resizedImage = img.copyResize(capturedImage, width: 800);
            final List<int> compressedBytes = img.encodeJpg(resizedImage, quality: 75);
            base64Image = base64Encode(compressedBytes);
            debugPrint('[SmartMechanic] Fotoğraf çekildi ve sıkıştırıldı: ${compressedBytes.length} bytes');
          } else {
            base64Image = base64Encode(bytes);
            debugPrint('[SmartMechanic] Fotoğraf çekildi: ${bytes.length} bytes');
          }

          // Stream'i tekrar başlat
          await _cameraController!.startImageStream(_processCameraImage);
        } catch (e) {
          debugPrint('[SmartMechanic] Fotoğraf çekme hatası: $e');
          // Stream'i tekrar başlatmayı dene
          try { await _cameraController!.startImageStream(_processCameraImage); } catch (_) {}
        }
      }

      // Algılanan etiketleri topla (Image Labeling + Object Detection)
      List<String> detectedLabels = [];
      // Önce Image Labeling etiketlerini ekle (daha doğru etiketler)
      for (final label in _imageLabels) {
        detectedLabels.add('${label.label} (%${(label.confidence * 100).toInt()})');
      }
      // Object Detection etiketlerini de ekle
      for (final obj in _detectedObjects) {
        for (final label in obj.labels) {
          final text = '${label.text} (%${(label.confidence * 100).toInt()})';
          if (!detectedLabels.contains(text)) {
            detectedLabels.add(text);
          }
        }
      }
      if (detectedLabels.isEmpty) {
        bool isMoto = widget.vehicleType == VehicleType.motosiklet;
        detectedLabels.add(isMoto ? 'Motosiklet parçası' : 'Araç parçası');
      }

      // AI Analiz — Vision varsa kullan, yoksa text modeline düş
      final guide = await _aiService.analyzeDetectedObject(
        detectedLabels: detectedLabels,
        vehicleType: widget.vehicleType,
        base64Image: base64Image,
      );
      if (mounted && guide != null) {
        setState(() {
          _repairGuide = guide;
          _aiPartName = guide.partName;
          _isAnalyzing = false;
          _showRepairSteps = true;
          _currentRepairStep = 0;
          _visionUsed = base64Image != null;
          _updateHologramVideo();
        });
      } else {
        setState(() => _isAnalyzing = false);
      }
    } catch (e) {
      debugPrint('[SmartMechanic] AI analiz hatası: $e');
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      appBar: AppBar(
        title: const Text("Akıllı Tamirci AR"),
        actions: [
          if (_isCameraOpen && (_imageLabels.isNotEmpty || _detectedObjects.isNotEmpty))
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.greenAccent.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.greenAccent, width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.visibility, size: 14, color: Colors.greenAccent),
                  const SizedBox(width: 4),
                  Text('${_imageLabels.length} etiket', style: const TextStyle(color: Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          if (_isCameraOpen && _aiPartName != null)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.cyanAccent.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.cyanAccent, width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_visionUsed ? Icons.remove_red_eye : Icons.auto_awesome, size: 14, color: Colors.cyanAccent),
                  const SizedBox(width: 4),
                  Text(_aiPartName!, style: const TextStyle(color: Colors.cyanAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
        ],
      ),
      body: _isCameraOpen ? _buildARCameraView() : _buildIntroView(),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  GİRİŞ EKRANI
  // ═══════════════════════════════════════════════════════════════
  Widget _buildIntroView() {
    bool isMoto = widget.vehicleType == VehicleType.motosiklet;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_cameraError != null)
              Container(
                padding: const EdgeInsets.all(16), margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.redAccent),
                    const SizedBox(width: 12),
                    Expanded(child: Text(_cameraError!, style: const TextStyle(color: Colors.redAccent, fontSize: 14))),
                  ],
                ),
              ),

            // Holografik ikon
            AnimatedBuilder(
              animation: _pulseAnimation,
              builder: (context, child) {
                return Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF151A26),
                    border: Border.all(color: Colors.cyanAccent.withValues(alpha: 0.3 + _pulseAnimation.value * 0.3), width: 2),
                    boxShadow: [
                      BoxShadow(color: Colors.cyanAccent.withValues(alpha: 0.1 + _pulseAnimation.value * 0.15), blurRadius: 30, spreadRadius: 5),
                    ],
                  ),
                  child: const Icon(Icons.view_in_ar, size: 80, color: Colors.cyanAccent),
                );
              },
            ),
            const SizedBox(height: 24),
            const Text("AR Akıllı Tamirci", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 1)),
            const SizedBox(height: 8),
            Text(
              isMoto
                  ? "Kameranızı motor parçalarına doğrultun.\nAI görüntüyü analiz edip parçayı tanımlayacak."
                  : "Kameranızı araç parçalarına doğrultun.\nAI görüntüyü analiz edip parçayı tanımlayacak.",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 14),
            ),

            const SizedBox(height: 30),

            // Özellik kartları
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF151A26),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.cyanAccent.withValues(alpha: 0.15)),
              ),
              child: Column(
                children: [
                  _buildFeatureRow(Icons.remove_red_eye, 'Vision AI', 'Kameradan fotoğraf çekip AI\'a gönderir', Colors.cyanAccent),
                  const Divider(color: Colors.white12, height: 16),
                  _buildFeatureRow(Icons.view_in_ar, 'AR Overlay', 'Holografik tarama ve hedef retikülleri', Colors.blueAccent),
                  const Divider(color: Colors.white12, height: 16),
                  _buildFeatureRow(Icons.build, 'Tamir Rehberi', 'Adım adım interaktif AR tamir talimatları', Colors.greenAccent),
                  const Divider(color: Colors.white12, height: 16),
                  _buildFeatureRow(Icons.shield, 'Güvenlik', 'Otomatik güvenlik uyarıları ve notlar', Colors.orangeAccent),
                ],
              ),
            ),

            if (!_isMobilePlatform) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.orange, size: 20),
                    SizedBox(width: 10),
                    Expanded(child: Text('Masaüstünde simüle edilmiş görünüm açılacak.\nGerçek kamera ve Vision AI için Android cihazda çalıştırın.', style: TextStyle(color: Colors.orange, fontSize: 12))),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 30),

            if (_isCameraInitializing)
              const Column(
                children: [
                  CircularProgressIndicator(color: Colors.cyanAccent),
                  SizedBox(height: 16),
                  Text("Kamera açılıyor...", style: TextStyle(color: Colors.cyanAccent)),
                ],
              )
            else
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.cyanAccent.withValues(alpha: 0.2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    side: const BorderSide(color: Colors.cyanAccent, width: 1.5),
                  ),
                  icon: const Icon(Icons.camera_alt, color: Colors.cyanAccent, size: 22),
                  label: Text(
                    _isMobilePlatform ? "AR Kamerasını Aç" : "Simüle AR Görünümü Aç",
                    style: const TextStyle(fontSize: 16, color: Colors.cyanAccent, fontWeight: FontWeight.bold),
                  ),
                  onPressed: _openCamera,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureRow(IconData icon, String title, String desc, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13)),
              Text(desc, style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11)),
            ],
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  AR KAMERA GÖRÜNÜMÜ — HOLOGRAFİK OVERLAY
  // ═══════════════════════════════════════════════════════════════
  Widget _buildARCameraView() {
    return Stack(
      children: [
        // === KAMERA ===
        _buildCameraLayer(),

        // === HOLOGRAFİK GRID OVERLAY ===
        Positioned.fill(
          child: CustomPaint(painter: _ARGridPainter(opacity: 0.06)),
        ),

        // === TARAMA ÇİZGİSİ ANİMASYONU ===
        if (!_showRepairSteps)
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _scanAnimation,
              builder: (context, _) {
                return CustomPaint(
                  painter: _ScanLinePainter(
                    progress: _scanAnimation.value,
                    color: _isAnalyzing ? Colors.orangeAccent : Colors.cyanAccent,
                  ),
                );
              },
            ),
          ),

        // === BOUNDING BOX OVERLAY ===
        if (_isMobilePlatform && _detectedObjects.isNotEmpty && _cameraController != null)
          ..._buildBoundingBoxOverlays(),

        // === ÜST HUD BAR ===
        _buildTopHUD(),

        // === ALGILAMA DURUMU (Image Labeling etiketleri) ===
        if ((_imageLabels.isNotEmpty || _detectedObjects.isNotEmpty) && _aiPartName == null)
          Positioned(
            top: 100, left: 16, right: 16,
            child: _buildDetectionChips(),
          ),

        // === AI SONUÇ PANEL (Üst overlay) ===
        if (_aiPartName != null && !_showRepairSteps)
          Positioned(
            top: 100, left: 16, right: 16,
            child: _buildAIResultPanel(),
          ),

        // === HOLOGRAM VİDEO ===
        if (_showRepairSteps)
          _buildHologramVideo(),

        // === HATA MESAJI ===
        if (_detectionError != null)
          Positioned(
            top: 140, left: 20, right: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber, color: Colors.white, size: 16),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_detectionError!, style: const TextStyle(color: Colors.white, fontSize: 11))),
                ],
              ),
            ),
          ),

        // === AR TAMİR REHBERİ ADIM ADIM ===
        if (_showRepairSteps && _repairGuide != null && _repairGuide!.repairSteps.isNotEmpty)
          _buildRepairStepOverlay(),

        // === ALT KONTROL BUTONLARI ===
        if (!_showRepairSteps)
          _buildBottomControls(),

        // === FREEMİUM BANNER (en üst katman) ===
        if (!FreemiumConfig.isProUser)
          _buildFreemiumBanner(),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  ÜST HUD BAR
  // ═══════════════════════════════════════════════════════════════
  Widget _buildTopHUD() {
    return Positioned(
      top: 10, left: 16, right: 16,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Sol: Mod etiketi
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.cyanAccent.withValues(alpha: 0.3)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.view_in_ar, size: 14, color: Colors.cyanAccent),
                SizedBox(width: 6),
                Text("AR MODU", style: TextStyle(color: Colors.cyanAccent, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1)),
              ],
            ),
          ),
          // Sağ: Canlı/Simülasyon
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _pulseAnimation,
                  builder: (context, _) {
                    return Icon(
                      Icons.fiber_manual_record,
                      color: _isMobilePlatform 
                          ? Colors.redAccent.withValues(alpha: 0.5 + _pulseAnimation.value * 0.5) 
                          : Colors.orange,
                      size: 12,
                    );
                  },
                ),
                const SizedBox(width: 6),
                Text(
                  _isMobilePlatform ? "CANLI" : "SİMÜLASYON",
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  ALGILAMA ETİKET CHİP'LERİ
  // ═══════════════════════════════════════════════════════════════
  Widget _buildDetectionChips() {
    // Araçla ilgili etiketleri filtrele ve öne çıkar
    final vehicleKeywords = {'car', 'vehicle', 'land vehicle', 'motor vehicle', 'automotive',
      'wheel', 'tire', 'engine', 'bumper', 'hood', 'trunk', 'fender', 'grille',
      'truck', 'bus', 'van', 'motorcycle', 'bicycle', 'auto part', 'exhaust',
      'headlamp', 'mirror', 'metal', 'steel', 'aluminium', 'rim',
      'automotive design', 'automotive exterior', 'automotive lighting',
      'automotive tire', 'automotive wheel system', 'vehicle door'};

    final vehicleLabels = <ImageLabel>[];
    final otherLabels = <ImageLabel>[];

    for (final label in _imageLabels) {
      if (vehicleKeywords.contains(label.label.toLowerCase())) {
        vehicleLabels.add(label);
      } else {
        otherLabels.add(label);
      }
    }

    final bool hasVehicle = vehicleLabels.isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: hasVehicle ? Colors.greenAccent.withValues(alpha: 0.5) : Colors.cyanAccent.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(hasVehicle ? Icons.directions_car : Icons.sensors, size: 16,
                color: hasVehicle ? Colors.greenAccent : Colors.cyanAccent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hasVehicle
                    ? "🚗 Araç/Parça Algılandı — Detaylı analiz için dokun"
                    : "Taranıyor... Kamerayı araç parçalarına doğrultun",
                  style: TextStyle(
                    color: hasVehicle ? Colors.greenAccent : Colors.cyanAccent,
                    fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6, runSpacing: 6,
            children: [
              // Önce araç etiketlerini göster
              ...vehicleLabels.take(5).map((label) {
                final turkce = _labelTranslations[label.label] ?? label.label;
                final confidence = (label.confidence * 100).toInt();
                final color = _getLabelColor(label.label);
                return GestureDetector(
                  onTap: _isAnalyzing ? null : _captureAndAnalyze,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: color.withValues(alpha: 0.8)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.directions_car, size: 10, color: color),
                        const SizedBox(width: 5),
                        Text('$turkce %$confidence', style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                );
              }),
              // Sonra diğer etiketleri göster (max 3)
              ...otherLabels.take(3).map((label) {
                final turkce = _labelTranslations[label.label] ?? label.label;
                final confidence = (label.confidence * 100).toInt();
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.fiber_manual_record, size: 8, color: Colors.white.withValues(alpha: 0.6)),
                      const SizedBox(width: 5),
                      Text('$turkce %$confidence', style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11)),
                    ],
                  ),
                );
              }),
            ],
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  AI SONUÇ PANELİ — Holografik veri paneli
  // ═══════════════════════════════════════════════════════════════
  Widget _buildAIResultPanel() {
    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, _) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.cyanAccent.withValues(alpha: 0.4 + _pulseAnimation.value * 0.3),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(color: Colors.cyanAccent.withValues(alpha: 0.1 + _pulseAnimation.value * 0.05), blurRadius: 20, spreadRadius: 2),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Başlık satırı
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.cyanAccent.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      _visionUsed ? Icons.remove_red_eye : Icons.auto_awesome,
                      color: Colors.cyanAccent, size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _aiPartName!,
                          style: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        Text(
                          _visionUsed ? '📸 Vision AI ile tanımlandı' : '🤖 ML Kit + AI ile tanımlandı',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  if (_repairGuide != null) _buildDifficultyBadge(_repairGuide!.difficulty),
                ],
              ),
              if (_repairGuide != null) ...[
                const SizedBox(height: 10),
                Text(_repairGuide!.partDescription, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12)),
                const SizedBox(height: 8),
                // Maliyet ve durum
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.greenAccent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.attach_money, color: Colors.greenAccent, size: 14),
                          Text(_repairGuide!.estimatedCost, style: const TextStyle(color: Colors.greenAccent, fontSize: 10, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _repairGuide!.condition,
                        style: TextStyle(color: Colors.orangeAccent.withValues(alpha: 0.8), fontSize: 10),
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                // Olası sorunlar
                if (_repairGuide!.possibleIssues.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ...(_repairGuide!.possibleIssues.take(2).map((issue) => Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Row(
                      children: [
                        const Icon(Icons.warning_amber, color: Colors.orangeAccent, size: 12),
                        const SizedBox(width: 6),
                        Expanded(child: Text(issue, style: const TextStyle(color: Colors.orangeAccent, fontSize: 10), maxLines: 1, overflow: TextOverflow.ellipsis)),
                      ],
                    ),
                  ))),
                ],
              ],
            ],
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  ALT KONTROL BUTONLARI
  // ═══════════════════════════════════════════════════════════════
  Widget _buildBottomControls() {
    return Positioned(
      bottom: 0, left: 0, right: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black.withValues(alpha: 0.9)],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Güvenlik notları
            if (_repairGuide != null && _repairGuide!.safetyNotes.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.shield, color: Colors.redAccent, size: 16),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_repairGuide!.safetyNotes.first, style: const TextStyle(color: Colors.redAccent, fontSize: 11))),
                  ],
                ),
              ),

            Row(
              children: [
                // Ana analiz butonu (büyük)
                Expanded(
                  flex: 3,
                  child: SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isAnalyzing 
                            ? Colors.orangeAccent.withValues(alpha: 0.3) 
                            : Colors.cyanAccent.withValues(alpha: 0.25),
                        side: BorderSide(color: _isAnalyzing ? Colors.orangeAccent : Colors.cyanAccent, width: 1.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: _isAnalyzing 
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.orangeAccent))
                        : Icon(
                            _isMobilePlatform ? Icons.camera : Icons.auto_awesome,
                            color: Colors.cyanAccent, size: 22,
                          ),
                      label: Text(
                        _isAnalyzing 
                            ? "Taranıyor..." 
                            : (_repairGuide != null ? "Yeniden Tara" : (_isMobilePlatform ? "📸 Fotoğraf Çek & Analiz Et" : "AI ile Analiz Et")),
                        style: TextStyle(
                          color: _isAnalyzing ? Colors.orangeAccent : Colors.cyanAccent,
                          fontWeight: FontWeight.bold, fontSize: 13,
                        ),
                      ),
                      onPressed: _isAnalyzing ? null : _captureAndAnalyze,
                    ),
                  ),
                ),
                // Tamir adımları butonu
                if (_repairGuide != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 52,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.greenAccent.withValues(alpha: 0.2),
                          side: const BorderSide(color: Colors.greenAccent),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.build, color: Colors.greenAccent, size: 18),
                        label: const Text("Tamir\nAdımları", textAlign: TextAlign.center, style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 11)),
                        onPressed: () => setState(() { _showRepairSteps = true; _currentRepairStep = 0; }),
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                // Kapat butonu
                SizedBox(
                  height: 52, width: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent.withValues(alpha: 0.3),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: _closeCamera,
                    child: const Icon(Icons.close, color: Colors.redAccent, size: 24),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  AR TAMİR REHBERİ ADIM ADIM OVERLAY
  // ═══════════════════════════════════════════════════════════════
  Widget _buildRepairStepOverlay() {
    final steps = _repairGuide!.repairSteps;
    final currentStep = steps[_currentRepairStep];
    final isLastStep = _currentRepairStep == steps.length - 1;
    final isFirstStep = _currentRepairStep == 0;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        margin: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF0A0E1A).withValues(alpha: 0.97),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.cyanAccent.withValues(alpha: 0.4), width: 1.5),
          boxShadow: [
            BoxShadow(color: Colors.cyanAccent.withValues(alpha: 0.1), blurRadius: 20, spreadRadius: 2),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Başlık
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              decoration: BoxDecoration(
                color: Colors.cyanAccent.withValues(alpha: 0.08),
                borderRadius: const BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Colors.cyanAccent.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.build_circle, color: Colors.cyanAccent, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${_repairGuide!.partName} — Tamir Rehberi', style: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold, fontSize: 14)),
                            Text('Adım ${_currentRepairStep + 1} / ${steps.length}', style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11)),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => setState(() => _showRepairSteps = false),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                          child: const Icon(Icons.close, color: Colors.white54, size: 18),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // İlerleme çubuğu
                  Row(
                    children: List.generate(steps.length, (i) {
                      final isActive = i == _currentRepairStep;
                      final isDone = i < _currentRepairStep;
                      return Expanded(
                        child: Container(
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: isDone ? Colors.greenAccent : isActive ? Colors.cyanAccent : Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),

            // Adım içeriği
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 32, height: 32,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Colors.cyanAccent, Colors.blueAccent]),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(child: Text('${currentStep.step}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16))),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(currentStep.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(12)),
                    child: Text(currentStep.description, style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.5)),
                  ),
                  if (currentStep.warning != null && currentStep.warning!.isNotEmpty && currentStep.warning != 'null') ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_rounded, color: Colors.redAccent, size: 18),
                          const SizedBox(width: 8),
                          Expanded(child: Text(currentStep.warning!, style: const TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.w600))),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Navigasyon
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isFirstStep ? Colors.white.withValues(alpha: 0.05) : Colors.white.withValues(alpha: 0.15),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: Icon(Icons.arrow_back_ios_new, color: isFirstStep ? Colors.white30 : Colors.white70, size: 16),
                      label: Text('Önceki', style: TextStyle(color: isFirstStep ? Colors.white30 : Colors.white70, fontWeight: FontWeight.w600)),
                      onPressed: isFirstStep ? null : () {
                        setState(() => _currentRepairStep--);
                        _updateHologramVideo();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isLastStep ? Colors.greenAccent.withValues(alpha: 0.3) : Colors.cyanAccent.withValues(alpha: 0.3),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        side: BorderSide(color: isLastStep ? Colors.greenAccent : Colors.cyanAccent),
                      ),
                      icon: Icon(isLastStep ? Icons.check_circle : Icons.arrow_forward_ios, color: isLastStep ? Colors.greenAccent : Colors.cyanAccent, size: 16),
                      label: Text(isLastStep ? 'Tamamla' : 'Sonraki', style: TextStyle(color: isLastStep ? Colors.greenAccent : Colors.cyanAccent, fontWeight: FontWeight.bold)),
                      onPressed: isLastStep ? () {
                        setState(() => _showRepairSteps = false);
                        _updateHologramVideo();
                      } : () {
                        setState(() => _currentRepairStep++);
                        _updateHologramVideo();
                      },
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

  // ═══════════════════════════════════════════════════════════════
  //  FREEMİUM BANNER — SÜREKLİ GÖRÜNÜR
  // ═══════════════════════════════════════════════════════════════
  Widget _buildFreemiumBanner() {
    return Positioned(
      top: 46,
      left: 10,
      right: 10,
      child: GestureDetector(
        onTap: () => _showProLockModal('PRO Sürüm'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                const Color(0xFF1A1A2E).withValues(alpha: 0.95),
                const Color(0xFF0F3460).withValues(alpha: 0.92),
              ],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Colors.amber.withValues(alpha: 0.5),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.amber.withValues(alpha: 0.12),
                blurRadius: 16,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Row(
            children: [
              // Taç ikonu
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.workspace_premium, color: Colors.white, size: 16),
              ),
              const SizedBox(width: 10),
              // Metin
              Expanded(
                child: Text(
                  'Detaylı motor ve parça taramaları için PRO\'ya geçin',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              // PRO butonu
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('PRO', style: TextStyle(color: Colors.black87, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  PRO KİLİT MODAL — BottomSheet
  // ═══════════════════════════════════════════════════════════════
  void _showProLockModal(String partName) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF1A1A2E), Color(0xFF0A0E1A)],
            ),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(28),
              topRight: Radius.circular(28),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Çekme çubuğu
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 24),
              // Kilit ikonu — büyük, animasyonlu
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      Colors.amber.withValues(alpha: 0.15),
                      Colors.orange.withValues(alpha: 0.08),
                    ],
                  ),
                  border: Border.all(color: Colors.amber.withValues(alpha: 0.4), width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.amber.withValues(alpha: 0.1),
                      blurRadius: 30,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: const Icon(Icons.lock_rounded, color: Colors.amber, size: 48),
              ),
              const SizedBox(height: 20),
              // Parça adı
              Text(
                partName,
                style: const TextStyle(
                  color: Colors.cyanAccent,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              // Kilit mesajı
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.amber.withValues(alpha: 0.2)),
                ),
                child: Text(
                  'Bu parçanın detaylı analizi ve tamir yönergeleri '
                  'PRO sürüme özeldir.\n\n'
                  'PRO ile motor, akü, alternatör ve 40+ parçanın '
                  'AI destekli tamir rehberlerine sınırsız erişin.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // PRO'ya Geç butonu
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber.withValues(alpha: 0.2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    side: const BorderSide(color: Colors.amber, width: 1.5),
                  ),
                  icon: const Icon(Icons.workspace_premium, color: Colors.amber, size: 22),
                  label: const Text(
                    'PRO\'ya Geçin',
                    style: TextStyle(
                      color: Colors.amber,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      SnackBar(
                        content: const Row(
                          children: [
                            Icon(Icons.rocket_launch, color: Colors.white, size: 18),
                            SizedBox(width: 10),
                            Text('PRO sürüm yakında aktif olacak!'),
                          ],
                        ),
                        backgroundColor: Colors.amber.shade800,
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              // Kapat butonu
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Kapat',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  ZORLUK BADGE'İ
  // ═══════════════════════════════════════════════════════════════
  Widget _buildDifficultyBadge(String difficulty) {
    Color color;
    switch (difficulty.toLowerCase()) {
      case 'kolay': color = Colors.greenAccent; break;
      case 'zor': color = Colors.redAccent; break;
      default: color = Colors.orangeAccent;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(difficulty, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold)),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  BOUNDING BOX OVERLAYS
  // ═══════════════════════════════════════════════════════════════
  List<Widget> _buildBoundingBoxOverlays() {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return [];
    final screenSize = MediaQuery.of(context).size;
    final previewSize = _cameraController!.value.previewSize;
    if (previewSize == null) return [];

    final imageWidth = previewSize.height;
    final imageHeight = previewSize.width;
    final scaleX = screenSize.width / imageWidth;
    final scaleY = screenSize.height / imageHeight;

    List<Widget> overlays = [];

    for (final obj in _detectedObjects) {
      final rect = obj.boundingBox;
      final left = rect.left * scaleX;
      final top = rect.top * scaleY;
      final width = rect.width * scaleX;
      final height = rect.height * scaleY;

      String label = _aiPartName ?? '';
      double confidence = 0;
      Color color = _aiPartName != null ? Colors.cyanAccent : Colors.amber;

      if (obj.labels.isNotEmpty && _aiPartName == null) {
        label = _labelTranslations[obj.labels.first.text] ?? obj.labels.first.text;
        confidence = obj.labels.first.confidence;
        color = _getLabelColor(obj.labels.first.text);
      }

      // Bounding box — AR köşe stili
      overlays.add(
        Positioned(
          left: left.clamp(0, screenSize.width - 40),
          top: top.clamp(0, screenSize.height - 40),
          child: AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, _) {
              return Container(
                width: width.clamp(30, screenSize.width),
                height: height.clamp(30, screenSize.height),
                decoration: BoxDecoration(
                  border: Border.all(color: color.withValues(alpha: 0.5 + _pulseAnimation.value * 0.3), width: 2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _buildCornerMark(color, Alignment.topLeft),
                    _buildCornerMark(color, Alignment.topRight),
                    _buildCornerMark(color, Alignment.bottomLeft),
                    _buildCornerMark(color, Alignment.bottomRight),
                  ],
                ),
              );
            },
          ),
        ),
      );

      // Etiket chip — tıklanabilir (Freemium mantığı)
      if (label.isNotEmpty) {
        final bool isPro = FreemiumConfig.isProLabel(label);
        final String turkceLabel = _labelTranslations[label] ?? label;
        final String displayLabel = turkceLabel.isNotEmpty ? turkceLabel : label;

        overlays.add(
          Positioned(
            left: left.clamp(0, screenSize.width - 120),
            top: (top - 36).clamp(0, screenSize.height - 34),
            child: GestureDetector(
              onTap: () {
                if (isPro) {
                  _showProLockModal(displayLabel);
                } else {
                  _captureAndAnalyze();
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isPro
                      ? Colors.amber.withValues(alpha: 0.9)
                      : color.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: (isPro ? Colors.amber : color).withValues(alpha: 0.4),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // PRO kilit ikonu veya AI ikonu
                    if (isPro) ...[
                      const Icon(Icons.lock, size: 11, color: Colors.black87),
                      const SizedBox(width: 4),
                    ] else if (_aiPartName != null) ...[
                      Icon(_visionUsed ? Icons.remove_red_eye : Icons.auto_awesome, size: 10, color: Colors.black87),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      displayLabel,
                      style: const TextStyle(color: Colors.black87, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    if (confidence > 0) ...[
                      const SizedBox(width: 4),
                      Text(
                        '%${(confidence * 100).toInt()}',
                        style: TextStyle(color: Colors.black.withValues(alpha: 0.6), fontSize: 10, fontWeight: FontWeight.w600),
                      ),
                    ],
                    if (isPro) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text('PRO', style: TextStyle(color: Colors.black87, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      }
    }
    return overlays;
  }

  Widget _buildCornerMark(Color color, Alignment alignment) {
    final isLeft = alignment == Alignment.topLeft || alignment == Alignment.bottomLeft;
    final isTop = alignment == Alignment.topLeft || alignment == Alignment.topRight;
    return Positioned(
      left: isLeft ? -1 : null, right: isLeft ? null : -1,
      top: isTop ? -1 : null, bottom: isTop ? null : -1,
      child: Container(
        width: 16, height: 16,
        decoration: BoxDecoration(
          border: Border(
            top: isTop ? BorderSide(color: color, width: 3) : BorderSide.none,
            bottom: isTop ? BorderSide.none : BorderSide(color: color, width: 3),
            left: isLeft ? BorderSide(color: color, width: 3) : BorderSide.none,
            right: isLeft ? BorderSide.none : BorderSide(color: color, width: 3),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  KAMERA KATMANI
  // ═══════════════════════════════════════════════════════════════
  Widget _buildCameraLayer() {
    if (_isMobilePlatform && _cameraController != null && _cameraController!.value.isInitialized) {
      return SizedBox(
        width: double.infinity, height: double.infinity,
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: _cameraController!.value.previewSize?.height ?? 0,
            height: _cameraController!.value.previewSize?.width ?? 0,
            child: CameraPreview(_cameraController!),
          ),
        ),
      );
    }

    bool isMoto = widget.vehicleType == VehicleType.motosiklet;
    return Container(
      width: double.infinity, height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [const Color(0xFF0A0E1A), const Color(0xFF16213e), Colors.black87.withValues(alpha: 0.9)],
        ),
      ),
      child: Stack(
        children: [
          Center(
            child: Opacity(
              opacity: 0.1,
              child: Icon(isMoto ? Icons.two_wheeler : Icons.directions_car, size: 200, color: Colors.cyanAccent),
            ),
          ),
          if (!_isMobilePlatform)
            const Positioned(
              bottom: 200, left: 0, right: 0,
              child: Center(child: Text('[ Masaüstü Simülasyonu — Gerçek kamera Android\'de çalışır ]', style: TextStyle(color: Colors.white24, fontSize: 11))),
            ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  HOLOGRAM VİDEO OYNATICI
  // ═══════════════════════════════════════════════════════════════
  void _updateHologramVideo() async {
    final guide = _repairGuide;
    if (guide == null || !_showRepairSteps) {
      _videoController?.pause();
      return;
    }
    
    if (_currentRepairStep >= guide.repairSteps.length) return;
    
    final step = guide.repairSteps[_currentRepairStep];
    final assetPath = step.videoAsset;
    final url = step.videoUrl;
    
    // Asset video öncelikli, yoksa network URL kullanılır
    final videoSource = assetPath ?? url;
    final isAsset = assetPath != null && assetPath.isNotEmpty;
    
    debugPrint('[Hologram] Adım ${_currentRepairStep + 1} video: ${isAsset ? "ASSET: $assetPath" : "URL: $url"}');
    
    if (videoSource != null && videoSource.isNotEmpty && (isAsset || videoSource.startsWith('http'))) {
      // Aynı video zaten yüklüyse tekrar yükleme
      if (_currentVideoUrl == videoSource && _videoController != null && _videoController!.value.isInitialized) {
        debugPrint('[Hologram] Aynı video zaten yüklü, devam ediliyor');
        if (!_videoController!.value.isPlaying) {
          _videoController!.play();
        }
        return;
      }
      
      // Önceki video controller'ı temizle
      final oldController = _videoController;
      _videoController = null;
      _currentVideoUrl = null;
      oldController?.dispose();
      
      if (mounted) setState(() => _isVideoLoading = true);
      
      debugPrint('[Hologram] Yeni video yükleniyor: $videoSource');
      
      // Asset veya network video oluştur
      final VideoPlayerController newController;
      if (isAsset) {
        newController = VideoPlayerController.asset(assetPath);
      } else {
        newController = VideoPlayerController.networkUrl(Uri.parse(url!));
      }
      
      try {
        await newController.initialize();
        debugPrint('[Hologram] Video başarıyla initialize edildi: ${newController.value.size}');
        if (!mounted) {
          newController.dispose();
          return;
        }
        newController.setLooping(true);
        await newController.play();
        
        setState(() {
          _videoController = newController;
          _currentVideoUrl = videoSource;
          _isVideoLoading = false;
        });
        debugPrint('[Hologram] Video oynatılıyor');
      } catch (e) {
        debugPrint('[Hologram] Video başlatılamadı: $e');
        newController.dispose();
        if (mounted) {
          setState(() {
            _isVideoLoading = false;
            _currentVideoUrl = null;
          });
        }
      }
    } else {
      // Bu adımda video yok, controller'ı temizle
      debugPrint('[Hologram] Bu adımda video yok');
      if (_videoController != null) {
        _videoController!.dispose();
        _videoController = null;
        _currentVideoUrl = null;
      }
      if (mounted) setState(() => _isVideoLoading = false);
    }
  }

  Widget _buildHologramVideo() {
    if (!_showRepairSteps) {
      return const SizedBox.shrink();
    }

    // Mevcut adımda video var mı?
    final hasVideo = _videoController != null && _videoController!.value.isInitialized;
    // Mevcut adımda video URL'si veya asset'i tanımlı mı?
    final currentStepHasVideoUrl = _repairGuide != null &&
        _currentRepairStep < _repairGuide!.repairSteps.length &&
        ((_repairGuide!.repairSteps[_currentRepairStep].videoUrl != null &&
        _repairGuide!.repairSteps[_currentRepairStep].videoUrl!.isNotEmpty) ||
        (_repairGuide!.repairSteps[_currentRepairStep].videoAsset != null &&
        _repairGuide!.repairSteps[_currentRepairStep].videoAsset!.isNotEmpty));

    // Ekran boyutuna göre responsive video yüksekliği
    final screenHeight = MediaQuery.of(context).size.height;
    final videoHeight = (screenHeight * 0.22).clamp(120.0, 200.0);

    return Positioned(
      top: 50,
      left: 16,
      right: 16,
      child: IgnorePointer(
        child: Center(
          child: Container(
            width: MediaQuery.of(context).size.width * 0.75,
            height: videoHeight,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.cyanAccent.withValues(alpha: 0.5), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.cyanAccent.withValues(alpha: 0.2),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Arka plan
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          const Color(0xFF0A0E1A).withValues(alpha: 0.95),
                          const Color(0xFF0D1B2A).withValues(alpha: 0.95),
                        ],
                      ),
                    ),
                  ),
                  // Video varsa göster — FittedBox.contain ile taşma olmaz
                  if (hasVideo)
                    Opacity(
                      opacity: 0.85,
                      child: ColorFiltered(
                        colorFilter: const ColorFilter.mode(
                          Colors.cyanAccent,
                          BlendMode.modulate,
                        ),
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: SizedBox(
                            width: _videoController!.value.size.width,
                            height: _videoController!.value.size.height,
                            child: VideoPlayer(_videoController!),
                          ),
                        ),
                      ),
                    ),
                  // Video yükleniyor
                  if (_isVideoLoading)
                    const Center(child: CircularProgressIndicator(color: Colors.cyanAccent)),
                  // Video yoksa animasyonlu holografik placeholder
                  if (!hasVideo && !_isVideoLoading)
                    AnimatedBuilder(
                      animation: _pulseAnimation,
                      builder: (context, _) {
                        return Stack(
                          children: [
                            CustomPaint(
                              painter: _ARGridPainter(opacity: 0.15),
                              size: const Size(double.infinity, double.infinity),
                            ),
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    currentStepHasVideoUrl ? Icons.cloud_download : Icons.view_in_ar,
                                    size: 36,
                                    color: Colors.cyanAccent.withValues(alpha: 0.3 + _pulseAnimation.value * 0.3),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    currentStepHasVideoUrl ? 'Video yükleniyor...' : 'Hologram Modu',
                                    style: TextStyle(
                                      color: Colors.cyanAccent.withValues(alpha: 0.4 + _pulseAnimation.value * 0.3),
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  // Tarama çizgileri (Hologram efekti)
                  AnimatedBuilder(
                    animation: _scanAnimation,
                    builder: (context, _) {
                      return CustomPaint(
                        painter: _ScanLinePainter(
                          progress: _scanAnimation.value,
                          color: Colors.cyanAccent.withValues(alpha: 0.3),
                        ),
                      );
                    },
                  ),
                  // Üst gradient overlay
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.cyanAccent.withValues(alpha: 0.0),
                          Colors.cyanAccent.withValues(alpha: 0.08),
                          Colors.cyanAccent.withValues(alpha: 0.0),
                        ],
                        stops: const [0.0, 0.5, 1.0],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
