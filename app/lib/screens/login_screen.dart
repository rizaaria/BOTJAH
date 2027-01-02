import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../lang.dart';
import '../models/botjah_device.dart';
import '../services/account.dart';
import '../services/progress.dart';
import '../services/sync.dart';
import '../theme.dart';
import '../widgets/botjah_3d.dart';
import '../widgets/ui.dart';
import 'privacy_screen.dart';

/// Pintu masuk. Sekali saja: sesudahnya aplikasi bisa dipakai tanpa internet.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String? _step, _error;

  Future<void> _enter() async {
    final account = context.read<Account>(), sync = context.read<Sync>();
    void step(String? s) {
      if (mounted) setState(() => _step = s);
    }

    setState(() => _error = null);
    step(tr('Membuka Google...', 'Opening Google...'));
    try {
      if (!await account.signIn()) return step(null);
      step(tr('Mengambil datamu...', 'Getting your data...'));
      var found = await sync.meet();
      if (found == Found.ask) {
        if (!mounted) return;
        final keep = await _choose(sync.cloudSummary);
        if (keep == null) {
          await account.forget();
          return step(null);
        }
        found = keep ? Found.empty : Found.restored;
      }
      if (found == Found.restored) {
        // Semua layanan dimuat ulang dengan isi dari akun
        await sync.relaunch!(() async {
          await sync.settle(keep: false);
          await account.finish();
        });
        return;
      }
      if (found == Found.empty) await sync.settle(keep: true);
      await account.finish();
      sync.push(force: true).ignore();
    } on AccountException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      debugPrint('[Akun] $e');
      if (mounted) setState(() => _error = tr('Login gagal. Coba lagi sebentar.', 'Sign-in failed. Try again in a moment.'));
    }
    step(null);
  }

  /// true: isi HP ini, false: isi akun, null: batal.
  Future<bool?> _choose((int, int, int) c) {
    final xp = context.read<Progress>().level;
    final (l, f, n) = c;
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (d) => AlertDialog(
        title: Text(tr('Pakai data yang mana?', 'Which data do you want to use?')),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('Akun dan HP ini sama-sama sudah punya data. Yang tidak dipilih akan dihapus.', 'Your account and this phone both have data. The one you do not choose will be deleted.'), style: const TextStyle(color: AppColors.ink2)),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Data akun', 'Account data'))),
          const SizedBox(height: 4),
          Text(tr('Level $l, $f teman, $n obrolan AI', 'Level $l, friends: $f, AI chats: $n'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
          const SizedBox(height: 14),
          OutlinedButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('Data HP ini', 'This phone\'s data'))),
          const SizedBox(height: 4),
          Text(tr('Level $xp', 'Level $xp'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Batal', 'Cancel')))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<Account>(), error = _error ?? (account.notice.isEmpty ? null : account.notice);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              FittedBox(child: Segments(const ['Indonesia', 'English'], Lang.en ? 1 : 0, (i) => Lang.i.set(i == 1 ? 'en' : 'id'))),
              const Botjah3D(color: 'hitam', mood: MoodType.happy, size: 240),
              Text(tr('Masuk ke BOTJAH', 'Sign in to BOTJAH'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, height: 1.2, fontWeight: FontWeight.w900, color: AppColors.ink)),
              const SizedBox(height: 8),
              Text(
                tr('Teman, level, dan obrolanmu tersimpan di akun, jadi tidak hilang saat ganti HP. Cukup sekali masuk.', 'Your friends, level, and chats are saved to your account, so they survive a new phone. You only sign in once.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.ink2, fontSize: 15, height: 1.4),
              ),
              const SizedBox(height: 24),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(error, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.pink, fontSize: 14, fontWeight: FontWeight.w700)),
                ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(key: const ValueKey('masuk'), onPressed: _step == null ? _enter : null, child: Text(_step ?? tr('Masuk dengan Google', 'Sign in with Google'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
              ),
              const SizedBox(height: 8),
              TextButton(onPressed: () => showPrivacy(context), child: Text(tr('Kebijakan privasi', 'Privacy policy'))),
            ]),
          ),
        ),
      ),
    );
  }
}
