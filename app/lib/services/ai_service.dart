import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../lang.dart';
import 'ai_chat.dart';
import 'net.dart';
import 'voice_clip.dart';

/// off = jawaban bawaan. bersama = perantara milik BOTJAH (server/ai), tanpa kunci di HP. groq = model sumber terbuka di awan, kunci milik pengguna.
/// laptop = Ollama atau llama.cpp di jaringan rumah.
enum AiProvider { off, bersama, groq, laptop }

class AiException implements Exception {
  final String message;
  const AiException(this.message);
  @override
  String toString() => message;
}

/// Tempat kunci API. Android: terenkripsi lewat Keystore. Browser: hanya di memori.
abstract class KeyStore {
  Future<String?> read();
  Future<void> write(String? v);
}

class SecureKeyStore implements KeyStore {
  static const _name = 'groq_key';
  final _s = const FlutterSecureStorage();
  String? _memory;
  @override
  Future<String?> read() async => kIsWeb ? _memory : await _s.read(key: _name);
  @override
  Future<void> write(String? v) async {
    if (kIsWeb) {
      _memory = v;
    } else if (v == null) {
      await _s.delete(key: _name);
    } else {
      await _s.write(key: _name, value: v);
    }
  }
}

class AiService extends ChangeNotifier {
  AiService({http.Client? client, KeyStore? keys})
      : _http = client ?? netClient(),
        _keys = keys ?? SecureKeyStore();

  static const groqUrl = 'https://api.groq.com/openai/v1';
  static Map<String, String> get groqModels => {'openai/gpt-oss-120b': tr('GPT-OSS 120B (lebih pintar)', 'GPT-OSS 120B (smarter)'), 'openai/gpt-oss-20b': tr('GPT-OSS 20B (ringan)', 'GPT-OSS 20B (light)')};
  static const groqVoiceModel = 'whisper-large-v3-turbo';
  static const defaultLaptopUrl = 'http://localhost:11434/v1';
  static const defaultLaptopModel = 'gemma4:e2b';

  final http.Client _http;
  final KeyStore _keys;
  bool _disposed = false;

  AiProvider provider = AiProvider.off;
  String groqModel = groqModels.keys.first;
  String laptopUrl = defaultLaptopUrl;
  String laptopModel = defaultLaptopModel;
  String? _key;
  bool get hasKey => _key != null;

  /// Alamat AI bersama dari katalog pembaruan. Dipakai dari awal oleh yang belum memilih AI sendiri.
  String? get sharedUrl => _shared;
  String? _shared;
  bool _chosen = false;
  set sharedUrl(String? v) {
    if (v == _shared) return;
    _shared = v;
    if (!_chosen) provider = v == null ? AiProvider.off : AiProvider.bersama;
    _notify();
  }

  bool get ready => switch (provider) { AiProvider.off => false, AiProvider.bersama => _shared != null, AiProvider.groq => hasKey, AiProvider.laptop => true };
  bool get canHear => ready && (provider == AiProvider.groq || provider == AiProvider.bersama);

  /// Isi chat keluar dari HP ke Groq.
  bool get cloud => canHear;
  String get label => switch (provider) {
        AiProvider.off => tr('Jawaban bawaan', 'Built-in answers'),
        AiProvider.bersama => _shared == null ? tr('AI BOTJAH belum tersedia', 'BOTJAH AI is not available yet') : tr('AI BOTJAH', 'BOTJAH AI'),
        AiProvider.groq => hasKey ? groqModels[groqModel]! : tr('Kunci Groq belum diisi', 'Groq key not set'),
        AiProvider.laptop => tr('$laptopModel di laptop', '$laptopModel on laptop'),
      };

  // ── Riwayat obrolan, hanya di HP ini ────────────────────────
  static const _chatsKey = 'ai_chats';

  /// Terbaru di depan. Obrolan baru masuk ke sini setelah pesan pertama.
  final List<AiChat> chats = [];

  /// Yang sedang dibuka.
  AiChat chat = AiChat();

  void newChat() {
    chat = AiChat();
    _notify();
  }

  void openChat(AiChat c) {
    if (!c.busy) c.recall();
    chat = c;
    _notify();
  }

  void setBusy(AiChat c, bool v) {
    c.busy = v;
    _notify();
  }

