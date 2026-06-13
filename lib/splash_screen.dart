import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'services/onboarding_controller.dart';
import 'onboarding_screen.dart';
import 'auth_screen.dart';
import 'role_selection_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {

  // Araç yatay hareketi
  late AnimationController _carController;
  late Animation<double> _carPositionX;
  late Animation<double> _carBounce;

  // Logo fade-in
  late AnimationController _logoController;
  late Animation<double> _logoFade;
  late Animation<double> _logoScale;

  // Yol çizgisi animasyonu
  late AnimationController _roadController;

  // Parlama / ışık efekti
  late AnimationController _glowController;
  late Animation<double> _glowAnim;

  // Yazı animasyonu
  late AnimationController _textController;
  late Animation<double> _textFade;
  late Animation<Offset> _textSlide;

  // Loading bar
  late AnimationController _loadingController;
  late Animation<double> _loadingProgress;

  // Parçacık animasyonu (yol kenarı ışıkları)
  late AnimationController _particleController;

  @override
  void initState() {
    super.initState();

    // ── Araç hareketi ──────────────────────────────
    _carController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _carPositionX = Tween<double>(begin: -0.8, end: 0.1).animate(
      CurvedAnimation(parent: _carController, curve: Curves.easeOutCubic),
    );
    _carBounce = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _carController, curve: Curves.linear),
    );

    // ── Logo ──────────────────────────────────────
    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _logoFade = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeIn),
    );
    _logoScale = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeOutBack),
    );

    // ── Yol çizgileri (sonsuz döngü) ─────────────
    _roadController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    )..repeat();

    // ── Parlama ───────────────────────────────────
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    _glowAnim = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );

    // ── Yazı ──────────────────────────────────────
    _textController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _textFade = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _textController, curve: Curves.easeIn),
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.4),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _textController, curve: Curves.easeOutCubic),
    );

    // ── Loading bar ───────────────────────────────
    _loadingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _loadingProgress = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _loadingController, curve: Curves.easeInOut),
    );

    // ── Parçacıklar ───────────────────────────────
    _particleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..repeat();

    // ── Sekans başlat ─────────────────────────────
    _startSequence();
  }

  void _startSequence() async {
    // Önce araç ekrana giriyor
    _carController.forward();
    await Future.delayed(const Duration(milliseconds: 600));

    // Logo + yazı beliriyor
    _logoController.forward();
    await Future.delayed(const Duration(milliseconds: 300));
    _textController.forward();

    // Loading bar başlıyor
    _loadingController.forward();
    await Future.delayed(const Duration(milliseconds: 2600));

    // Yönlendirme kararı
    if (!mounted) return;

    Widget targetScreen;

    // 1. Onboarding tamamlanmış mı?
    final onboardingDone = await OnboardingController.isOnboardingCompleted();
    if (!onboardingDone) {
      targetScreen = const OnboardingScreen();
    }
    // 2. Firebase oturum açık mı?
    else if (FirebaseAuth.instance.currentUser != null) {
      targetScreen = const RoleSelectionScreen();
    }
    // 3. Giriş ekranına yönlendir
    else {
      targetScreen = const AuthScreen();
    }

    if (mounted) {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 600),
          pageBuilder: (context, animation, secondaryAnimation) => targetScreen,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.05),
                  end: Offset.zero,
                ).animate(CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOut,
                )),
                child: child,
              ),
            );
          },
        ),
      );
    }
  }

  @override
  void dispose() {
    _carController.dispose();
    _logoController.dispose();
    _roadController.dispose();
    _glowController.dispose();
    _textController.dispose();
    _loadingController.dispose();
    _particleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: const Color(0xFF050810),
      body: Stack(
        children: [
          // ── Arkaplan gradyan ──────────────────────
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, 0.3),
                radius: 1.4,
                colors: [
                  Color(0xFF0D1B3E),
                  Color(0xFF050810),
                ],
              ),
            ),
          ),

          // ── Şehir silüeti (yatay çizgiler/katmanlar) ─
          Positioned(
            bottom: size.height * 0.28,
            left: 0,
            right: 0,
            child: CustomPaint(
              size: Size(size.width, 120),
              painter: _CitylinePainter(),
            ),
          ),

          // ── Yol ──────────────────────────────────
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SizedBox(
              height: size.height * 0.32,
              child: CustomPaint(
                painter: _RoadPainter(),
              ),
            ),
          ),

          // ── Yol çizgileri (animasyonlu) ──────────
          AnimatedBuilder(
            animation: _roadController,
            builder: (context, _) {
              return Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: SizedBox(
                  height: size.height * 0.32,
                  child: CustomPaint(
                    painter: _DashLinePainter(
                      progress: _roadController.value,
                    ),
                  ),
                ),
              );
            },
          ),

          // ── Yol kenarı parçacıkları (ışık noktaları) ─
          AnimatedBuilder(
            animation: _particleController,
            builder: (context, _) {
              return Positioned.fill(
                child: CustomPaint(
                  painter: _RoadParticlePainter(
                    progress: _particleController.value,
                    carProgress: _carPositionX.value,
                  ),
                ),
              );
            },
          ),

          // ── Araç ─────────────────────────────────
          AnimatedBuilder(
            animation: _carController,
            builder: (context, _) {
              final bounce = math.sin(_carBounce.value * math.pi * 12) * 1.2;
              return Positioned(
                bottom: size.height * 0.185,
                left: size.width * (_carPositionX.value + 0.5) - 75,
                child: Transform.translate(
                  offset: Offset(0, bounce),
                  child: _buildCar(size),
                ),
              );
            },
          ),

          // ── Logo + Başlık (merkez üst) ────────────
          Positioned(
            top: size.height * 0.12,
            left: 0,
            right: 0,
            child: AnimatedBuilder(
              animation: _logoController,
              builder: (context, _) {
                return FadeTransition(
                  opacity: _logoFade,
                  child: ScaleTransition(
                    scale: _logoScale,
                    child: Column(
                      children: [
                        // Logo dairesi + parlama
                        AnimatedBuilder(
                          animation: _glowController,
                          builder: (context, _) {
                            return Container(
                              width: 110,
                              height: 110,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.cyanAccent
                                        .withValues(alpha: 0.25 * _glowAnim.value),
                                    blurRadius: 40,
                                    spreadRadius: 15,
                                  ),
                                  BoxShadow(
                                    color: Colors.blueAccent
                                        .withValues(alpha: 0.15 * _glowAnim.value),
                                    blurRadius: 60,
                                    spreadRadius: 20,
                                  ),
                                ],
                                border: Border.all(
                                  color: Colors.cyanAccent
                                      .withValues(alpha: 0.5 * _glowAnim.value),
                                  width: 2,
                                ),
                                image: const DecorationImage(
                                  image: AssetImage('assets/logo.png'),
                                  fit: BoxFit.cover,
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 20),

                        // Başlık
                        SlideTransition(
                          position: _textSlide,
                          child: FadeTransition(
                            opacity: _textFade,
                            child: Column(
                              children: [
                                ShaderMask(
                                  shaderCallback: (bounds) =>
                                      const LinearGradient(
                                    colors: [
                                      Colors.cyanAccent,
                                      Colors.white,
                                      Colors.blueAccent,
                                    ],
                                  ).createShader(bounds),
                                  child: const Text(
                                    'Akıllı Tamircim',
                                    style: TextStyle(
                                      fontSize: 34,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                      letterSpacing: 2,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'OBD2 · AR Hologram · AI Tanı',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.cyanAccent.withValues(alpha: 0.7),
                                    letterSpacing: 3,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // ── HUD tarama çizgisi ────────────────────
          AnimatedBuilder(
            animation: _glowController,
            builder: (context, _) {
              return Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _ScanOverlayPainter(
                      opacity: 0.03 + _glowAnim.value * 0.02,
                    ),
                  ),
                ),
              );
            },
          ),

          // ── Loading bar (alt kısım) ───────────────
          Positioned(
            bottom: 48,
            left: 48,
            right: 48,
            child: AnimatedBuilder(
              animation: _loadingController,
              builder: (context, _) {
                return Column(
                  children: [
                    // Yüzde yazısı
                    FadeTransition(
                      opacity: _textFade,
                      child: Text(
                        'Sistem Başlatılıyor... %${(_loadingProgress.value * 100).toInt()}',
                        style: TextStyle(
                          color: Colors.cyanAccent.withValues(alpha: 0.6),
                          fontSize: 11,
                          letterSpacing: 2,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Progress bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        height: 3,
                        color: Colors.white.withValues(alpha: 0.08),
                        child: FractionallySizedBox(
                          widthFactor: _loadingProgress.value,
                          alignment: Alignment.centerLeft,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  Colors.cyanAccent,
                                  Colors.blueAccent,
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.cyanAccent.withValues(alpha: 0.6),
                                  blurRadius: 8,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // Araç widget'ı
  Widget _buildCar(Size size) {
    return AnimatedBuilder(
      animation: _glowController,
      builder: (context, _) {
        return Stack(
          alignment: Alignment.center,
          children: [
            // Far ışığı (önden gelen)
            Positioned(
              right: -10,
              bottom: 8,
              child: Container(
                width: 60,
                height: 12,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.0),
                      Colors.yellowAccent.withValues(alpha: 0.12 * _glowAnim.value),
                    ],
                  ),
                ),
              ),
            ),
            // Araç gövdesi
            Container(
              width: 150,
              height: 72,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.cyanAccent.withValues(alpha: 0.15 * _glowAnim.value),
                    blurRadius: 20,
                    spreadRadius: 4,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: CustomPaint(
                painter: _CarPainter(glowValue: _glowAnim.value),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ══════════════════════════════════════════════════════════════════
//  CUSTOM PAINTERS
// ══════════════════════════════════════════════════════════════════

/// Şehir silüeti
class _CitylinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    // Arka bina katmanı
    paint.color = const Color(0xFF0C1428).withValues(alpha: 0.9);
    final backPath = Path();
    backPath.moveTo(0, size.height);
    final buildings = [
      [0.0, 0.6], [0.05, 0.3], [0.10, 0.5], [0.14, 0.15],
      [0.19, 0.4], [0.23, 0.1], [0.28, 0.35], [0.33, 0.55],
      [0.37, 0.2], [0.42, 0.45], [0.46, 0.08], [0.51, 0.3],
      [0.55, 0.6], [0.60, 0.25], [0.64, 0.5], [0.69, 0.15],
      [0.73, 0.4], [0.78, 0.6], [0.82, 0.3], [0.87, 0.45],
      [0.91, 0.2], [0.96, 0.5], [1.0, 0.6],
    ];
    for (int i = 0; i < buildings.length - 1; i++) {
      final x1 = buildings[i][0] * size.width;
      final y1 = buildings[i][1] * size.height;
      final x2 = buildings[i + 1][0] * size.width;
      final y2 = buildings[i + 1][1] * size.height;
      backPath.lineTo(x1, y1);
      backPath.lineTo(x2, y1);
      backPath.lineTo(x2, y2);
    }
    backPath.lineTo(size.width, size.height);
    canvas.drawPath(backPath, paint);

    // Bina pencere ışıkları
    final windowPaint = Paint()..style = PaintingStyle.fill;
    final random = math.Random(42);
    for (int i = 0; i < 60; i++) {
      final wx = random.nextDouble() * size.width;
      final wy = random.nextDouble() * size.height * 0.7;
      final on = random.nextBool();
      if (on) {
        windowPaint.color = const Color(0xFFFFE066).withValues(alpha: 0.3 + random.nextDouble() * 0.3);
        canvas.drawRect(Rect.fromLTWH(wx, wy, 3, 4), windowPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Yol zemini
class _RoadPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Yol zemin gradyanı
    final roadPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF0A1520),
          Color(0xFF111820),
          Color(0xFF0C1018),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    // Perspektif yol trapez
    final roadPath = Path()
      ..moveTo(size.width * 0.15, 0)
      ..lineTo(size.width * 0.85, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(roadPath, roadPaint);

    // Yol kenar çizgileri
    final linePaint = Paint()
      ..color = const Color(0xFF1E3A5F).withValues(alpha: 0.8)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    // Sol kenar
    canvas.drawLine(
      Offset(size.width * 0.15, 0),
      Offset(0, size.height),
      linePaint,
    );
    // Sağ kenar
    canvas.drawLine(
      Offset(size.width * 0.85, 0),
      Offset(size.width, size.height),
      linePaint,
    );

    // Yol yüzeyi doku efekti (perspektif yatay çizgiler)
    final texturePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.015)
      ..strokeWidth = 1;
    for (int i = 0; i < 8; i++) {
      final t = i / 8.0;
      final y = t * size.height;
      final xLeft = size.width * 0.15 + (0 - size.width * 0.15) * t;
      final xRight = size.width * 0.85 + (size.width - size.width * 0.85) * t;
      canvas.drawLine(Offset(xLeft, y), Offset(xRight, y), texturePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Animasyonlu yol orta çizgileri
class _DashLinePainter extends CustomPainter {
  final double progress;
  _DashLinePainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFFE566).withValues(alpha: 0.65)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    final dashCount = 8;

    for (int i = -1; i <= dashCount; i++) {
      final t1 = (i + progress) / dashCount;
      final t2 = (i + progress + 0.35) / dashCount;

      if (t1 > 1.0 || t2 < 0.0) continue;

      final clampedT1 = t1.clamp(0.0, 1.0);
      final clampedT2 = t2.clamp(0.0, 1.0);

      final y1 = clampedT1 * size.height;
      final y2 = clampedT2 * size.height;

      // Perspektif: ortadan kenara doğru x hesapla
      final x1 = size.width * 0.5 + (size.width * 0.5 - size.width * 0.5) * clampedT1;
      final x2 = size.width * 0.5 + (size.width * 0.5 - size.width * 0.5) * clampedT2;

      canvas.drawLine(Offset(x1, y1), Offset(x2, y2), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashLinePainter old) => old.progress != progress;
}

/// Yol kenarı ışık parçacıkları
class _RoadParticlePainter extends CustomPainter {
  final double progress;
  final double carProgress;
  _RoadParticlePainter({required this.progress, required this.carProgress});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    for (int i = 0; i < 16; i++) {
      final side = i % 2 == 0 ? 0.05 : 0.92; // sol veya sağ kenar
      final t = ((i / 16.0) + progress) % 1.0;
      final y = (1 - t) * size.height * 0.32 + size.height * 0.68;
      final x = (side < 0.5
          ? side + t * (0.1 - side)
          : side + t * (0.95 - side)) *
          size.width;

      final alpha = (1 - t) * 0.7;
      final radius = (1 - t) * 3 + 1;

      paint.color = (i % 3 == 0 ? Colors.cyanAccent : Colors.white)
          .withValues(alpha: alpha * carProgress.clamp(0.0, 1.0));
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RoadParticlePainter old) =>
      old.progress != progress || old.carProgress != carProgress;
}

/// Araç çizimi
class _CarPainter extends CustomPainter {
  final double glowValue;
  _CarPainter({required this.glowValue});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final w = size.width;
    final h = size.height;

    // Gövde alt kısım
    paint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        const Color(0xFF1A2540),
        const Color(0xFF0D1525),
      ],
    ).createShader(Rect.fromLTWH(0, 0, w, h));
    final bodyPath = Path()
      ..moveTo(w * 0.05, h * 0.65)
      ..lineTo(w * 0.12, h * 0.35)
      ..lineTo(w * 0.28, h * 0.15)
      ..lineTo(w * 0.68, h * 0.15)
      ..lineTo(w * 0.88, h * 0.35)
      ..lineTo(w * 0.95, h * 0.65)
      ..lineTo(w * 0.95, h * 0.82)
      ..lineTo(w * 0.05, h * 0.82)
      ..close();
    canvas.drawPath(bodyPath, paint);

    // Cam (ön/arka pencere)
    paint.shader = LinearGradient(
      colors: [
        const Color(0xFF4EC4E0).withValues(alpha: 0.4),
        const Color(0xFF1A4A6A).withValues(alpha: 0.6),
      ],
    ).createShader(Rect.fromLTWH(w * 0.15, h * 0.15, w * 0.7, h * 0.3));
    final windshieldPath = Path()
      ..moveTo(w * 0.28, h * 0.18)
      ..lineTo(w * 0.30, h * 0.42)
      ..lineTo(w * 0.70, h * 0.42)
      ..lineTo(w * 0.68, h * 0.18)
      ..close();
    canvas.drawPath(windshieldPath, paint);

    // Çizgi detay (yan şerit)
    final stripePaint = Paint()
      ..color = Colors.cyanAccent.withValues(alpha: 0.3 * glowValue)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(w * 0.10, h * 0.55),
      Offset(w * 0.90, h * 0.55),
      stripePaint,
    );

    // Far ışıkları (ön)
    paint.shader = null;
    paint.color = Colors.yellowAccent.withValues(alpha: 0.6 * glowValue);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.88, h * 0.48),
        width: w * 0.08,
        height: h * 0.10,
      ),
      paint,
    );

    // Arka stop lambası
    paint.color = Colors.redAccent.withValues(alpha: 0.5 * glowValue);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.10, h * 0.48),
        width: w * 0.06,
        height: h * 0.09,
      ),
      paint,
    );

    // Tekerlek sol
    _drawWheel(canvas, Offset(w * 0.22, h * 0.84), h * 0.14);
    // Tekerlek sağ
    _drawWheel(canvas, Offset(w * 0.78, h * 0.84), h * 0.14);
  }

  void _drawWheel(Canvas canvas, Offset center, double radius) {
    final paint = Paint()..style = PaintingStyle.fill;

    // Dış lastik
    paint.color = const Color(0xFF0A0A0A);
    canvas.drawCircle(center, radius, paint);

    // Jant
    paint.shader = RadialGradient(
      colors: [
        const Color(0xFF4A5568),
        const Color(0xFF2D3748),
      ],
    ).createShader(Rect.fromCircle(center: center, radius: radius * 0.7));
    canvas.drawCircle(center, radius * 0.68, paint);

    // Hub
    paint.shader = null;
    paint.color = const Color(0xFF718096);
    canvas.drawCircle(center, radius * 0.2, paint);
  }

  @override
  bool shouldRepaint(covariant _CarPainter old) => old.glowValue != glowValue;
}

/// HUD tarama çizgisi overlay
class _ScanOverlayPainter extends CustomPainter {
  final double opacity;
  _ScanOverlayPainter({required this.opacity});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.cyanAccent.withValues(alpha: opacity)
      ..strokeWidth = 1;

    for (double y = 0; y < size.height; y += 4) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ScanOverlayPainter old) =>
      old.opacity != opacity;
}
