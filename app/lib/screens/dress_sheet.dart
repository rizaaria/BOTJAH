import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../lang.dart';
import '../models/aksesori.dart';
import '../models/botjah_device.dart';
import '../services/botjah_link.dart';
import '../services/progress.dart';
import '../services/updates.dart';
import '../services/foto_latar.dart';
import '../theme.dart';
import '../widgets/backdrop_box.dart';
import '../widgets/botjah_3d.dart';
import '../widgets/ui.dart';

/// Warna, telinga, ekor, dan latar.
void showDress(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true, // tidak naik sampai ke lubang kamera
      constraints: BoxConstraints(maxWidth: 480, maxHeight: MediaQuery.sizeOf(context).height * .86),
      builder: (_) => const _Dress(),
    );

/// Pembeda antara percobaan di aplikasi dan bentuk alat aslinya.
class _RealLook extends StatefulWidget {
  final BotjahDevice d;
  const _RealLook(this.d);
  @override
  State<_RealLook> createState() => _RealLookState();
}

class _RealLookState extends State<_RealLook> {
  bool _busy = false;
  String? _note;

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await context.read<BotjahLink>().saveLook();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _note = ok ? null : tr('Belum tersimpan. Dekatkan BOTJAH, sentuh telinganya, lalu coba lagi.', 'Not saved yet. Bring BOTJAH closer, touch its ear, then try again.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    if (!d.experimenting) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.check_circle_rounded, size: 18, color: AppColors.ok),
          const SizedBox(width: 8),
          Flexible(child: Text(tr('Sama dengan BOTJAH aslimu', 'Same as your real BOTJAH'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink2))),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        color: AppColors.sunBg,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('Ini percobaan di aplikasi', 'This is a try-out in the app'), style: const TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(tr('Aslinya ${d.real!.label}. Kalau alatnya sudah kamu ganti, simpan supaya ikut berubah.', 'The real one: ${d.real!.label}. If you have changed the device itself, save to match it.'), style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
          if (_note != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_note!, style: const TextStyle(fontSize: 13, color: AppColors.pink, fontWeight: FontWeight.w700))),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton(onPressed: _busy ? null : d.backToReal, child: Text(tr('Seperti aslinya', 'Back to real look'))),
            FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? tr('Menyimpan...', 'Saving...') : tr('Simpan ke BOTJAH', 'Save to BOTJAH'))),
          ]),
        ]),
      ),
    );
  }
}

class _Dress extends StatelessWidget {
  const _Dress();
  @override
  Widget build(BuildContext context) {
    final d = context.watch<BotjahDevice>(), p = context.watch<Progress>();
    context.watch<Updates>(); // latar tambahan bisa datang belakangan
    final b = Backdrop.of(d.scene);
    void did(void Function() f) {
      f();
      p.record(Act.dress);
    }

    Widget label(String t) => Padding(padding: const EdgeInsets.fromLTRB(0, 16, 0, 8), child: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)));
    Widget chips(Map<String, String> m, String now, void Function(String) set) => Wrap(spacing: 8, runSpacing: 0, children: [
          for (final e in m.entries)
            ChoiceChip(
              key: ValueKey('gaya-${e.value}'),
              label: Text(e.value),
              selected: now == e.key,
              onSelected: (_) => did(() => set(e.key)),
              showCheckmark: false,
              labelStyle: TextStyle(fontFamily: 'Nunito', fontSize: 14, fontWeight: FontWeight.w700, color: now == e.key ? Colors.white : AppColors.ink),
              selectedColor: AppColors.ink,
              backgroundColor: AppColors.card2,
              side: BorderSide.none,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            ),
        ]);
    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
          child: Row(children: [
            Expanded(child: Text(tr('Dandani', 'Dress up'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900))),
            TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Selesai', 'Done'))),
          ]),
        ),
        // BOTJAH-nya tetap terlihat saat pilihan di bawahnya digulir
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: BackdropBox(
            b,
            radius: 26,
            child: Padding(padding: const EdgeInsets.all(8), child: Center(child: Botjah3D(color: d.bodyColor, ears: d.ears, tail: d.tail, hat: d.hat, outfit: d.outfit, mood: MoodType.happy, size: (MediaQuery.sizeOf(context).height * .22).clamp(110, 190), freeTurn: true, floor: b.floor))),
          ),
        ),
        Flexible(child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (d.real != null) _RealLook(d),
          label(tr('Warna badan', 'Body color')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in BotjahDevice.bodyColors)
              SizedBox(
                child: Semantics(
                  button: true,
                  selected: d.bodyColor == c,
                  label: tr('Warna $c', '${BotjahDevice.colorName(c)} color'),
                  child: GestureDetector(
                    key: ValueKey('color-$c'),
                    onTap: () => did(() => d.setBodyColor(c)),
                    child: Container(
                      width: 48,
                      height: 48,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(width: 3, color: d.bodyColor == c ? AppColors.ink : Colors.transparent)),
                      child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: skinColor(c), border: Border.all(color: AppColors.line))),
                    ),
                  ),
                ),
              ),
          ]),
          label(tr('Telinga', 'Ears')),
          chips(BotjahDevice.earNames, d.ears, (v) => d.setLook(ears: v)),
          label(tr('Ekor', 'Tail')),
          chips(BotjahDevice.tailNames, d.tail, (v) => d.setLook(tail: v)),
          label(tr('Aksesori', 'Accessories')),
          Wrap(spacing: 8, children: [
            for (final a in Aksesori.all) _AccChip(a, on: (a.outfit ? d.outfit : d.hat) == a.id, open: p.level >= a.level || (a.outfit ? d.outfit : d.hat) == a.id, tap: (on) => did(() => a.outfit ? d.setLook(outfit: on ? a.id : '') : d.setLook(hat: on ? a.id : ''))),
          ]),
          Text(
              d.outfit.isEmpty
                  ? tr('Satu hiasan kepala dan satu baju bisa dipakai bersamaan.', 'You can wear one head piece and one outfit together.')
                  : tr('Rok memakai lubang ekor, jadi ekornya dilepas dulu.', 'The skirt uses the tail slot, so the tail comes off.'),
              style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
          label(tr('Latar', 'Backdrop')),
          Wrap(spacing: 10, runSpacing: 10, children: [
            if (FotoLatar.supported) _PhotoTile(selected: b.id == Backdrop.photoId, done: () => did(() => d.setLook(scene: Backdrop.photoId))),
            for (final (i, x) in Backdrop.all.indexed)
              Semantics(
                button: true,
                selected: b.id == x.id,
                label: p.level >= x.level ? tr('Latar ${x.name}', '${x.name} backdrop') : tr('Latar ${x.name}, terbuka di level ${x.level}', '${x.name} backdrop, unlocks at level ${x.level}'),
                excludeSemantics: true,
                child: GestureDetector(
                  key: ValueKey('latar-$i'),
                  onTap: p.level >= x.level ? () => did(() => d.setLook(scene: x.id)) : null,
                  child: SizedBox(
                    width: 72,
                    child: Column(children: [
                      SizedBox(
                        height: 52,
                        width: 72,
                        child: BackdropBox(
                          x,
                          radius: 16,
                          small: true,
                          border: b.id == x.id ? Border.all(width: 3, color: AppColors.ink) : null,
                          child: Center(child: p.level >= x.level ? null : Icon(Icons.lock_rounded, size: 20, color: x.dark ? Colors.white : AppColors.ink)),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(p.level >= x.level ? x.name : 'Level ${x.level}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.ink2)),
                    ]),
                  ),
                ),
              ),
          ]),
          if (b.id == Backdrop.photoId) ...[
            const SizedBox(height: 8),
            Text(tr('Fotomu hanya disimpan di HP ini. Teman tidak bisa melihatnya.', 'Your photo stays on this phone. Friends cannot see it.'), style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
            Wrap(spacing: 4, children: [
              TextButton(onPressed: () => _pickPhoto(context, () => d.setLook(scene: Backdrop.photoId)), child: Text(tr('Ganti foto', 'Change photo'))),
              TextButton(
                onPressed: () async {
                  await d.setLook(scene: Backdrop.builtIn.first.id);
                  await FotoLatar.remove();
                  await d.setLook(); // petaknya kembali kosong
                },
                child: Text(tr('Hapus foto', 'Remove photo'), style: const TextStyle(color: AppColors.pink)),
              ),
            ]),
          ],
        ]),
      )),
      ]),
    );
  }
}

