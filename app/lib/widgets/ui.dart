import 'package:flutter/material.dart';
import '../lang.dart';
import '../models/botjah_device.dart';
import '../theme.dart';
import 'cat_face.dart';

/// Kartu putih polos, satu-satunya wadah di aplikasi.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final VoidCallback? onTap;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color = AppColors.card, this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      );
}

class Heading extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const Heading(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 0, 8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
            Semantics(header: true, child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.ink))),
            if (trailing != null) trailing!,
          ]),
        ),
      );
}

/// Satu baris menu. Dikumpulkan dalam [MenuGroup].
class MenuRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? sub;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color color;
  const MenuRow(this.icon, this.title, {super.key, this.sub, this.onTap, this.trailing, this.color = AppColors.accent});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            child: Row(children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 14),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
                  if (sub != null) Text(sub!, style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
                ]),
              ),
              const SizedBox(width: 8),
              trailing ?? const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
            ]),
          ),
        ),
      );
}

class MenuGroup extends StatelessWidget {
  final List<Widget> rows;
  const MenuGroup(this.rows, {super.key});
  @override
  Widget build(BuildContext context) => Panel(
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, r) in rows.indexed) ...[if (i > 0) const Divider(height: 1, indent: 54, color: AppColors.line), r],
        ]),
      );
}

/// Pilihan berdampingan, misalnya 3D/Muka.
class Segments extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  final bool wide;
  const Segments(this.labels, this.selected, this.onChanged, {super.key, this.wide = false});
  @override
  Widget build(BuildContext context) {
    Widget item(int i) => Semantics(
          button: true,
          selected: i == selected,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              alignment: Alignment.center,
              height: wide ? 44 : 38,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: ShapeDecoration(color: i == selected ? AppColors.ink : Colors.transparent, shape: const StadiumBorder()),
              child: Text(labels[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: wide ? 15 : 13, fontWeight: FontWeight.w900, color: i == selected ? Colors.white : AppColors.ink)),
            ),
          ),
        );
    return Container(
      decoration: const ShapeDecoration(color: AppColors.card, shape: StadiumBorder()),
      padding: const EdgeInsets.all(3),
      child: Row(mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min, children: [for (var i = 0; i < labels.length; i++) wide ? Expanded(child: item(i)) : item(i)]),
    );
  }
}

class Bar extends StatelessWidget {
  final double value;
  final Color color, back;
  final double height;
  const Bar(this.value, {super.key, this.color = AppColors.accent, this.back = AppColors.card2, this.height = 8});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value.clamp(0, 1)),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: height, color: color, backgroundColor: back),
        ),
      );
}

class Pill extends StatelessWidget {
  final IconData? icon;
  final String text;
  final Color color, back;
  const Pill(this.text, {super.key, this.icon, this.color = AppColors.ink, this.back = AppColors.card});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: ShapeDecoration(color: back, shape: const StadiumBorder()),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 16, color: color), const SizedBox(width: 6)],
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color))),
        ]),
      );
}

/// Muka BOTJAH kecil sebagai foto profil. Diam, supaya daftar tetap ringan.
class FaceAvatar extends StatelessWidget {
  final int mood;
  final double size;
  final bool? online;
  const FaceAvatar({super.key, required this.mood, this.size = 48, this.online});
  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: Stack(clipBehavior: Clip.none, children: [
          ClipOval(child: CustomPaint(size: Size.square(size), painter: CatFacePainter(MoodType.values[mood.clamp(0, MoodType.values.length - 1)]))),
          if (online == true)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(width: size * .3, height: size * .3, decoration: BoxDecoration(color: const Color(0xFF2FBF71), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2.5))),
            ),
        ]),
      );
}

void toast(BuildContext context, String text, {IconData? icon}) => toastOn(ScaffoldMessenger.of(context), text, icon: icon);

void toastOn(ScaffoldMessengerState m, String text, {IconData? icon}) => m
  ..clearSnackBars()
  ..showSnackBar(SnackBar(
    duration: const Duration(seconds: 3),
    content: Row(children: [
      if (icon != null) ...[Icon(icon, color: AppColors.sun, size: 20), const SizedBox(width: 10)],
      Expanded(child: Text(text)),
    ]),
  ));

Future<String?> askText(BuildContext context, {required String title, String initial = '', String? hint, String? ok, int max = 60, int lines = 1, String? note}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (note != null) Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(note, style: const TextStyle(color: AppColors.ink2))),
        TextField(controller: c, autofocus: true, maxLength: max, minLines: 1, maxLines: lines, decoration: InputDecoration(hintText: hint), onSubmitted: (v) => Navigator.pop(d, v.trim())),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Batal', 'Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: Text(ok ?? tr('Simpan', 'Save'))),
      ],
    ),
  );
}

Future<bool> confirm(BuildContext context, {required String title, required String body, required String ok}) async =>
    await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Text(body, style: const TextStyle(color: AppColors.ink2)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Batal', 'Cancel'))),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: AppColors.pink, foregroundColor: Colors.white), onPressed: () => Navigator.pop(d, true), child: Text(ok)),
        ],
      ),
    ) ??
    false;

/// Pemilih jam 24 jam berbahasa Indonesia.
Future<TimeOfDay?> pickTime(BuildContext context, TimeOfDay initial, {required String title}) => showTimePicker(
      context: context,
      initialTime: initial,
      helpText: title,
      cancelText: tr('Batal', 'Cancel'),
      confirmText: tr('Simpan', 'Save'),
      hourLabelText: tr('Jam', 'Hour'),
      minuteLabelText: tr('Menit', 'Minute'),
      errorInvalidText: tr('Jam tidak valid', 'Invalid time'),
      builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: child!),
    );

Future<void> pickLanguage(BuildContext context) async {
  final v = await showDialog<String>(
    context: context,
    builder: (d) => SimpleDialog(title: Text(tr('Bahasa', 'Language')), children: [
      for (final e in Lang.names.entries)
        SimpleDialogOption(
          onPressed: () => Navigator.pop(d, e.key),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          child: Row(children: [
            Expanded(child: Text(e.value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            if (e.key == Lang.code) const Icon(Icons.check_rounded, color: AppColors.accent),
          ]),
        ),
    ]),
  );
  if (v != null) await Lang.i.set(v);
}
