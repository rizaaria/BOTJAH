import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';
import '../lang.dart';

/// Suit: 0 batu, 1 gunting, 2 kertas. Keadaannya disimpan di SocialMsg.text sebagai "pilihanku,pilihannya".
class Suit {
  const Suit(this.mine, this.theirs);
  final int? mine, theirs;
  static List<String> get names => [tr('Batu', 'Rock'), tr('Gunting', 'Scissors'), tr('Kertas', 'Paper')];

  static Suit parse(String s) {
    final p = s.split(',');
    int? at(int i) => i < p.length ? _hand(int.tryParse(p[i])) : null;
    return Suit(at(0), at(1));
  }

  static int? _hand(Object? v) => v is int && v >= 0 && v < 3 ? v : null;
  static int? hand(Object? v) => _hand(v);

  String get text => '${mine ?? ''},${theirs ?? ''}';
  bool get done => mine != null && theirs != null;

  /// 1 menang, 0 seri, -1 kalah.
  int get result => mine == theirs ? 0 : (theirs! - mine!) % 3 == 1 ? 1 : -1;
}

/// Coretan pada bidang 256 x 256. Per garis: warna, jumlah titik, lalu x dan y tiap titik.
class Coretan {
  Coretan([List<(int, List<(int, int)>)>? lines]) : lines = lines ?? [];
  final List<(int, List<(int, int)>)> lines;
  static const maxPoints = 1200, maxLines = 300;
  static const colors = [Color(0xFF2B2350), Color(0xFFE5484D), Color(0xFFF2A93B), Color(0xFF2FA36B), Color(0xFF3D7BE0), Color(0xFF9A6A43)];

  int get points => lines.fold(0, (n, l) => n + l.$2.length);
  bool get full => points >= maxPoints || lines.length >= maxLines;

  void start(int color, int x, int y) {
    if (!full) lines.add((color, [(x.clamp(0, 255), y.clamp(0, 255))]));
  }

  /// Titik yang terlalu rapat dilewati supaya kirimannya kecil.
  void move(int x, int y) {
    if (lines.isEmpty || full) return;
    var (color, l) = lines.last;
    final p = (x.clamp(0, 255), y.clamp(0, 255)), q = l.last;
    if ((p.$1 - q.$1).abs() + (p.$2 - q.$2).abs() < 4) return;
    if (l.length == 255) lines.add((color, l = [q]));
    l.add(p);
  }

  String encode() {
    final b = BytesBuilder();
    for (final (c, l) in lines) {
      b.add([c, l.length, for (final (x, y) in l) ...[x, y]]);
    }
    return base64.encode(b.toBytes());
  }

  /// null bila isinya rusak atau melebihi batas (kiriman orang lain).
  static Coretan? parse(Object? s) {
    if (s is! String || s.isEmpty || s.length > 5000) return null;
    final List<int> b;
    try {
      b = base64.decode(s);
    } on FormatException {
      return null;
    }
    final out = Coretan();
    for (var i = 0; i < b.length;) {
      if (i + 1 >= b.length) return null;
      final c = b[i], n = b[i + 1];
      if (c >= colors.length || n == 0 || i + 2 + n * 2 > b.length) return null;
      out.lines.add((c, [for (var k = 0; k < n; k++) (b[i + 2 + k * 2], b[i + 3 + k * 2])]));
      i += 2 + n * 2;
    }
    return out.points > maxPoints + 255 || out.lines.length > maxLines + 8 ? null : out;
  }
}

/// Tebak gambar. Keadaannya di SocialMsg.text: "kata;tebakan.tebakan;coretan". Coretan kosong: gambar lama yang sudah dibuang.
class TebakGambar {
  const TebakGambar(this.word, this.guesses, this.drawing);
  final int word;
  final List<int> guesses;
  final String drawing;
  static const chances = 2;

  static TebakGambar parse(String s) {
    final p = s.split(';');
    return TebakGambar(int.tryParse(p.first) ?? 0, p.length > 1 ? p[1].split('.').map(int.tryParse).whereType<int>().toList() : const [], p.length > 2 ? p[2] : '');
  }

  String get text => '$word;${guesses.join('.')};$drawing';
  bool get solved => guesses.contains(word);
  bool get done => solved || guesses.length >= chances;
  TebakGambar guess(int w) => TebakGambar(word, [...guesses, w], drawing);
  TebakGambar get withoutDrawing => TebakGambar(word, guesses, '');