class _AccChip extends StatelessWidget {
  const _AccChip(this.a, {required this.on, required this.open, required this.tap});
  final Aksesori a;
  final bool on, open;
  final void Function(bool) tap;
  @override
  Widget build(BuildContext context) => ChoiceChip(
        key: ValueKey('aksesori-${a.id}'),
        avatar: open ? Container(width: 16, height: 16, decoration: BoxDecoration(shape: BoxShape.circle, color: a.colors.first)) : const Icon(Icons.lock_rounded, size: 16, color: AppColors.ink2),
        label: Text(open ? a.name : '${a.name} · Level ${a.level}'),
        selected: on,
        onSelected: open ? tap : null,
        showCheckmark: false,
        labelStyle: TextStyle(fontFamily: 'Nunito', fontSize: 14, fontWeight: FontWeight.w700, color: on ? Colors.white : open ? AppColors.ink : AppColors.ink2),
        selectedColor: AppColors.ink,
        backgroundColor: AppColors.card2,
        disabledColor: AppColors.card2,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      );
}

Future<void> _pickPhoto(BuildContext context, VoidCallback done) async {
  final ok = await FotoLatar.pick();
  if (ok == true) done();
  if (ok == null && context.mounted) toast(context, tr('Foto ini tidak bisa dibuka. Coba foto lain.', 'This photo could not be opened. Try another one.'));
}

/// Petak pertama di pilihan latar: foto dari galeri.
class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.selected, required this.done});
  final bool selected;
  final VoidCallback done;
  @override
  Widget build(BuildContext context) {
    final p = Backdrop.photo;
    return Semantics(
      button: true,
      selected: selected,
      label: p == null ? tr('Pilih foto untuk latar', 'Choose a photo backdrop') : tr('Latar Fotoku', 'My photo backdrop'),
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('latar-foto'),
        onTap: p != null ? done : () => _pickPhoto(context, done),
        child: SizedBox(
          width: 72,
          child: Column(children: [
            SizedBox(
              height: 52,
              width: 72,
              child: p != null
                  ? BackdropBox(p, radius: 16, small: true, border: selected ? Border.all(width: 3, color: AppColors.ink) : null, child: const SizedBox.expand())
                  : DecoratedBox(decoration: BoxDecoration(color: AppColors.card2, borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.add_photo_alternate_rounded, color: AppColors.ink2)),
            ),
            const SizedBox(height: 3),
            Text(tr('Fotoku', 'My photo'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.ink2)),
          ]),
        ),
      ),
    );
  }
}