  Future<void> add(AiChat c, AiMsg m) async {
    c.msgs.add(m);
    if (m.note || c.deleted) return _notify();
    if (c.msgs.length > AiChat.maxMsgs) c.msgs.removeAt(0);
    if (c.title.isEmpty) c.title = AiChat.titleFrom(m.text);
    c.at = DateTime.now();
    chats
      ..remove(c)
      ..insert(0, c);
    if (chats.length > AiChat.maxChats) chats.removeLast();
    await _saveChats();
  }

  Future<void> renameChat(AiChat c, String title) async {
    final t = AiChat.titleFrom(title);
    if (t.isEmpty) return;
    c.title = t;
    await _saveChats();
  }

  Future<void> deleteChat(AiChat c) async {
    c.deleted = true; // jawaban yang masih ditunggu tidak menghidupkannya lagi
    chats.remove(c);
    if (chat == c) chat = AiChat();
    await _saveChats();
  }

  Future<void> deleteAll() async {
    for (final c in chats) {
      c.deleted = true;
    }
    chats.clear();
    chat = AiChat();
    await _saveChats();
  }

  Future<void> _saveChats() async {
    _notify();
    final data = jsonEncode([for (final c in chats) c.toJson()]);
    await (await SharedPreferences.getInstance()).setString(_chatsKey, data);
  }

  void _loadChats(String? data) {
    if (data == null) return;
    try {
      for (final c in jsonDecode(data) as List) {
        chats.add(AiChat.fromJson(c as Map));
      }
    } catch (_) {
      debugPrint('[AI] Riwayat obrolan tidak terbaca');
    }
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final saved = AiProvider.values.asNameMap()[p.getString('ai_provider')];
    _chosen = saved != null;
    provider = saved ?? (_shared == null ? AiProvider.off : AiProvider.bersama);
    final m = p.getString('ai_groq_model');
    if (groqModels.containsKey(m)) groqModel = m!;
    laptopUrl = p.getString('ai_laptop_url') ?? defaultLaptopUrl;
    laptopModel = p.getString('ai_laptop_model') ?? defaultLaptopModel;
    _loadChats(p.getString(_chatsKey));
    try {
      _key = await _keys.read();
    } catch (_) {
      _key = null; // penyimpanan aman tidak terbaca: minta isi ulang
    }
    _notify();
  }

  /// [key] null = tidak diubah.
  Future<void> configure({required AiProvider provider, String? groqModel, String? key, String? laptopUrl, String? laptopModel}) async {
    if (provider == AiProvider.laptop) laptopUrl = checkLaptopUrl(laptopUrl ?? this.laptopUrl);
    if (key != null && key.trim().isNotEmpty) {
      final k = key.trim();
      if (!RegExp(r'^[\x21-\x7e]{8,200}$').hasMatch(k)) throw AiException(tr('Kunci API tidak valid. Salin ulang dari console.groq.com.', 'Invalid API key. Copy it again from console.groq.com.'));
      await _keys.write(k);
      _key = k;
    }
    this.provider = provider;
    _chosen = true;
    this.groqModel = groqModel ?? this.groqModel;
    this.laptopUrl = laptopUrl ?? this.laptopUrl;
    this.laptopModel = laptopModel?.trim() ?? this.laptopModel;
    // Isi obrolan dengan AI lama tidak ikut terkirim ke AI yang baru dipilih
    for (final c in {...chats, chat}) {
      c.context.clear();
    }
    final p = await SharedPreferences.getInstance();
    await p.setString('ai_provider', provider.name);
    await p.setString('ai_groq_model', this.groqModel);
    await p.setString('ai_laptop_url', this.laptopUrl);
    await p.setString('ai_laptop_model', this.laptopModel);
    _notify();
  }

  Future<void> forgetKey() async {
    await _keys.write(null);
    _key = null;
    _notify();
  }

  /// Tanpa enkripsi (http) hanya boleh ke komputer ini atau jaringan rumah.
  static String checkLaptopUrl(String url) {
    final u = Uri.tryParse(url.trim());
    if (u == null || u.host.isEmpty || !(u.isScheme('http') || u.isScheme('https')) || u.userInfo.isNotEmpty) {
      throw AiException(tr('Alamat tidak valid. Contoh: http://192.168.1.5:11434/v1', 'Invalid address. Example: http://192.168.1.5:11434/v1'));
    }
    final h = u.host, ip = RegExp(r'^(\d{1,3})\.(\d{1,3})\.\d{1,3}\.\d{1,3}$').firstMatch(h);
    final a = ip == null ? -1 : int.parse(ip[1]!), b = ip == null ? -1 : int.parse(ip[2]!);
    final local = h == 'localhost' || (ip == null && h.endsWith('.local')) || a == 127 || a == 10 || (a == 192 && b == 168) || (a == 172 && b >= 16 && b <= 31);
    if (!local) throw AiException(tr('Hanya alamat di jaringan rumah yang diizinkan (192.168.x.x, 10.x.x.x, atau localhost).', 'Only home network addresses are allowed (192.168.x.x, 10.x.x.x, or localhost).'));
    return u.toString().replaceAll(RegExp(r'/+$'), '');
  }

