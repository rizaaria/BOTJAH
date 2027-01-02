import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../lang.dart';
import '../theme.dart';
import '../widgets/ui.dart';

void showPrivacy(BuildContext context) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()));

/// Kebijakan privasi, bisa dibaca tanpa internet. Isinya salinan PRIVASI.md (dijaga test/privasi_test.dart).
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});
  static const asset = 'assets/teks/PRIVASI.md';

  /// Bagian bahasa yang dipakai, sebagai (jenis, isi). Jenis: '#' judul bagian, '-' butir, '|' baris tabel, '' paragraf.
  static List<(String, String)> parse(String all, bool en) {
    final parts = all.replaceAll('\r', '').split('\n---\n');
    final out = <(String, String)>[];
    for (final raw in parts[en && parts.length > 1 ? 1 : 0].split('\n')) {
      final l = raw.replaceAll(RegExp(r'\[English below\]\([^)]*\)\.?'), '').replaceAllMapped(RegExp(r'\[([^\]]+)\]\(([^)]+)\)'), (m) => '${m[1]} (${m[2]!.replaceFirst('https://', '')})').trim();
      if (l.isEmpty || l.startsWith('# ') || RegExp(r'^\|[-| ]+\|$').hasMatch(l) || l.startsWith('| Data |')) continue;
      if (l.startsWith('## ')) {
        out.add(('#', l.substring(3)));
      } else if (l.startsWith('- ')) {
        out.add(('-', l.substring(2)));
      } else if (l.startsWith('|')) {
        final c = l.split('|').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
        out.add(('|', '**${c.first}:** ${c.skip(1).join(' ')}'));
      } else {
        out.add(('', l));
      }
    }
    return out;
  }

  static TextSpan _bold(String s) => TextSpan(children: [
        for (final (i, x) in s.split('**').indexed) TextSpan(text: x, style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w900, color: AppColors.ink) : null),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Kebijakan privasi', 'Privacy policy'))),
        body: FutureBuilder(
          future: rootBundle.loadString(asset),
          builder: (_, s) => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
            for (final (k, t) in parse(s.data ?? '', Lang.en))
              if (k == '#')
                Heading(t)
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (k.isNotEmpty) const Padding(padding: EdgeInsets.only(top: 8, right: 10), child: CircleAvatar(radius: 3, backgroundColor: AppColors.accent)),
                    Expanded(child: Text.rich(_bold(t), style: const TextStyle(fontSize: 15, height: 1.45, color: AppColors.ink2))),
                  ]),
                ),
          ]),
        ),
      );
}
