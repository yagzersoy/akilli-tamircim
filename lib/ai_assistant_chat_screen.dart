import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';
import 'main.dart' show VehicleType;
import 'ai_service.dart';
import 'obd_connection_manager.dart';

// =========================================================================
// 4. AI ASİSTAN CHAT EKRANI (Motosiklet/Otomobil Dinamik)
// =========================================================================
class AiAssistantChatScreen extends StatefulWidget {
  final VehicleType vehicleType;
  const AiAssistantChatScreen({super.key, required this.vehicleType});

  @override
  State<AiAssistantChatScreen> createState() => _AiAssistantChatScreenState();
}

class _AiAssistantChatScreenState extends State<AiAssistantChatScreen> {
  final AiService _aiService = AiService();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  
  final List<Map<String, String>> _messages = [];
  bool _isThinking = false;
  bool _showActionChips = false; 

  // --- Sesli Asistan Değişkenleri ---
  late stt.SpeechToText _speech;
  late FlutterTts _flutterTts;
  bool _isListening = false;
  bool _isTtsEnabled = false;

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();
    _flutterTts = FlutterTts();
    _initTts();
    _startInitialAiSequence();
  }

  void _initTts() async {
    await _flutterTts.setLanguage("tr-TR");
    await _flutterTts.setSpeechRate(0.5);
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setPitch(1.0);
  }

  void _listen() async {
    if (!_isListening) {
      bool available = await _speech.initialize(
        onStatus: (val) => debugPrint('STT onStatus: $val'),
        onError: (val) => debugPrint('STT onError: $val'),
      );
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          onResult: (val) => setState(() {
            _controller.text = val.recognizedWords;
          }),
          localeId: "tr_TR",
        );
      }
    } else {
      setState(() => _isListening = false);
      _speech.stop();
      if (_controller.text.isNotEmpty) {
        _sendMessage(_controller.text);
      }
    }
  }

  Future<void> _speak(String text) async {
    if (_isTtsEnabled) {
      await _flutterTts.speak(text);
    }
  }

  Future<void> _stopSpeaking() async {
    await _flutterTts.stop();
  }

  @override
  void dispose() {
    _aiService.clearHistory();
    _controller.dispose();
    _scrollController.dispose();
    _stopSpeaking();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      Future.delayed(const Duration(milliseconds: 100), () {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      });
    }
  }

  void _startInitialAiSequence() async {
    bool isMoto = widget.vehicleType == VehicleType.motosiklet;
    final dtcs = ObdConnectionManager().lastReadDtcs;
    
    setState(() { 
      _messages.add({"sender": "bot", "text": "Merhaba! Ben yapay zeka araç tanılama asistanınızım. ${isMoto ? 'Motosikletinizin' : 'Aracınızın'} durumunu analiz ediyorum..."}); 
    });

    if (dtcs.isNotEmpty) {
      setState(() => _isThinking = true);
      // Otomatik analiz başlat
      String botResponse = await _aiService.sendChatMessage(
        "Aracımda şu arıza kodlarını okudum: ${dtcs.join(', ')}. Lütfen bunları detaylı analiz et ve ne yapmam gerektiğini söyle.",
        vehicleType: widget.vehicleType
      );
      
      if (mounted) {
        setState(() {
          _isThinking = false;
          _messages.add({"sender": "bot", "text": botResponse});
          _showActionChips = true;
        });
        _speak(botResponse);
      }
    } else {
      setState(() { 
        _messages.add({"sender": "bot", "text": "Şu an aktif bir arıza kodu okunmadı. Bana araçla ilgili her türlü teknik soruyu sorabilirsiniz."}); 
        _showActionChips = true; 
      });
    }
  }

  Future<void> _sendMessage(String text) async {
    if (text.trim().isEmpty) return;
    
    setState(() {
      _messages.add({"sender": "user", "text": text});
      _showActionChips = false; 
      _isThinking = true;
      _controller.clear();
    });
    
    _scrollToBottom();

    // Gemini/Groq API çağrısı
    String botResponse = await _aiService.sendChatMessage(text, vehicleType: widget.vehicleType);

    if (mounted) {
      setState(() {
        _isThinking = false;
        _messages.add({"sender": "bot", "text": botResponse});
      });
      _scrollToBottom();
      _speak(botResponse); // Gelen cevabı sesli oku
    }
  }

  /// OBD'den okunan arıza kodlarına göre dinamik action chip'leri oluştur
  List<Widget> _buildDynamicActionChips(bool isMoto) {
    final dtcs = ObdConnectionManager().lastReadDtcs;
    List<Widget> chips = [];

    if (dtcs.isNotEmpty) {
      // Gerçek arıza kodları varsa, her biri için chip oluştur
      for (final dtc in dtcs) {
        chips.add(
          ActionChip(
            backgroundColor: const Color(0xFF151A26),
            side: const BorderSide(color: Colors.orangeAccent),
            avatar: const Icon(Icons.error_outline, color: Colors.orangeAccent, size: 18),
            label: Text("$dtc Neden Olur?", style: const TextStyle(color: Colors.orangeAccent)),
            onPressed: () => _sendMessage("$dtc arıza kodu neden olur? Bu kod ne anlama geliyor ve nasıl çözülür?"),
          ),
        );
      }
      // Ek: Tüm arızaları analiz et chip'i
      chips.add(
        ActionChip(
          backgroundColor: const Color(0xFF151A26),
          side: const BorderSide(color: Colors.redAccent),
          avatar: const Icon(Icons.analytics, color: Colors.redAccent, size: 18),
          label: Text("Tüm Arızaları Analiz Et (${dtcs.length})", style: const TextStyle(color: Colors.redAccent)),
          onPressed: () => _sendMessage("Araçta şu arıza kodları tespit edildi: ${dtcs.join(', ')}. Hepsini detaylı analiz et, öncelik sırasına göre ne yapmam gerektiğini söyle."),
        ),
      );
    } else {
      // Arıza kodu yoksa, araç tipine göre genel sorular
      if (isMoto) {
        chips.addAll([
          ActionChip(
            backgroundColor: const Color(0xFF151A26),
            side: const BorderSide(color: Colors.cyanAccent),
            label: const Text("Düşük Voltaj Neden Olur?", style: TextStyle(color: Colors.cyanAccent)),
            onPressed: () => _sendMessage("Motosiklette düşük voltaj neden olur?"),
          ),
          ActionChip(
            backgroundColor: const Color(0xFF151A26),
            side: const BorderSide(color: Colors.cyanAccent),
            label: const Text("Zincir bakımı nasıl yapılır?", style: TextStyle(color: Colors.cyanAccent)),
            onPressed: () => _sendMessage("Zincir bakımını nasıl yapmalıyım?"),
          ),
          ActionChip(
            backgroundColor: const Color(0xFF151A26),
            side: const BorderSide(color: Colors.cyanAccent),
            label: const Text("Motor ısınma sorunu", style: TextStyle(color: Colors.cyanAccent)),
            onPressed: () => _sendMessage("Motosikletim çok ısınıyor, ne yapmalıyım?"),
          ),
        ]);
      } else {
        chips.addAll([
          ActionChip(
            backgroundColor: const Color(0xFF151A26),
            side: const BorderSide(color: Colors.cyanAccent),
            label: const Text("Motor arıza lambası yandı", style: TextStyle(color: Colors.cyanAccent)),
            onPressed: () => _sendMessage("Motor arıza lambası yandı, ne yapmalıyım?"),
          ),
          ActionChip(
            backgroundColor: const Color(0xFF151A26),
            side: const BorderSide(color: Colors.cyanAccent),
            label: const Text("Katalitik konvertör ömrü", style: TextStyle(color: Colors.cyanAccent)),
            onPressed: () => _sendMessage("Katalitik konvertör ömrü nedir?"),
          ),
          ActionChip(
            backgroundColor: const Color(0xFF151A26),
            side: const BorderSide(color: Colors.cyanAccent),
            label: const Text("Yağ değişim zamanı", style: TextStyle(color: Colors.cyanAccent)),
            onPressed: () => _sendMessage("Araçta yağ ne zaman değiştirilmeli?"),
          ),
        ]);
      }
    }
    return chips;
  }

  @override
  Widget build(BuildContext context) {
    bool isMoto = widget.vehicleType == VehicleType.motosiklet;
    return Scaffold(
      appBar: AppBar(
        title: const Text("Yapay Zeka Asistanı"),
      ),
      body: Column(
        children: [
          // Yapay Zeka Uyarı Banner'ı
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(Icons.info_outline, color: Colors.amber.withValues(alpha: 0.85), size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Yapay zeka teknik konularda hata yapabilir. Lütfen kritik durumlarda doğruluğunu kontrol edin ve yetkili servise danışın.",
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Sesli Asistan Toggle Kartı
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _isTtsEnabled
                    ? [Colors.cyanAccent.withValues(alpha: 0.15), Colors.blueAccent.withValues(alpha: 0.08)]
                    : [Colors.white.withValues(alpha: 0.05), Colors.white.withValues(alpha: 0.02)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _isTtsEnabled ? Colors.cyanAccent.withValues(alpha: 0.5) : Colors.white.withValues(alpha: 0.15),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _isTtsEnabled ? Colors.cyanAccent.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _isTtsEnabled ? Icons.record_voice_over : Icons.voice_over_off,
                    color: _isTtsEnabled ? Colors.cyanAccent : Colors.white54,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isTtsEnabled ? "Sesli Asistan Aktif" : "Sesli Asistan Kapalı",
                        style: TextStyle(
                          color: _isTtsEnabled ? Colors.cyanAccent : Colors.white70,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _isTtsEnabled ? "Yanıtlar sesli olarak okunuyor" : "Sesli okumayı etkinleştirmek için açın",
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    setState(() {
                      _isTtsEnabled = !_isTtsEnabled;
                      if (!_isTtsEnabled) _stopSpeaking();
                    });
                  },
                  child: Container(
                    width: 50, height: 28,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: _isTtsEnabled ? Colors.cyanAccent : Colors.white.withValues(alpha: 0.15),
                    ),
                    child: AnimatedAlign(
                      duration: const Duration(milliseconds: 200),
                      alignment: _isTtsEnabled ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        width: 24, height: 24,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _isTtsEnabled ? Colors.white : Colors.white60,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(20), 
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final isUser = _messages[index]["sender"] == "user";
                return Align(
                  alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 8), padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isUser ? const Color(0xFF007BFF) : const Color(0xFF151A26), 
                      borderRadius: BorderRadius.circular(15), 
                      border: isUser ? null : Border.all(color: Colors.cyanAccent.withValues(alpha: 0.2))
                    ),
                    child: Text(
                      _messages[index]["text"]!, 
                      style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4)
                    ),
                  ),
                );
              },
            ),
          ),
          if (_isThinking)
            const Padding(
              padding: EdgeInsets.all(10.0), 
              child: Row(
                children: [
                  SizedBox(width: 25), 
                  SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blueGrey)), 
                  SizedBox(width: 10), 
                  Text("Asistan düşünüyor...", style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic))
                ]
              )
            ),
          if (_showActionChips)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _buildDynamicActionChips(isMoto),
              ),
            ),
          Container(
            padding: const EdgeInsets.all(10), color: const Color(0xFF151A26),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _listen,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _isListening ? Colors.redAccent : const Color(0xFF007BFF).withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _isListening ? Icons.mic : Icons.mic_none,
                      color: _isListening ? Colors.white : const Color(0xFF007BFF),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _controller, 
                    style: const TextStyle(color: Colors.white), 
                    decoration: const InputDecoration(
                      hintText: "Sorunuzu yazın veya konuşun...", 
                      hintStyle: TextStyle(color: Colors.grey), 
                      border: InputBorder.none
                    ),
                    onSubmitted: _isThinking ? null : _sendMessage,
                  )
                ), 
                IconButton(
                  icon: const Icon(Icons.send, color: Color(0xFF007BFF)), 
                  onPressed: _isThinking ? null : () => _sendMessage(_controller.text)
                )
              ]
            ),
          ),
        ],
      ),
    );
  }
}