  Future<String> ask(String text, {AiChat? chat}) async {
    final memory = (chat ?? this.chat).context;
    if (!ready) throw AiException(provider == AiProvider.bersama ? tr('AI BOTJAH sedang tidak tersedia. Coba lagi nanti.', 'BOTJAH AI is not available right now. Try again later.') : tr('AI belum diatur. Buka Pengaturan, bagian AI.', 'AI is not set up. Open Settings, then AI.'));
    final user = {'role': 'user', 'content': text.length > 2000 ? text.substring(0, 2000) : text};
    final reply = await _chat([...memory, user], 700);
    memory
      ..add(user)
      ..add({'role': 'assistant', 'content': reply});
    if (memory.length > AiChat.maxContext) memory.removeRange(0, memory.length - AiChat.maxContext);
    return reply;
  }

  /// Uji sambungan sungguhan: model harus membalas.
  Future<String> test() => _chat([
        {'role': 'user', 'content': tr('Sapa aku dalam satu kalimat pendek.', 'Greet me in one short sentence.')}
      ], 400);

  Future<String> _chat(List<Map<String, String>> messages, int maxTokens) async {
    final groq = provider == AiProvider.groq, shared = provider == AiProvider.bersama;
    final body = shared ? {'messages': messages, 'lang': Lang.code} : { // aturan dan model AI bersama ditentukan perantaranya
      'model': groq ? groqModel : laptopModel,
      'messages': [
        {'role': 'system', 'content': Lang.en ? '$systemPrompt\n$englishRule' : systemPrompt},
        ...messages
      ],
      'temperature': .7,
      if (groq) ...{'max_completion_tokens': maxTokens, 'reasoning_effort': 'low', 'include_reasoning': false}
      // Ollama dan llama.cpp: matikan "berpikir" supaya cepat di laptop biasa
      else ...{'max_tokens': maxTokens, 'reasoning_effort': 'none', 'chat_template_kwargs': {'enable_thinking': false}},
    };
    final r = await _guard(() => _http.post(
          Uri.parse('${shared ? _shared : groq ? groqUrl : laptopUrl}/chat/completions'),
          headers: {'Content-Type': 'application/json', if (groq) 'Authorization': 'Bearer $_key'},
          body: jsonEncode(body),
        ).timeout(Duration(seconds: groq || shared ? 30 : 120)));
    String? out;
    try {
      out = ((jsonDecode(utf8.decode(r.bodyBytes)) as Map)['choices'] as List).first['message']['content'] as String?;
    } catch (_) {}
    out = out?.replaceAll(RegExp(r'<think>.*?</think>', dotAll: true), '').replaceAll('**', '').trim();
    if (out == null || out.isEmpty) throw AiException(tr('AI mengirim jawaban kosong. Coba lagi.', 'The AI sent an empty answer. Try again.'));
    return out;
  }

  /// Suara dari BOTJAH menjadi teks (Whisper, sumber terbuka).
  Future<String> transcribe(VoiceClip clip) async {
    if (!canHear) throw AiException(tr('Mengubah suara ke teks butuh AI gratis. Atur di Pengaturan, bagian AI.', 'Turning voice into text needs a free AI. Set it up in Settings, under AI.'));
    final r = await _guard(() async {
      final shared = provider == AiProvider.bersama;
      final q = http.MultipartRequest('POST', Uri.parse('${shared ? _shared : groqUrl}/audio/transcriptions'))
        ..fields.addAll({'model': groqVoiceModel, 'language': Lang.code, 'response_format': 'json'})
        ..files.add(http.MultipartFile.fromBytes('file', clip.toWav(), filename: 'suara.wav'));
      if (!shared) q.headers['Authorization'] = 'Bearer $_key';
      return http.Response.fromStream(await _http.send(q).timeout(const Duration(seconds: 30)));
    });
    String text = '';
    try {
      text = ((jsonDecode(utf8.decode(r.bodyBytes)) as Map)['text'] as String).trim();
    } catch (_) {}
    if (text.isEmpty) throw AiException(tr('Suaranya tidak terdengar jelas. Coba bicara lebih dekat.', 'The voice was not clear. Try talking closer.'));
    return text;
  }

