
import 'package:flutter/material.dart';
import 'services/onboarding_controller.dart';
import 'auth_screen.dart';

/// Uygulama ilk açıldığında gösterilen 3 sayfalık onboarding akışı.
/// Sayfa kaydırmalı, modern ve şık bir tasarıma sahiptir.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  late AnimationController _iconPulseController;
  late Animation<double> _iconPulse;

  // Onboarding sayfa verileri
  final List<_OnboardingPage> _pages = [
    _OnboardingPage(
      icon: Icons.directions_car,
      secondaryIcon: Icons.settings_input_hdmi,
      title: 'OBD2 Cihazı Nasıl Takılır?',
      description:
          'Aracınızın direksiyon altındaki OBD2 portuna ELM327 cihazını takın. '
          'Cihaz Bluetooth veya Wi-Fi ile telefonunuza bağlanacak ve motor verilerini okuyacak.',
      tip: '💡 OBD2 portu genellikle direksiyon kolonu altında, sol taraftadır.',
      gradientColors: [Color(0xFF0D47A1), Color(0xFF1565C0)],
      accentColor: Color(0xFF42A5F5),
    ),
    _OnboardingPage(
      icon: Icons.camera_alt,
      secondaryIcon: Icons.auto_fix_high,
      title: 'AR ile Parçaları Tarayın',
      description:
          'Kameranızı motor bölmesine tutun. Yapay zeka parçayı otomatik tanımlayıp '
          'AR hologram ile tamir rehberi sunacak. Adım adım yönergeler takip edin.',
      tip: '💡 İyi aydınlatılmış bir ortamda kamerayı 20-30cm mesafeden tutun.',
      gradientColors: [Color(0xFF4A148C), Color(0xFF6A1B9A)],
      accentColor: Color(0xFFCE93D8),
    ),
    _OnboardingPage(
      icon: Icons.smart_toy,
      secondaryIcon: Icons.build_circle,
      title: 'Akıllı Tamir Asistanı',
      description:
          'AI asistanınız arıza kodlarını analiz edip Türkçe çözüm önerileri sunar. '
          'Sesli komutla sorularınızı sorun, tahmini maliyet ve tamir süresi öğrenin.',
      tip: '💡 "Motor sıcaklığı yüksek, ne yapmalıyım?" gibi sorular sorabilirsiniz.',
      gradientColors: [Color(0xFF004D40), Color(0xFF00695C)],
      accentColor: Color(0xFF80CBC4),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _iconPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
    _iconPulse = Tween<double>(begin: 0.9, end: 1.1).animate(
      CurvedAnimation(parent: _iconPulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    _iconPulseController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    } else {
      _completeOnboarding();
    }
  }

  void _skipOnboarding() {
    _completeOnboarding();
  }

  Future<void> _completeOnboarding() async {
    await OnboardingController.completeOnboarding();
    if (mounted) {
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (context, animation, secondaryAnimation) => const AuthScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      body: SafeArea(
        child: Column(
          children: [
            // Üst bar — Skip butonu
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Sayfa numarası
                  Text(
                    '${_currentPage + 1} / ${_pages.length}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.4),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  // Atla butonu
                  TextButton(
                    onPressed: _skipOnboarding,
                    child: Text(
                      'Atla',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Sayfa içerikleri
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _pages.length,
                onPageChanged: (index) => setState(() => _currentPage = index),
                itemBuilder: (context, index) {
                  final page = _pages[index];
                  return _buildPage(page, index);
                },
              ),
            ),

            // Alt kısım — Gösterge noktaları + İleri/Başla butonu
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 30),
              child: Column(
                children: [
                  // Dot indicators
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _pages.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: _currentPage == i ? 28 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _currentPage == i
                              ? _pages[_currentPage].accentColor
                              : Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),

                  // İleri / Başla butonu
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _pages[_currentPage].accentColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 8,
                        shadowColor: _pages[_currentPage].accentColor.withValues(alpha: 0.4),
                      ),
                      onPressed: _nextPage,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _currentPage == _pages.length - 1 ? 'Başla' : 'İleri',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            _currentPage == _pages.length - 1
                                ? Icons.rocket_launch
                                : Icons.arrow_forward,
                            color: Colors.white,
                            size: 22,
                          ),
                        ],
                      ),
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

  Widget _buildPage(_OnboardingPage page, int index) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
          // Ana ikon + arka plan dekorasyonu
          ScaleTransition(
            scale: _iconPulse,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Parlayan arka plan dairesi
                Container(
                  width: 160,
                  height: 160,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        page.accentColor.withValues(alpha: 0.2),
                        page.accentColor.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
                // İç daire
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: page.gradientColors,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: page.accentColor.withValues(alpha: 0.3),
                        blurRadius: 30,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Icon(page.icon, color: Colors.white, size: 52),
                ),
                // İkincil küçük ikon (sağ üstte)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: page.accentColor.withValues(alpha: 0.2),
                      border: Border.all(color: page.accentColor.withValues(alpha: 0.4), width: 1.5),
                    ),
                    child: Icon(page.secondaryIcon, color: page.accentColor, size: 22),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 40),

          // Başlık
          Text(
            page.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),

          // Açıklama
          Text(
            page.description,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.65),
              fontSize: 15,
              height: 1.6,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),

          // İpucu kutusu
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: page.accentColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: page.accentColor.withValues(alpha: 0.2)),
            ),
            child: Text(
              page.tip,
              style: TextStyle(
                color: page.accentColor,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);
  }
}

/// Onboarding sayfa veri modeli
class _OnboardingPage {
  final IconData icon;
  final IconData secondaryIcon;
  final String title;
  final String description;
  final String tip;
  final List<Color> gradientColors;
  final Color accentColor;

  const _OnboardingPage({
    required this.icon,
    required this.secondaryIcon,
    required this.title,
    required this.description,
    required this.tip,
    required this.gradientColors,
    required this.accentColor,
  });
}
