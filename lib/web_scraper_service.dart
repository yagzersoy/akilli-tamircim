import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as html_parser;

/// İnternetten araç kronik arızalarını kazıyan (web scraping) servis.
///
/// DuckDuckGo HTML Lite versiyonunu kullanarak arama yapar,
/// çıkan sonuçlardan snippet metinlerini toplar ve tek bir
/// String olarak döndürür. Bu veri daha sonra AI'a RAG (Retrieval-
/// Augmented Generation) yöntemiyle beslenir.
class WebScraperService {
  /// DuckDuckGo HTML Lite endpoint — bot koruması minimumdur
  static const String _ddgBaseUrl = 'https://lite.duckduckgo.com/lite/';

  /// Kullanıcı ajanı — normal tarayıcı gibi görünmek için
  static const Map<String, String> _defaultHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
    'Accept': 'text/html,application/xhtml+xml',
    'Accept-Language': 'tr-TR,tr;q=0.9,en;q=0.5',
  };

  /// Verilen araç bilgilerine göre internetten şikayetleri/forum
  /// yazılarını kazıyıp birleştirilmiş metin olarak döndürür.
  ///
  /// Başarısız olursa boş String döner (AI salt kendi bilgisiyle devam eder).
  static Future<String> scrapeVehicleComplaints({
    required String make,
    required String model,
    required String year,
    required bool isMotorcycle,
  }) async {
    final allSnippets = <String>[];

    // --- 1) Türkçe arama (forumlar, şikayetvar vb.) ---
    final trQuery = '$year $make $model '
        '${isMotorcycle ? "motosiklet" : "araç"} '
        'kronik arıza şikayet sorun';
    final trSnippets = await _searchDuckDuckGo(trQuery);
    allSnippets.addAll(trSnippets);

    // --- 2) İngilizce arama (carcomplaints, NHTSA vb.) ---
    final enQuery = '$year $make $model common problems complaints issues';
    final enSnippets = await _searchDuckDuckGo(enQuery);
    allSnippets.addAll(enSnippets);

    // Tekrarlayan ve çok kısa sonuçları filtrele
    final filtered = allSnippets
        .where((s) => s.length > 30) // çok kısa snippet'ları at
        .toSet() // tekrarları kaldır
        .toList();

    // Çok uzun olmasın — AI token limiti var (max ~3000 karakter)
    final combined = filtered.join('\n---\n');
    if (combined.length > 3000) {
      return combined.substring(0, 3000);
    }
    return combined;
  }

  /// DuckDuckGo HTML Lite üzerinden arama yapar,
  /// sonuç snippet metinlerini liste olarak döndürür.
  static Future<List<String>> _searchDuckDuckGo(String query) async {
    try {
      // DuckDuckGo Lite POST isteği ile arama
      final response = await http.post(
        Uri.parse(_ddgBaseUrl),
        headers: _defaultHeaders,
        body: {'q': query},
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return [];

      final document = html_parser.parse(response.body);
      final snippets = <String>[];

      // DuckDuckGo Lite'da sonuçlar <td> etiketlerinde "result-snippet"
      // class'ı ile gelir. Eğer bu yapı değiştiyse alternatif yolla çekeriz.
      final snippetElements = document.querySelectorAll('.result-snippet');

      if (snippetElements.isNotEmpty) {
        for (final element in snippetElements) {
          final text = element.text.trim();
          if (text.isNotEmpty) snippets.add(text);
        }
      } else {
        // Fallback: Sayfadaki tüm <td> etiketlerinden uzun metinleri çek
        final allTds = document.querySelectorAll('td');
        for (final td in allTds) {
          final text = td.text.trim();
          // Sadece anlamlı uzunluktaki metinleri al (link değil, snippet)
          if (text.length > 60 && !text.startsWith('http')) {
            snippets.add(text);
          }
        }
      }

      // En fazla 8 snippet al (fazlası gereksiz token harcama)
      return snippets.take(8).toList();
    } catch (_) {
      // Ağ hatası, timeout vb. — sessizce boş döndür
      return [];
    }
  }
}
