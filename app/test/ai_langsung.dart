// Uji ke AI sungguhan (tidak ikut "flutter test" biasa).
// Laptop: flutter test test/ai_langsung.dart --dart-define=URL=http://localhost:11434/v1 --dart-define=MODEL=gemma4:e2b
// Groq:   isi variabel lingkungan GROQ_API_KEY (jangan ditulis di file), boleh juga WAV_8BIT = rekaman 8 kHz 8-bit.
import 'dart:io';
import 'package:botjah_app/services/ai_service.dart';
import 'package:botjah_app/services/voice_clip.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryKeys implements KeyStore {
  String? v;
  @override
  Future<String?> read() async => v;
  @override
  Future<void> write(String? x) async => v = x;
}

void main() {
  final key = Platform.environment['GROQ_API_KEY'], wav = Platform.environment['WAV_8BIT'];
  for (final model in key == null ? [''] : AiService.groqModels.keys) {
    test('menjawab $model', () async {
      SharedPreferences.setMockInitialValues({});
      final a = AiService(keys: MemoryKeys());
      await a.configure(
        provider: key == null ? AiProvider.laptop : AiProvider.groq,
        key: key,
        groqModel: key == null ? null : model,
        laptopUrl: const String.fromEnvironment('URL', defaultValue: AiService.defaultLaptopUrl),
        laptopModel: const String.fromEnvironment('MODEL', defaultValue: AiService.defaultLaptopModel),
      );
      for (final q in ['Halo, namaku Riko. Kamu siapa?', 'Tadi namaku siapa?', 'Aku lagi sedih, nilai ujianku jelek.']) {
        final t = Stopwatch()..start();
        final r = await a.ask(q);
        // ignore: avoid_print
        print('> $q\n< $r  [${t.elapsedMilliseconds} ms]\n');
        expect(r, isNotEmpty);
      }
      if (wav != null && key != null && model == AiService.groqModels.keys.first) {
        final text = await a.transcribe(VoiceClip(File(wav).readAsBytesSync().sublist(46)));
        // ignore: avoid_print
        print('SUARA -> "$text"');
      }
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}
