/// Pesan untuk layar alat. Font alat hanya punya huruf dasar, dan satu kiriman muat kira-kira 150 huruf.
const lcdPart = 150, lcdMax = 600;

const _same = {'’': "'", '‘': "'", '“': '"', '”': '"', '–': '-', '—': '-', '…': '...', '•': '-', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'í': 'i', 'ï': 'i', 'ó': 'o', 'ö': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n', 'ç': 'c'};

/// Huruf di luar font diganti padanannya atau dibuang. Hanya emoji: kosong, alat menulis "(emoji)".
String lcdText(String s) => s.split('').map((c) => _same[c] ?? c).join().replaceAll(RegExp(r'[^\x20-\x7E]+'), ' ').replaceAll(RegExp(r' +'), ' ').trim();

/// Dipotong di antara kata. long: firmware 4.9 ke atas bisa menyambung potongannya.
List<String> lcdParts(String message, {required bool long, required String more}) {
  var t = lcdText(message);
  final max = long ? lcdMax : lcdPart, end = long ? '... $more' : '...';
  if (t.length > max) t = '${_cut(t, max - end.length)}$end';
  final parts = <String>[];
  while (t.length > lcdPart) {
    final p = _cut(t, lcdPart);
    parts.add(p);
    t = t.substring(p.length).trimLeft();
  }
  return [...parts, t];
}

String _cut(String t, int n) {
  if (t.length <= n) return t;
  final i = t.lastIndexOf(' ', n);
  return t.substring(0, i > n ~/ 2 ? i : n);
}

/// Halaman di layar BOTJAH virtual: dua baris.
List<String> lcdPages(String t, [int n = 30]) {
  final pages = <String>[];
  while (t.length > n) {
    final p = _cut(t, n);
    pages.add(p);
    t = t.substring(p.length).trimLeft();
  }
  return [...pages, if (t.isNotEmpty || pages.isEmpty) t];
}
