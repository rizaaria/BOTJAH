// Foto tiap layar untuk diperiksa mata: flutter test --update-goldens test/alat/foto_layar.dart
import 'package:botjah_app/main.dart';
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/screens/ai_chat_screen.dart';
import 'package:botjah_app/screens/alarm_screen.dart';
import 'package:botjah_app/screens/play_screens.dart';
import 'package:botjah_app/services/ai_chat.dart';
import 'package:botjah_app/services/ai_service.dart';
import 'package:botjah_app/screens/ai_chats_screen.dart';
import 'package:botjah_app/screens/contacts_screen.dart';
import 'package:botjah_app/services/progress.dart' hide Badge;
import 'package:botjah_app/services/notif.dart';
import 'package:botjah_app/services/social.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:botjah_app/widgets/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../widget_test.dart' show open, settle, close, read, reveal;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final n = FontLoader('Nunito');
    for (final w in [500, 700, 900]) {
      n.addFont(rootBundle.load('assets/fonts/Nunito-$w.ttf'));
    }
    await n.load();
    await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await Mesh.load('klasik', 'kucing');
    await Mesh.load('beruang', 'beruang');
  });
  Future<void> foto(WidgetTester t, String n) => expectLater(find.byType(MaterialApp), matchesGoldenFile('layar_$n.png'));

  testWidgets('layar', (t) async {
    final notif = Notif(supported: true)..on = true;
    await open(t, notif: notif, prefs: {'device_mac': 'DEMO', 'botjah_name': 'Miko', 'xp': 260});
    t.view.physicalSize = const Size(780, 3400);
    t.view.devicePixelRatio = 2;
    final p = read<Progress>(t), s = read<Social>(t);
    p.setMood(3);
    p.record(Act.water, 3);
    final q = p.daily;
    p.record(q[0].act, q[0].target);
    p.claim(q[0]);
    p.record(q[1].act, q[1].target);
    await settle(t);
    await t.pump(const Duration(seconds: 4));
    await settle(t);
    await foto(t, 'beranda');
    await t.tap(find.text('Misi').last);
    await settle(t);
    await foto(t, 'misi');
    await t.tap(find.text('Teman').last);
    await settle(t);
    await foto(t, 'teman_awal');
    await t.runAsync(() => s.enable('Riko'));
    s.addPractice();
    s.askCouple(s.friends.single);
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(seconds: 4));
    await settle(t);
    await foto(t, 'teman');
    await t.tap(find.descendant(of: find.byType(Segments), matching: find.text('Teman')));
    await settle(t);
    await foto(t, 'teman_lain');
    s.sendText(s.partner!, 'Udah makan belum?');
    s.sendAction(s.partner!, 'hug');
    await t.tap(find.text('Pengaturan'));
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(seconds: 4));
    await settle(t);
    await foto(t, 'pengaturan');
    t.view.physicalSize = const Size(780, 1688);
    await t.tap(find.text('Teman').last);
    await settle(t);
    await t.tap(find.text('Pasangan').first);
    await settle(t);
    await t.ensureVisible(find.textContaining('Buka obrolan'));
    await settle(t);
    await t.tap(find.textContaining('Buka obrolan'));
    await settle(t);
    await foto(t, 'obrolan');
    final nav = Navigator.of(t.element(find.byType(AppRoot, skipOffstage: false)));
    nav.pop();
    await settle(t);
    await t.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, 2000));
    await settle(t);
    await t.tap(find.descendant(of: find.byType(Segments), matching: find.textContaining('Teman')));
    await settle(t);
    await t.tap(find.text('Tambah'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await settle(t);
    await foto(t, 'tambah');
    nav.pop();
    await settle(t);
    await t.tap(find.text('Beranda'));
    await settle(t);
    await t.tap(find.byTooltip('Dandani'));
    await settle(t);
    await foto(t, 'dandani');
    await read<BotjahDevice>(t).adopt(const Look('hitam', 'klasik', 'kucing'));
    await settle(t);
    await foto(t, 'dandani_sama');
    await read<BotjahDevice>(t).setLook(ears: 'beruang');
    await settle(t);
    await foto(t, 'dandani_coba');
    nav.pop();
    await settle(t);
    final ai = read<AiService>(t), lama = AiChat(at: DateTime(2026, 12, 20));
    await ai.add(lama, const AiMsg('Kasih ide masak buat akhir pekan yang gampang dan murah meriah dong', me: true));
    await ai.add(lama, const AiMsg('Coba nasi goreng telur, gampang banget!'));
    lama.at = DateTime(2026, 12, 20);
    await ai.add(ai.chat, const AiMsg('Aku lagi capek, temani ya', me: true));
    await ai.add(ai.chat, const AiMsg('Sini duduk dulu. Hari ini panjang banget ya? Cerita pelan-pelan, aku dengerin.'));
    read<AiService>(t).sharedUrl = 'https://contoh.workers.dev';
    for (final (n, w) in [('alarm', const AlarmScreen()), ('chat', const AiChatScreen()), ('riwayat', const AiChatsScreen()), ('kontak', const ContactsScreen()), ('profil', FriendProfileScreen(id: s.friends.first.id)), ('fokus', const FocusScreen()), ('tebak', const GuessScreen(seed: 4)), ('meja', const DeskScreen())]) {
      nav.push(MaterialPageRoute<void>(builder: (_) => w));
      await settle(t);
      await foto(t, n);
      nav.pop();
      await settle(t);
    }
    // HP kecil dan teks besar: tidak boleh ada yang meluap
    t.view.physicalSize = const Size(640, 1136);
    t.platformDispatcher.textScaleFactorTestValue = 1.4;
    for (final tab in ['Beranda', 'Misi', 'Teman', 'Pengaturan']) {
      await t.tap(find.text(tab).last);
      await settle(t);
      await foto(t, 'kecil_$tab');
      for (var i = 0; i < 6; i++) {
        await t.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, -420), warnIfMissed: false);
        await settle(t);
      }
    }
    await t.tap(find.text('Pengaturan').last);
    await settle(t);
    for (final (n, label) in [('ai', 'AI'), ('notif', 'Notifikasi'), ('layar', 'Layar dan suara'), ('telinga', 'Panduan telinga'), ('tentang', 'Tentang BOTJAH')]) {
      await t.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, 3000));
      await settle(t);
      await reveal(t, find.text(label));
      await t.tap(find.text(label));
      await settle(t);
      await foto(t, 'kecil_$n');
      nav.pop();
      await settle(t);
    }
    for (final (n, w) in [('alarm', const AlarmScreen()), ('riwayat', const AiChatsScreen()), ('kontak', const ContactsScreen()), ('profil', FriendProfileScreen(id: s.friends.first.id))]) {
      nav.push(MaterialPageRoute<void>(builder: (_) => w));
      await settle(t);
      await foto(t, 'kecil_$n');
      nav.pop();
      await settle(t);
    }
    t.platformDispatcher.clearTextScaleFactorTestValue();
    t.view.physicalSize = const Size(780, 1688);
    read<BotjahDevice>(t).setDeviceMac('');
    await settle(t);
    await foto(t, 'mulai');
    await close(t);
  });
}
