import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'diary_theme_tokens.dart';

export 'diary_theme_tokens.dart';

const String _kThemeModePrefKey = 'app_theme_mode';

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    Future.microtask(_loadSaved);
    return ThemeMode.system;
  }

  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_kThemeModePrefKey);
    final mode = switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    if (state != mode) {
      state = mode;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await prefs.setString(_kThemeModePrefKey, value);
  }

  /// Циклическое переключение: System -> Dark -> Light -> System
  Future<void> cycleThemeMode() async {
    final next = switch (state) {
      ThemeMode.system => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.light,
      ThemeMode.light => ThemeMode.system,
    };
    await setThemeMode(next);
  }
}

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color scaffoldBg;
  final Color cardSurface;
  final Color cardBorder;
  final Color cardShadow;
  final Color textPrimary;
  final Color textSecondary;
  final Color accentCoral;
  final Color accentSky;
  final Color offlineBg;
  final Color offlineAccent;
  final Color moodBg;
  final Color moodText;
  final Color tagBg;
  final Color tagText;
  final Color questionBg;
  final Color questionBorder;
  final Color questionText;
  final Color questionIcon;
  final Color inputFill;
  final Color navBg;
  final Color danger;
  final Color warningBg;
  final Color warningBorder;
  final Color warningText;
  final Color spoilerBg;
  final Color spoilerDots;

  const AppPalette({
    required this.scaffoldBg,
    required this.cardSurface,
    required this.cardBorder,
    required this.cardShadow,
    required this.textPrimary,
    required this.textSecondary,
    required this.accentCoral,
    required this.accentSky,
    required this.offlineBg,
    required this.offlineAccent,
    required this.moodBg,
    required this.moodText,
    required this.tagBg,
    required this.tagText,
    required this.questionBg,
    required this.questionBorder,
    required this.questionText,
    required this.questionIcon,
    required this.inputFill,
    required this.navBg,
    required this.danger,
    required this.warningBg,
    required this.warningBorder,
    required this.warningText,
    required this.spoilerBg,
    required this.spoilerDots,
  });

  static const light = AppPalette(
    scaffoldBg: Color(0xFFFDF8F0),
    cardSurface: Color(0xFFFFFCF5),
    cardBorder: Color.fromRGBO(30, 41, 59, 0.10),
    cardShadow: Color.fromRGBO(30, 41, 59, 0.06),
    textPrimary: Color(0xFF1E293B),
    textSecondary: Color(0xFF64748B),
    accentCoral: Color(0xFFF07452),
    accentSky: Color(0xFF38BDF8),
    offlineBg: Color(0xFFEDF5EF),
    offlineAccent: Color(0xFF2E8B57),
    moodBg: Color.fromRGBO(240, 116, 82, 0.14),
    moodText: Color(0xFFC2410C),
    tagBg: Color.fromRGBO(30, 41, 59, 0.05),
    tagText: Color(0xFF475569),
    questionBg: Color.fromRGBO(254, 215, 170, 0.45),
    questionBorder: Color.fromRGBO(30, 41, 59, 0.10),
    questionText: Color(0xFF1E293B),
    questionIcon: Color(0xFFC2410C),
    inputFill: Color.fromRGBO(30, 41, 59, 0.05),
    navBg: Color.fromRGBO(255, 252, 245, 0.78),
    danger: Color(0xFFE11D48),
    warningBg: Color(0xFFFEF3C7),
    warningBorder: Color(0xFFF59E0B),
    warningText: Color(0xFF92400E),
    spoilerBg: Color(0xFFE2E8F0),
    spoilerDots: Color(0xFF64748B),
  );

  static const dark = AppPalette(
    scaffoldBg: Color(0xFF080A0F),
    cardSurface: Color(0xFF141924),
    cardBorder: Color.fromRGBO(255, 255, 255, 0.12),
    cardShadow: Color(0x33000000),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFF94A3B8),
    accentCoral: Color(0xFFFF7849),
    accentSky: Color(0xFF38BDF8),
    offlineBg: Color(0xFF122620),
    offlineAccent: Color(0xFF34D399),
    moodBg: Color.fromRGBO(255, 120, 73, 0.16),
    moodText: Color(0xFFFCA5A5),
    tagBg: Color.fromRGBO(255, 255, 255, 0.06),
    tagText: Color(0xFFCBD5E1),
    questionBg: Color.fromRGBO(168, 85, 247, 0.14),
    questionBorder: Color.fromRGBO(255, 255, 255, 0.12),
    questionText: Color(0xFFF8FAFC),
    questionIcon: Color(0xFFC084FC),
    inputFill: Color.fromRGBO(255, 255, 255, 0.06),
    navBg: Color.fromRGBO(20, 25, 36, 0.68),
    danger: Color(0xFFFB7185),
    warningBg: Color(0xFF2E2412),
    warningBorder: Color(0xFFB45309),
    warningText: Color(0xFFFDE68A),
    spoilerBg: Color(0xFF263042),
    spoilerDots: Color(0xFF94A3B8),
  );

  List<BoxShadow> get softShadow => [
        BoxShadow(
          color: cardShadow,
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ];

  @override
  AppPalette copyWith({Color? scaffoldBg}) => this;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      scaffoldBg: Color.lerp(scaffoldBg, other.scaffoldBg, t)!,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      cardShadow: Color.lerp(cardShadow, other.cardShadow, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      accentCoral: Color.lerp(accentCoral, other.accentCoral, t)!,
      accentSky: Color.lerp(accentSky, other.accentSky, t)!,
      offlineBg: Color.lerp(offlineBg, other.offlineBg, t)!,
      offlineAccent: Color.lerp(offlineAccent, other.offlineAccent, t)!,
      moodBg: Color.lerp(moodBg, other.moodBg, t)!,
      moodText: Color.lerp(moodText, other.moodText, t)!,
      tagBg: Color.lerp(tagBg, other.tagBg, t)!,
      tagText: Color.lerp(tagText, other.tagText, t)!,
      questionBg: Color.lerp(questionBg, other.questionBg, t)!,
      questionBorder: Color.lerp(questionBorder, other.questionBorder, t)!,
      questionText: Color.lerp(questionText, other.questionText, t)!,
      questionIcon: Color.lerp(questionIcon, other.questionIcon, t)!,
      inputFill: Color.lerp(inputFill, other.inputFill, t)!,
      navBg: Color.lerp(navBg, other.navBg, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      warningBg: Color.lerp(warningBg, other.warningBg, t)!,
      warningBorder: Color.lerp(warningBorder, other.warningBorder, t)!,
      warningText: Color.lerp(warningText, other.warningText, t)!,
      spoilerBg: Color.lerp(spoilerBg, other.spoilerBg, t)!,
      spoilerDots: Color.lerp(spoilerDots, other.spoilerDots, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

class AppTheme {
  static ThemeData get light => _build(Brightness.light, AppPalette.light);
  static ThemeData get dark => _build(Brightness.dark, AppPalette.dark);

  static ThemeData _build(Brightness brightness, AppPalette p) {
    final isLight = brightness == Brightness.light;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: p.accentCoral,
      onPrimary: Colors.white,
      secondary: p.accentSky,
      onSecondary: Colors.white,
      error: p.danger,
      onError: Colors.white,
      surface: p.cardSurface,
      onSurface: p.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.scaffoldBg,
      appBarTheme: AppBarTheme(
        backgroundColor: p.scaffoldBg,
        foregroundColor: p.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dividerColor: p.cardBorder,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isLight ? p.textPrimary : p.cardSurface,
        contentTextStyle: TextStyle(
          color: isLight ? Colors.white : p.textPrimary,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      extensions: [
        p,
        isLight ? DiaryTokens.light : DiaryTokens.dark,
      ],
    );
  }
}
