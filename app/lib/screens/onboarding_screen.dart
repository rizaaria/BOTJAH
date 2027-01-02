import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../lang.dart';
import '../theme.dart';
import '../services/ble_service.dart';
import '../services/botjah_link.dart';
import '../services/notif.dart';
import '../widgets/botjah_3d.dart';
import '../widgets/ui.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/botjah_device.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  bool _searched = false;

  Future<void> _scan() async {
    final ble = context.read<BleService>();
    setState(() => _searched = true);
    if (!BleService.supported) return;
    // Izin baru diminta saat memang mencari alat
    await [Permission.bluetoothScan, Permission.bluetoothConnect, Permission.locationWhenInUse].request();
    await ble.startScan();
  }

  Future<void> _connect(ScanResult result) async {
    final ble = context.read<BleService>();
    final device = context.read<BotjahDevice>(), notif = context.read<Notif>();
    ble.stopScan();

    final name = await _showNameDialog(result.device.platformName);
    if (name == null || !mounted) return;

    try {
      await ble.connectToDevice(result);
      if (!ble.isConnected) return; // pesan kesalahan tampil dari ble.lastError
      await device.setName(name);
      await device.setDeviceMac(result.device.remoteId.str);
      await notif.offer();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Gagal terhubung: $e', 'Could not connect: $e'))),
      );
    }
  }

  Future<String?> _showNameDialog(String deviceName) async {
    return askText(context, title: tr('Beri nama BOTJAH-mu', 'Name your BOTJAH'), initial: deviceName.isEmpty || deviceName.startsWith('BOTJAH-') ? 'BOTJAH' : deviceName, ok: tr('Lanjut', 'Next'), max: 20);
  }

  @override
  Widget build(BuildContext context) {
    final ble = context.watch<BleService>();
    final busy = ble.state == BleConnectionState.scanning || ble.state == BleConnectionState.connecting;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                FittedBox(child: Segments(const ['Indonesia', 'English'], Lang.en ? 1 : 0, (i) => Lang.i.set(i == 1 ? 'en' : 'id'))),
                const Botjah3D(color: 'hitam', mood: MoodType.happy, size: 280),
                Text(tr('Halo, aku BOTJAH', 'Hi, I\'m BOTJAH'), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: AppColors.ink)),
                const SizedBox(height: 8),
                Text(
                  tr('Belum punya alatnya? Pakai BOTJAH virtual dulu, fiturnya sama.', 'No device yet? Start with a virtual BOTJAH, it has the same features.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.ink2, fontSize: 15, height: 1.4),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      ble.stopScan();
                      context.read<BotjahLink>().startDemo();
                    },
                    child: Text(tr('Mulai tanpa alat', 'Start without a device'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: busy ? null : _scan,
                  child: Text(ble.state == BleConnectionState.scanning
                      ? tr('Mencari BOTJAH...', 'Looking for BOTJAH...')
                      : ble.state == BleConnectionState.connecting
                          ? ble.pairing ? tr('Menunggu kode...', 'Waiting for code...') : tr('Menghubungkan...', 'Connecting...')
                          : tr('Hubungkan alat BOTJAH', 'Connect a BOTJAH device')),
                ),
                if (busy) const Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.teal)),
                if (ble.pairing) const Padding(padding: EdgeInsets.only(bottom: 12), child: CodeHint()),
                ...ble.scanResults.map((r) => _DeviceTile(result: r, onConnect: () => _connect(r))),
                if (_searched && !busy && (ble.scanResults.isEmpty || ble.lastError != null))
                  Text(
                    !BleService.supported
                        ? tr('Bluetooth hanya tersedia di aplikasi ponsel.', 'Bluetooth only works in the phone app.')
                        : ble.lastError ?? tr('BOTJAH tidak ditemukan. Pastikan alat menyala, dekat dengan HP, dan memakai Bluetooth (menu Koneksi di alat).', 'BOTJAH not found. Make sure it is on, close to your phone, and using Bluetooth (Connection menu on the device).'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.amber, fontSize: 13),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tampil selama kotak kode dari Android terbuka.
class CodeHint extends StatelessWidget {
  const CodeHint({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppColors.sunBg, borderRadius: BorderRadius.circular(20)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.pin_rounded, color: AppColors.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(tr('Lihat layar BOTJAH, lalu ketik 6 angkanya di HP ini. Bila kotaknya tidak muncul, buka panel notifikasi HP. Cukup sekali saja.', 'Look at BOTJAH\'s screen, then type its 6 digits on this phone. If no box appears, open your notification panel. You only do this once.'),
                style: const TextStyle(fontSize: 14, height: 1.4, color: AppColors.ink)),
          ),
        ]),
      );
}

class _DeviceTile extends StatelessWidget {
  final ScanResult result;
  final VoidCallback onConnect;
  const _DeviceTile({required this.result, required this.onConnect});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.device.platformName.isEmpty ? 'BOTJAH' : result.device.platformName,
                  style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.ink),
                ),
                Text(tr('Siap dihubungkan', 'Ready to connect'), style: const TextStyle(color: AppColors.ok, fontSize: 12)),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: onConnect,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.sun,
              foregroundColor: AppColors.ink,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(tr('Hubungkan', 'Connect'), style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