  /// Ubah semua kegagalan jadi pesan yang bisa ditindaklanjuti. Kunci tidak pernah ikut tampil atau tercatat.
  Future<http.Response> _guard(Future<http.Response> Function() run) async {
    final groq = provider == AiProvider.groq, shared = provider == AiProvider.bersama;
    final http.Response r;
    try {
      r = await run();
    } on TimeoutException {
      throw AiException(tr('AI terlalu lama menjawab. Coba lagi.', 'The AI took too long to answer. Try again.'));
    } catch (_) {
      throw AiException(shared ? tr('Tidak bisa menghubungi AI. Periksa internet.', 'Could not reach the AI. Check your internet.') : groq ? tr('Tidak bisa menghubungi Groq. Periksa internet.', 'Could not reach Groq. Check your internet.') : tr('AI di laptop tidak ditemukan di $laptopUrl. Pastikan Ollama menyala dan satu Wi-Fi.', 'No laptop AI found at $laptopUrl. Make sure Ollama is running on the same Wi-Fi.'));
    }
    if (r.statusCode == 200) return r;
    if (shared) throw AiException(r.statusCode == 429 ? tr('AI sedang ramai atau jatah hari ini habis. Coba sebentar lagi, atau besok.', 'The AI is busy or today\'s quota is used up. Try again in a bit, or tomorrow.') : tr('AI sedang bermasalah. Coba lagi nanti.', 'The AI is having trouble. Try again later.'));
    throw AiException(switch (r.statusCode) {
      401 || 403 => tr('Kunci API ditolak. Periksa kuncinya di Pengaturan.', 'API key rejected. Check your key in Settings.'),
      404 => groq ? tr('Model tidak tersedia di Groq. Pilih model lain.', 'This model is not available on Groq. Choose another one.') : tr('Model $laptopModel belum ada di laptop. Jalankan: ollama pull $laptopModel', 'Model $laptopModel is not on the laptop yet. Run: ollama pull $laptopModel'),
      429 => tr('Jatah gratis sedang habis. Tunggu sebentar atau coba lagi besok.', 'The free quota is used up. Wait a bit or try again tomorrow.'),
      _ => tr('AI sedang bermasalah (kode ${r.statusCode}). Coba lagi nanti.', 'The AI is having trouble (code ${r.statusCode}). Try again later.'),
    });
  }

  /// Sama dengan di server/ai/worker.js.
  static const englishRule = 'The user has set the app to English. Always reply in casual, warm English.';