  /// Enam pilihan. Selalu sama untuk satu gambar, karena diacak dari nomor pesannya.
  List<int> options(String id) {
    final r = Random(id.codeUnits.fold<int>(7, (h, c) => (h * 31 + c) & 0x3FFFFFFF)), o = {word};
    while (o.length < 6) {
      o.add(r.nextInt(words.length));
    }
    return o.toList()..shuffle(r);
  }

  static String wordOf(int i) => i < 0 || i >= words.length ? '?' : tr(words[i].$1, words[i].$2);

  /// Yang dikirim nomornya: jangan diurutkan ulang, tambah hanya di akhir.
  static const words = [
    ('Rumah', 'House'), ('Matahari', 'Sun'), ('Ikan', 'Fish'), ('Kucing', 'Cat'), ('Pohon', 'Tree'), ('Mobil', 'Car'),
    ('Bunga', 'Flower'), ('Payung', 'Umbrella'), ('Bulan', 'Moon'), ('Bintang', 'Star'), ('Awan', 'Cloud'), ('Hujan', 'Rain'),
    ('Topi', 'Hat'), ('Sepatu', 'Shoe'), ('Kacamata', 'Glasses'), ('Jam', 'Clock'), ('Kunci', 'Key'), ('Gunting', 'Scissors'),
    ('Sepeda', 'Bicycle'), ('Kapal', 'Ship'), ('Pesawat', 'Plane'), ('Balon', 'Balloon'), ('Layangan', 'Kite'), ('Bola', 'Ball'),
    ('Apel', 'Apple'), ('Pisang', 'Banana'), ('Semangka', 'Watermelon'), ('Wortel', 'Carrot'), ('Es krim', 'Ice cream'), ('Kue', 'Cake'),
    ('Telur', 'Egg'), ('Gelas', 'Glass'), ('Sendok', 'Spoon'), ('Kelinci', 'Rabbit'), ('Burung', 'Bird'), ('Kupu-kupu', 'Butterfly'),
    ('Ular', 'Snake'), ('Kura-kura', 'Turtle'), ('Gajah', 'Elephant'), ('Siput', 'Snail'), ('Laba-laba', 'Spider'), ('Gurita', 'Octopus'),
    ('Gunung', 'Mountain'), ('Pantai', 'Beach'), ('Pelangi', 'Rainbow'), ('Api', 'Fire'), ('Lampu', 'Lamp'), ('Buku', 'Book'),
    ('Pensil', 'Pencil'), ('Gitar', 'Guitar'), ('Robot', 'Robot'), ('Hantu', 'Ghost'), ('Mahkota', 'Crown'), ('Hati', 'Heart'),
    ('Tangga', 'Ladder'), ('Kursi', 'Chair'), ('Kaktus', 'Cactus'), ('Jamur', 'Mushroom'), ('Roket', 'Rocket'), ('Kado', 'Gift'),
  ];

  /// Gambar dari teman latihan.
  static (int, Coretan) practice(Random r) {
    List<(int, int)> oval(num x, num y, num a, num b, [double from = 0, double to = 2 * pi]) => [for (var i = 0; i <= 24; i++) ((x + a * cos(from + (to - from) * i / 24)).round(), (y + b * sin(from + (to - from) * i / 24)).round())];
    return switch (r.nextInt(3)) {
      0 => (0, Coretan([(0, const [(70, 120), (70, 205), (186, 205), (186, 120)]), (1, const [(52, 128), (128, 58), (204, 128), (52, 128)]), (5, const [(112, 205), (112, 158), (144, 158), (144, 205)]), (4, const [(154, 140), (172, 140), (172, 158), (154, 158), (154, 140)])])),
      1 => (1, Coretan([(2, oval(128, 128, 44, 44)), for (var i = 0; i < 8; i++) (2, [for (final d in const [60, 88]) ((128 + d * cos(i * pi / 4)).round(), (128 + d * sin(i * pi / 4)).round())])])),
      _ => (2, Coretan([(4, oval(118, 128, 62, 36)), (4, const [(178, 128), (216, 96), (216, 160), (178, 128)]), (0, oval(84, 118, 5, 5)), (4, oval(112, 128, 12, 22, -pi / 2, pi / 2))])),
    };
  }
}
