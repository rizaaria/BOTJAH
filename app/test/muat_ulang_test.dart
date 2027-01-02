import 'package:botjah_app/main.dart';
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/services/account.dart';
import 'package:botjah_app/services/ai_service.dart';
import 'package:botjah_app/services/notif.dart';
import 'package:botjah_app/services/social.dart';
import 'package:botjah_app/services/sync.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'akun_test.dart' show Awan, Hp, isiHp, pindah, setup;
import 'social_test.dart' show MemSeed;
import 'widget_test.dart' show FakeKeys;

/// Lewat start() yang asli: HP baru masuk, semua layanan dimuat ulang dengan isi akun, lalu keluar lagi.
void main() {
  testWidgets('masuk di HP baru, lalu keluar', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    FlutterSecureStorage.setMockInitialValues({});
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(Notif.channel, (c) async => null);
    final awan = Awan(), lama = Hp(awan);
    await t.runAsync(() async {
      await Mesh.load('klasik', 'kucing');
      pindah({});
      await isiHp(lama);
      await lama.masuk();
    });
    // Perubahan tema alat virtual di akun: HP baru langsung bisa dipakai
    final nama = awan.docs.keys.firstWhere((k) => k.endsWith('/profil'));
    final d = (awan.docs[nama]!['d'] as Map)['stringValue'] as String;
    awan.docs[nama]!['d'] = {'stringValue': d.replaceFirst('{', '{"device_mac":"DEMO",')};

    pindah({});
    final seed = DeviceSeedStore(), sesi = MemSeed();
    final akun = Account(setup: setup, client: awan.client, store: sesi, google: (_) async => 'ana');
    final sync = Sync(akun, seed: seed, aiKey: FakeKeys(), linkKey: MemSeed());
    Future<void> tunggu(bool Function() f) async {
      for (var i = 0; i < 80 && !f(); i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(f(), isTrue);
    }

    bool ada(String s) => find.text(s).evaluate().isNotEmpty;
    X baca<X>() => t.element(find.byType(AppRoot)).read<X>();
    await t.runAsync(() => start(account: akun, sync: sync));
    await tunggu(() => ada('Masuk dengan Google'));
    final kosong = baca<Social>();
    await t.tap(find.byKey(const ValueKey('masuk')));
    await tunggu(() => ada('Beranda'));
    expect(baca<BotjahDevice>().name, 'Miko');
    expect(baca<AiService>().chats.single.title, 'halo');
    final s = baca<Social>();
    expect((identical(s, kosong), s.enabled, s.nickname, s.messages(s.friends.single).first.text), (false, true, 'Ana', 'rahasia kecil'));
    expect(t.takeException(), isNull);

    sync.leave().ignore();
    await tunggu(() => ada('Masuk dengan Google'));
    expect((baca<Social>().enabled, baca<BotjahDevice>().deviceMac, baca<AiService>().chats.length, sesi.v), (false, '', 0, null));
    expect(awan.docs.keys.where((k) => k.contains('/c_')), isNotEmpty); // isi akun tetap ada
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    sync.dispose();
    await t.pump(const Duration(seconds: 30));
  });
}
