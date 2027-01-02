import 'aman.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../lang.dart';
import 'ai_chat.dart';
import 'ai_service.dart';
import 'ble_types.dart';
import 'botjah_link.dart';
import 'inbox.dart';
import 'progress.dart';
import 'speech.dart';
import 'voice_clip.dart';

/// Obrolan dengan BOTJAH, dari ketikan maupun dari telinga kanannya. Tidak bergantung pada layar:
/// yang dibicarakan lewat alat tetap dijawab, diucapkan, dan masuk riwayat walau layar chat tertutup.
class Talk extends ChangeNotifier with Aman {
  Talk({required this.ai, required this.link, required this.progress, Speech? speech}) : speech = speech ?? Speech();
  final AiService ai;
  final BotjahLink link;
  final Progress progress;
  final Speech speech;

  /// Pilihan pengguna; null = bawaan: bersuara di alat asli, diam untuk BOTJAH virtual (suaranya keluar dari HP).
  bool? _voice;
  bool _hears = true;
  bool get voice => speech.supported && (_voice ?? !link.demo);

  /// Suara dari telinga kanan dijawab AI.
  bool get hears => _hears;

  /// Layar chat sedang terbuka: suara masuk ke obrolan itu.
  bool chatOpen = false;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _voice = p.getBool('suara_ai');
    _hears = p.getBool('jawab_suara') ?? true;
    speech.style = VoiceStyle.values.asNameMap()[p.getString('gaya_suara')] ?? VoiceStyle.lucu;
    for (final l in const ['id', 'en']) {
      final v = p.getString('pengisi_suara_$l');
      if (v != null) speech.chosen[l] = v;
    }
    notifyListeners();
  }

  Future<void> setVoice(bool v) async {
    _voice = v;
    if (!v) link.stopTalking();
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool('suara_ai', v);
  }

  Future<void> setStyle(VoiceStyle s) async {
    speech.style = s;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString('gaya_suara', s.name);
  }

  /// null: dipilihkan otomatis.
  Future<void> setSpeaker(String lang, String? id) async {
    id == null ? speech.chosen.remove(lang) : speech.chosen[lang] = id;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    id == null ? await p.remove('pengisi_suara_$lang') : await p.setString('pengisi_suara_$lang', id);
  }

  Future<void> setHears(bool v) async {
    _hears = v;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool('jawab_suara', v);
  }

  void _note(AiChat c, String t) => ai.add(c, AiMsg(t, note: true));

  void send(String t) {
    if (t.trim().isEmpty || ai.chat.busy) return;
    _reply(ai.chat, t.trim());
  }

  /// Lanjutkan obrolan yang baru saja terjadi, selain itu mulai yang baru.
  static const resume = Duration(minutes: 30);

  /// true bila suaranya akan dijawab AI.
  bool hear(InboxItem i) {
    final clip = i.voice;
    if (clip == null) return false;
    if (i.sample) {
      if (chatOpen) _note(ai.chat, tr('Itu contoh suara dari BOTJAH virtual, jadi tidak dikirim ke AI.', 'That was a sample voice from the virtual BOTJAH, so it was not sent to the AI.'));
      return chatOpen;
    }
    if (!_hears || !ai.canHear) {
      if (chatOpen) _note(ai.chat, _hears ? tr('Suaramu tersimpan di Beranda. Supaya aku bisa menjawab suara, pilih AI gratis di Pengaturan.', 'Your voice is saved on Home. To get answers to your voice, choose a free AI in Settings.') : tr('Suaramu tersimpan di Beranda. Jawaban suara sedang dimatikan di Pengaturan, bagian AI.', 'Your voice is saved on Home. Voice answers are turned off in Settings, under AI.'));
      return chatOpen;
    }
    if (ai.chat.busy) return false;
    if (!chatOpen && ai.chat.msgs.isNotEmpty && DateTime.now().difference(ai.chat.at) > resume) ai.newChat();
    _hear(ai.chat, clip);
    return true;
  }

  Future<void> _hear(AiChat c, VoiceClip clip) async {
    link.stopTalking();
    ai.setBusy(c, true);
    link.aiFace(aiThinking);
    try {
      await _reply(c, await ai.transcribe(clip), fromDevice: true);
    } on AiException catch (e) {
      _fail(c, e.message, fromDevice: true);
    }
  }

  /// Jawaban selalu masuk ke obrolan asalnya, walau layarnya sudah ditutup atau pindah obrolan.
  Future<void> _reply(AiChat c, String text, {bool fromDevice = false}) async {
    link.stopTalking();
    progress.record(Act.chat);
    c.busy = true;
    ai.add(c, AiMsg(text, me: true));
    link.aiFace(aiThinking);

    final String answer;
    if (ai.provider == AiProvider.off) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      answer = ai.localFallback(text);
    } else {
      try {
        answer = await ai.ask(text, chat: c);
      } on AiException catch (e) {
        return _fail(c, e.message, fromDevice: fromDevice);
      }
    }
    c.busy = false;
    ai.add(c, AiMsg(answer));
    final clip = voice ? await speech.say(answer, Lang.code) : null;
    if (c.busy) return; // pengguna sudah bertanya lagi selagi suaranya disiapkan
    final mood = moodOf(answer);
    if (clip == null && fromDevice) return link.notifyMessage(link.device.name, answer);
    link.aiFace(aiAnswer, answer, mood);
    if (clip != null) await link.talk(clip);
  }

  void _fail(AiChat c, String msg, {bool fromDevice = false}) {
    c.busy = false;
    link.aiFace(aiFailed);
    // Obrolan yang tidak terlihat: pesannya tampil di alat, supaya tidak dikira diabaikan
    if (fromDevice && !chatOpen) link.notifyMessage(link.device.name, msg);
    _note(c, msg);
  }
}
