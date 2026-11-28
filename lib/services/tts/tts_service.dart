import 'tts_stub.dart'
    if (dart.library.js) 'tts_web.dart'
    if (dart.library.io) 'tts_mobile.dart';

class TtsService {
  /// Memutar pelafalan kata bahasa Inggris menggunakan Web Speech API bawaan browser
  /// (Bebas CORS, bebas error AudioPlayer, tanpa kuota internet, langsung jernih di Chrome)
  static Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    await speakPlatformText(text.trim());
  }
}
