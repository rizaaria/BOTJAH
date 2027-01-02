import 'package:flutter/painting.dart';
import '../lang.dart';

/// Aksesori yang juga bisa dicetak: bentuknya dari 3D Design/BOTJAH_Cangkang/gen_aksesori.py.
class Aksesori {
  const Aksesori(this.id, this._name, this._en, this.level, this.colors, {this.perEar = false, this.outfit = false});
  final String id, _name, _en;
  final int level;
  final List<Color> colors;
  final bool perEar; // bentuknya mengikuti jenis telinga
  final bool outfit; // baju, menggantikan ekor
  String get name => tr(_name, _en);
  String mesh(String ears) => perEar ? 'aks_${id}_$ears' : 'aks_$id';

  static const all = [
    Aksesori('pita', 'Pita', 'Bow', 1, [Color(0xFFF04C6A)], perEar: true),
    Aksesori('bunga', 'Bunga', 'Flower', 2, [Color(0xFFBEA0FF), Color(0xFFFFCD50)], perEar: true),
    Aksesori('topi', 'Topi pesta', 'Party hat', 3, [Color(0xFF6C8CFF), Color(0xFFFFD65C)]),
    Aksesori('rok', 'Rok', 'Skirt', 5, [Color(0xFFF47C9B)], outfit: true),
    Aksesori('mahkota', 'Mahkota', 'Crown', 8, [Color(0xFFF7C542)]),
  ];

  /// null bila kosong atau belum dikenal versi ini.
  static Aksesori? of(Object? id) => all.where((a) => a.id == id).firstOrNull;
  static bool isHat(Object? id) => id == '' || of(id)?.outfit == false;
  static bool isOutfit(Object? id) => id == '' || of(id)?.outfit == true;
}
