import 'package:flutter/material.dart';
import 'lang.dart';

/// Warna diambil dari BOTJAH-nya: layar hitam, mata kuning, hidung pink.
class AppColors {
  static const bg = Color(0xFFF2F3FA);
  static const card = Color(0xFFFFFFFF);
  static const card2 = Color(0xFFE9EBF6);

  static const ink = Color(0xFF231C42);
  static const ink2 = Color(0xFF565075);
  static const ink3 = Color(0xFF6F6A8C);
  static const line = Color(0xFFDFE1EF);

  static const sun = Color(0xFFFFD42E); // tombol utama, teks di atasnya selalu ink
  static const sunBg = Color(0xFFFFF4C9);

  static const accent = Color(0xFF4A3DB8);
  static const accentBg = Color(0xFFE7E4FB);

  static const pink = Color(0xFFC42560);
  static const pinkBg = Color(0xFFFFE4EC);

  static const teal = Color(0xFF0B7A75);
  static const tealBg = Color(0xFFD8F3EF);

  static const amber = Color(0xFF8A5200);
  static const amberBg = Color(0xFFFFEBCF);

  static const ok = Color(0xFF15784A);
  static const okBg = Color(0xFFDBF4E6);
}

enum Motif { polos, hati, bintang, salju, gelembung }

/// Latar panggung BOTJAH. Terbuka seiring level.
class Backdrop {
  final String _name;
  final String? _english;
  String get name => tr(_name, _english ?? _en[id] ?? _name);
  static const _en = {'langit': 'Sky', 'daun': 'Leaf', 'laut': 'Sea', 'senja': 'Sunset', 'malam': 'Night'};
  final int level;
  final Color top, bottom, floor;
  final bool dark;
  final Motif motif;
  final ImageProvider? image;

  /// Tepi lembut untuk tulisan di atas foto yang ramai.
  List<Shadow>? get glow => image == null ? null : [for (final r in const [3.0, 8.0, 14.0]) Shadow(color: dark ? Colors.black : Colors.white, blurRadius: r)];
  final String? _id;
  const Backdrop(this._name, this.level, this.top, this.bottom, this.floor, {this.dark = false, this.motif = Motif.polos, this.image, String? id, String? english})
      : _id = id,
        _english = english;
  String get id => _id ?? _name.toLowerCase();

  /// Bawaan ditambah yang diunduh (services/updates.dart), urut level.
  static List<Backdrop> get all => _all;
  static List<Backdrop> _all = builtIn;
  static set extra(List<Backdrop> l) {
    final seen = {for (final b in builtIn) b.id};
    _all = [...builtIn, for (final b in l) if (seen.add(b.id)) b]..sort((a, b) => a.level - b.level);
  }

  /// Foto pengguna sendiri (services/foto_latar.dart), null bila belum ada.
  static Backdrop? photo;
  static const photoId = 'foto';

  /// Latar yang sudah tidak ada kembali ke yang pertama.
  static Backdrop of(String id) => (id == photoId ? photo : null) ?? _all.where((b) => b.id == id).firstOrNull ?? builtIn.first;

  static const builtIn = [
    Backdrop('Langit', 1, Color(0xFFBFD9FF), Color(0xFFE9F1FF), Color(0xFF9DBDEB)),
    Backdrop('Lemon', 2, Color(0xFFFFE06B), Color(0xFFFFF4C4), Color(0xFFEBC23F)),
    Backdrop('Daun', 3, Color(0xFFA9E0B4), Color(0xFFE2F6E3), Color(0xFF7FC48E)),
    Backdrop('Sakura', 4, Color(0xFFFFBFD2), Color(0xFFFFEAF0), Color(0xFFF097B3)),
    Backdrop('Laut', 5, Color(0xFF7FD6DB), Color(0xFFDCF6F5), Color(0xFF4FB5BC)),
    Backdrop('Senja', 6, Color(0xFFFF9E7A), Color(0xFFFFDDB5), Color(0xFFDD7853)),
    Backdrop('Malam', 7, Color(0xFF231C52), Color(0xFF5A4FA8), Color(0xFF1B153F), dark: true),
    Backdrop('Aurora', 9, Color(0xFF123A4D), Color(0xFF3FA58B), Color(0xFF0D2B3A), dark: true),
  ];
}

class AppTheme {
  static ThemeData get theme {
    const f = 'Nunito';
    const input = OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)), borderSide: BorderSide(color: AppColors.line, width: 1.5));
    const button = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
      shape: const WidgetStatePropertyAll(StadiumBorder()),
      textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: f, fontSize: 15, fontWeight: FontWeight.w900)),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 20, vertical: 12)),
    );
    return ThemeData(
      fontFamily: f,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: const ColorScheme.light(
        surface: AppColors.card,
        primary: AppColors.accent,
        secondary: AppColors.teal,
        tertiary: AppColors.pink,
        error: AppColors.pink,
        onSurface: AppColors.ink,
      ),
      textTheme: const TextTheme(bodyMedium: TextStyle(color: AppColors.ink, fontSize: 15, height: 1.4, fontWeight: FontWeight.w500)),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(fontFamily: f, color: AppColors.ink, fontSize: 22, fontWeight: FontWeight.w900),
        iconTheme: IconThemeData(color: AppColors.ink),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: button.copyWith(
          backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? AppColors.card2 : AppColors.sun),
          foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? AppColors.ink3 : AppColors.ink),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: button.copyWith(foregroundColor: const WidgetStatePropertyAll(AppColors.ink), side: const WidgetStatePropertyAll(BorderSide(color: AppColors.line, width: 1.5))),
      ),
      textButtonTheme: TextButtonThemeData(
        style: button.copyWith(foregroundColor: const WidgetStatePropertyAll(AppColors.accent), padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12))),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: AppColors.card,
        border: input,
        enabledBorder: input,
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)), borderSide: BorderSide(color: AppColors.accent, width: 2)),
        hintStyle: TextStyle(color: AppColors.ink3, fontWeight: FontWeight.w500),
        labelStyle: TextStyle(color: AppColors.ink2),
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.accent : const Color(0xFFB9BACF)),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(26))),
        titleTextStyle: TextStyle(fontFamily: f, color: AppColors.ink, fontSize: 19, fontWeight: FontWeight.w900),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        constraints: BoxConstraints(maxWidth: 480),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.ink,
        contentTextStyle: const TextStyle(fontFamily: f, color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        behavior: SnackBarBehavior.floating,
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.sun,
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(TextStyle(fontFamily: f, fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.ink)),
        iconTheme: WidgetStatePropertyAll(IconThemeData(color: AppColors.ink, size: 24)),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.line, space: 1, thickness: 1),
    );
  }
}