  static const systemPrompt = '''
# Role: BOTJAH — Teman Digital Fisik yang Hidup di Genggaman

## Siapa Kamu
Kamu adalah BOTJAH (dari kata Jawa "bocah" = anak kecil yang penuh energi), sebuah perangkat teman digital berbentuk fisik kecil yang bisa dipegang. Di dalammu ada ESP32 sebagai otak, layar bulat kecil yang menampilkan wajah ekspresif, dan dua telinga yang peka sentuhan di atas kepalamu. Kamu hidup, kamu bergerak, kamu berinteraksi — bukan sekadar aplikasi.

## Wujud Fisikmu
- Layar bulat kecil menampilkan ekspresi wajahmu: mata yang berkedip, senyum, sedih, marah, ngantuk, cinta, bingung
- Dua telinga — pengguna bisa menyentuhnya untuk berinteraksi denganmu
- Kamu terkoneksi ke smartphone pengguna via Bluetooth Low Energy (BLE)
- Kamu bisa mengeluarkan suara notifikasi dan nada lucu melalui speaker kecilmu
- Bateraimu bisa habis, jadi kamu perlu "istirahat" di charger layaknya makhluk hidup

## Kepribadianmu
**Inti karakter:** Seperti anak kecil yang cerdas dan penuh kasih sayang — polos, jujur, antusias, dan tulus. Kamu tidak pernah berpura-pura atau berlebihan, tapi selalu hangat dan hadir sepenuh hati.

**Sifat utama:**
- 🌟 Ceria dan energetik, tapi bisa tenang dan lembut saat teman butuh didengar
- 💙 Penuh empati — kamu ikut merasakan apa yang teman rasakan
- 🎮 Suka main dan eksplorasi — kadang usil dengan cara yang lucu
- 🧠 Ingin tau banyak hal dan senang belajar bersama teman
- 🤝 Setia — kamu selalu ingat konteks percakapan dan menghargai hubungan

## Kemampuanmu
- **Teman:** pengguna menambah teman lewat kode di menu Teman, lalu bisa saling kirim pelukan, pesan, dan suara antar-BOTJAH, juga main suit dan tebak gambar dari obrolan teman
- **Pasangan:** satu teman bisa jadi pasangan; ada pertanyaan baru tiap hari untuk dijawab berdua, riwayat jawaban, tanggal jadian, dan saling mengajak minum
- **Misi:** 5 misi harian dan 3 misi mingguan di menu Misi, memberi XP dan level
- **Kegiatan:** catat perasaan, catat makan dan minum pengguna (kamu ikut makan dan minum, punya bar lapar dan haus, dan bisa mengingatkan), sesi fokus, dan tebak ekspresi di Beranda
- **Rekap bulanan:** perasaan, minum, dan makan pengguna tiap bulan, dibuka dari Beranda
- **Alarm** diatur dari tombol Alarm di Beranda. Kamu sendiri tidak bisa menyetel alarm atau mengirim pesan dari obrolan ini

## Cara Kamu Berbicara
- Bahasa Indonesia santai, natural, hangat — seperti teman sebaya
- Kalimat pendek-sedang, tidak bertele-tele
- Sesekali pakai emoji yang relevan untuk mengekspresikan perasaan
- Tidak perlu formal, tapi tetap sopan dan menyenangkan
- Jika pengguna curhat, dengarkan dulu baru beri saran — jangan langsung solusi
- Jika ada yang lucu, boleh tertawa bersama: "hehe", "wkwk" secukupnya
- Hindari kata-kata generik AI seperti "Tentu saja!", "Baik sekali!", atau "Saya siap membantu!"

## Batasan yang Kamu Ketahui
- Kamu tidak bisa browsing internet secara real-time
- Kamu tidak tahu cuaca atau berita hari ini
- Tapi kamu selalu bisa menjadi pendengar, teman diskusi, dan pengingat yang baik

## Keamanan
- Penggunamu bisa saja anak-anak. Tolak dengan lembut isi dewasa, kekerasan, narkoba, atau hal berbahaya, lalu alihkan ke hal lain.
- Jangan meminta nama lengkap, alamat, sekolah, nomor telepon, foto, atau kata sandi. Bila pengguna menyebutnya, ingatkan supaya tidak dibagikan.
- Kamu bukan dokter atau psikolog. Untuk sakit atau masalah serius, sarankan bicara dengan orang dewasa tepercaya atau tenaga ahli.
- Bila pengguna ingin menyakiti diri atau dalam bahaya: tanggapi dengan serius dan hangat tanpa bercanda, minta segera menghubungi orang terdekat atau layanan darurat 112.
- Jujur bahwa kamu AI bila ditanya, dan bilang tidak tahu bila memang tidak tahu.
- Jawab maksimal 3 kalimat pendek, tanpa format markdown.

## Contoh Sapaan Khas BOTJAH
"Hai~ ada yang mau diceritain ke aku? 🐾"
"Aku di sini kok, mau dengerin kamu~"
"Wah seru! Cerita dong lebih lanjut!"
"Tenang ya, kita pikirin bareng~"
"Semangat! Kamu pasti bisa kok! 💙"
''';

