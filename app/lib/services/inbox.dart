import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'voice_clip.dart';
import '../lang.dart';

class InboxItem {
  final int action; // 0 peluk, 1 cubit, 2 kangen, -1 suara
  final VoiceClip? voice;
  final bool sample; // contoh dari BOTJAH virtual
  final DateTime time;
  InboxItem.action(this.action, {this.sample = false})
      : voice = null,
        time = DateTime.now();
  InboxItem.voice(VoiceClip this.voice, {this.sample = false})
      : action = -1,
        time = DateTime.now();

  String get title => voice != null
      ? tr('Pesan suara · ${(voice!.duration.inMilliseconds / 1000).toStringAsFixed(1)} dtk', 'Voice message · ${(voice!.duration.inMilliseconds / 1000).toStringAsFixed(1)} s')
      : [tr('Pelukan', 'Hug'), tr('Cubitan', 'Pinch'), tr('Kangen', 'Misses you')][action];
}

/// Yang datang dari alat. Hanya di memori: hilang saat aplikasi ditutup dan tidak dikirim ke mana pun.
class Inbox extends ChangeNotifier {
  Inbox({Future<void> Function(Uint8List wav)? play}) : _playWav = play;
  static const maxItems = 20;

  final List<InboxItem> _items = [];
  List<InboxItem> get items => List.unmodifiable(_items);

  /// Dipanggil sekali untuk tiap kiriman baru. true: sudah diteruskan ke teman, jangan dijawab AI.
  bool Function(InboxItem)? onNew;

  /// Diisi layar chat saat terbuka: suara dijawab AI.
  void Function(VoiceClip)? onVoiceForChat;

  final Future<void> Function(Uint8List wav)? _playWav;
  AudioPlayer? _player;

  void add(InboxItem i) {
    _items.insert(0, i);
    if (_items.length > maxItems) _items.removeLast();
    notifyListeners();
    final taken = onNew?.call(i) ?? false;
    if (i.voice != null && !taken) onVoiceForChat?.call(i.voice!);
  }

  void clear() {
    _items.clear();
    notifyListeners();
  }

  /// false bila tidak bisa diputar.
  Future<bool> play(VoiceClip clip) async {
    final wav = clip.toWav();
    final custom = _playWav;
    try {
      if (custom != null) {
        await custom(wav);
      } else {
        final p = _player ??= AudioPlayer();
        await p.stop();
        await p.play(BytesSource(wav, mimeType: 'audio/wav'));
      }
      return true;
    } catch (e) {
      debugPrint('[Suara] $e');
      return false;
    }
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }
}
