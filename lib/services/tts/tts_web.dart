import 'dart:js' as js;

Future<void> speakPlatformText(String text) async {
  try {
    final synth = js.context['speechSynthesis'];
    if (synth != null) {
      // Hentikan suara sebelumnya jika masih berbicara
      synth.callMethod('cancel');
      final utterance = js.JsObject(js.context['SpeechSynthesisUtterance'], [text]);
      utterance['lang'] = 'en-US';
      utterance['rate'] = 0.85; // Kecepatan nyaman untuk belajar
      utterance['pitch'] = 1.0;
      synth.callMethod('speak', [utterance]);
    }
  } catch (_) {}
}