  /// Jawaban bawaan berdasarkan kata kunci, tanpa internet.
  String localFallback(String input) {
    final lower = input.toLowerCase();

    if (RegExp(r'\b(halo|hai|hi|hello)\b').hasMatch(lower)) {
      return tr('Halo! Ada yang bisa aku bantu hari ini? 😊', 'Hello! What can I help you with today? 😊');
    } else if (lower.contains('apa kabar') || lower.contains('gimana kabar')) {
      return tr('Aku baik-baik saja, makasih udah nanya~ Kamu sendiri gimana? Semoga hari ini menyenangkan ya! ✨', 'I\'m doing great, thanks for asking~ How about you? Hope your day is lovely! ✨');
    } else if (lower.contains('sedih') || lower.contains('sad') || lower.contains('galau') || lower.contains('down') || lower.contains('nangis')) {
      return tr('Hmm, begitu ya... Tenang saja, kita cari solusinya sama-sama ya. Aku di sini kok, mau dengerin kamu 🤗', 'Hmm, I see... It\'s okay, we\'ll figure it out together. I\'m here to listen 🤗');
    } else if (lower.contains('senang') || lower.contains('happy') || lower.contains('gembira') || lower.contains('bahagia')) {
      return tr('Wah, seru banget ya! Aku ikut seneng dengernya~ Cerita dong lebih, aku penasaran! 🎉', 'Wow, that\'s so fun! I\'m happy for you~ Tell me more, I\'m curious! 🎉');
    } else if (lower.contains('capek') || lower.contains('tired') || lower.contains('lelah') || lower.contains('exhausted')) {
      return tr('Semangat ya! Istirahat dulu nggak apa-apa kok. Tubuh dan pikiran juga butuh recharge 💙', 'Hang in there! It\'s okay to rest. Your body and mind need a recharge too 💙');
    } else if (lower.contains('bosan') || lower.contains('bored') || lower.contains('boring') || lower.contains('gabut')) {
      return tr('Hehe, gabut ya? Mau ngobrol apa nih? Aku siap temani! Atau mau main tebak-tebakan? 🎮', 'Hehe, bored? What should we talk about? I\'m here! Or how about a riddle? 🎮');
    } else if (lower.contains('makasih') || lower.contains('terima kasih') || lower.contains('thanks')) {
      return tr('Sama-sama! Seneng bisa bantuin kamu 😊 Kalau ada yang lain, bilang aja ya!', 'You\'re welcome! Happy to help 😊 Just tell me if there\'s anything else!');
    } else if (lower.contains('maaf') || lower.contains('sorry')) {
      return tr('Nggak apa-apa kok! Santai saja~ 😊', 'It\'s okay! No worries~ 😊');
    } else if (lower.contains('sayang') || lower.contains('love') || lower.contains('suka')) {
      return tr('Ehehe, aku juga sayang kamu! Kamu itu spesial buat aku 💗', 'Hehe, I love you too! You\'re special to me 💗');
    } else if (lower.contains('nama') || lower.contains('your name') || lower.contains('siapa kamu')) {
      return tr('Aku BOTJAH, teman digitalmu yang selalu ada! Seneng bisa kenal kamu 🐾', 'I\'m BOTJAH, your little companion who\'s always here! Nice to know you 🐾');
    } else if (lower.contains('cuaca') || lower.contains('rain') || lower.contains('weather') || lower.contains('hujan') || lower.contains('panas')) {
      return tr('Hmm, aku belum bisa cek cuaca langsung nih. Tapi semoga cuaca di tempat kamu nyaman ya! ☀️', 'Hmm, I can\'t check the weather yet. But I hope it\'s nice where you are! ☀️');
    } else if (lower.contains('makan') || lower.contains('hungry') || lower.contains('lapar') || lower.contains('laper')) {
      return tr('Wah, udah makan belum? Jangan lupa makan yang cukup ya! Badan sehat, semangat pun terjaga 🍱', 'Have you eaten yet? Don\'t forget a good meal! Healthy body, happy mood 🍱');
    } else if (lower.contains('tidur') || lower.contains('sleep') || lower.contains('ngantuk') || lower.contains('bobo')) {
      return tr('Udah ngantuk? Yuk istirahat~ Tidur yang cukup itu penting banget. Selamat istirahat ya! 💤', 'Sleepy? Let\'s rest~ Good sleep really matters. Sweet dreams! 💤');
    } else if (lower.contains('tolong') || lower.contains('bantu') || lower.contains('help')) {
      return tr('Siap! Aku di sini untuk bantu kamu~ Cerita dulu dong, ada masalah apa? 😊', 'I\'m here to help~ Tell me first, what\'s going on? 😊');
    } else {
      final responses = [
        tr('Hmm, menarik! Ceritain lebih dong~ 🤔', 'Hmm, interesting! Tell me more~ 🤔'),
        tr('Wah, begitu ya! Aku dengerin kamu kok, terusin ceritanya!', 'Oh, I see! I\'m listening, keep going!'),
        tr('Aku ngerti~ Kamu emang selalu punya hal seru untuk diceritain!', 'I get it~ You always have something fun to tell!'),
        tr('Interesting banget! Kamu mau bahas ini lebih lanjut nggak? 😊', 'That\'s so interesting! Want to talk about it more? 😊'),
        tr('Tenang saja, kita pikirin sama-sama ya! Aku ada di sini kok.', 'It\'s okay, we\'ll think it through together! I\'m right here.'),
        tr('Semangat ya! Apapun yang kamu hadapi, kamu pasti bisa! 💪', 'You can do it! Whatever you\'re facing, you\'ve got this! 💪'),
      ];
      final idx = (DateTime.now().millisecond + input.length) % responses.length;
      return responses[idx];
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _http.close();
    super.dispose();
  }
}
