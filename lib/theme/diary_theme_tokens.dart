import 'package:flutter/material.dart';

@immutable
class DiaryTokens extends ThemeExtension<DiaryTokens> {
  final Color bgPrimary;
  final Color bgGlowTop;
  final Color bgGlowBottom;
  final Color surfaceGlass;
  final Color surfaceSubtle;
  final Color borderSubtle;
  final Color textPrimary;
  final Color textSecondary;
  final Color accentCoralStart;
  final Color accentCoralEnd;
  final Color moodChipBg;
  final Color moodChipText;
  final Color aiBlockQuestionBg;
  final Color aiBlockAnswerBg;
  final Color statusError;
  final bool isDark;

  const DiaryTokens({
    required this.bgPrimary,
    required this.bgGlowTop,
    required this.bgGlowBottom,
    required this.surfaceGlass,
    required this.surfaceSubtle,
    required this.borderSubtle,
    required this.textPrimary,
    required this.textSecondary,
    required this.accentCoralStart,
    required this.accentCoralEnd,
    required this.moodChipBg,
    required this.moodChipText,
    required this.aiBlockQuestionBg,
    required this.aiBlockAnswerBg,
    required this.statusError,
    required this.isDark,
  });

  static const dark = DiaryTokens(
    bgPrimary: Color(0xFF080A0F),
    bgGlowTop: Color.fromRGBO(56, 189, 248, 0.16),
    bgGlowBottom: Color.fromRGBO(168, 85, 247, 0.14),
    surfaceGlass: Color.fromRGBO(20, 25, 36, 0.68),
    surfaceSubtle: Color.fromRGBO(255, 255, 255, 0.06),
    borderSubtle: Color.fromRGBO(255, 255, 255, 0.14),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFF94A3B8),
    accentCoralStart: Color(0xFFFF7849),
    accentCoralEnd: Color(0xFFF43F5E),
    moodChipBg: Color.fromRGBO(255, 120, 73, 0.16),
    moodChipText: Color(0xFFFCA5A5),
    aiBlockQuestionBg: Color.fromRGBO(168, 85, 247, 0.14),
    aiBlockAnswerBg: Color.fromRGBO(255, 120, 73, 0.12),
    statusError: Color(0xFFFB7185),
    isDark: true,
  );

  static const light = DiaryTokens(
    bgPrimary: Color(0xFFFDF8F0),
    bgGlowTop: Color.fromRGBO(125, 211, 252, 0.22),
    bgGlowBottom: Color.fromRGBO(253, 224, 71, 0.20),
    surfaceGlass: Color.fromRGBO(255, 252, 245, 0.78),
    surfaceSubtle: Color.fromRGBO(30, 41, 59, 0.05),
    borderSubtle: Color.fromRGBO(30, 41, 59, 0.10),
    textPrimary: Color(0xFF1E293B),
    textSecondary: Color(0xFF64748B),
    accentCoralStart: Color(0xFFF07452),
    accentCoralEnd: Color(0xFFE05A3A),
    moodChipBg: Color.fromRGBO(240, 116, 82, 0.14),
    moodChipText: Color(0xFFC2410C),
    aiBlockQuestionBg: Color.fromRGBO(254, 215, 170, 0.45),
    aiBlockAnswerBg: Color.fromRGBO(254, 240, 138, 0.40),
    statusError: Color(0xFFE11D48),
    isDark: false,
  );

  LinearGradient get coralGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [accentCoralStart, accentCoralEnd],
      );

  List<BoxShadow> get glassShadow => isDark
      ? const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.32),
            blurRadius: 18,
            blurStyle: BlurStyle.outer,
          ),
        ]
      : const [
          BoxShadow(
            color: Color.fromRGBO(30, 41, 59, 0.09),
            blurRadius: 16,
            blurStyle: BlurStyle.outer,
          ),
        ];

  @override
  DiaryTokens copyWith({
    Color? bgPrimary,
    Color? bgGlowTop,
    Color? bgGlowBottom,
    Color? surfaceGlass,
    Color? surfaceSubtle,
    Color? borderSubtle,
    Color? textPrimary,
    Color? textSecondary,
    Color? accentCoralStart,
    Color? accentCoralEnd,
    Color? moodChipBg,
    Color? moodChipText,
    Color? aiBlockQuestionBg,
    Color? aiBlockAnswerBg,
    Color? statusError,
    bool? isDark,
  }) {
    return DiaryTokens(
      bgPrimary: bgPrimary ?? this.bgPrimary,
      bgGlowTop: bgGlowTop ?? this.bgGlowTop,
      bgGlowBottom: bgGlowBottom ?? this.bgGlowBottom,
      surfaceGlass: surfaceGlass ?? this.surfaceGlass,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      accentCoralStart: accentCoralStart ?? this.accentCoralStart,
      accentCoralEnd: accentCoralEnd ?? this.accentCoralEnd,
      moodChipBg: moodChipBg ?? this.moodChipBg,
      moodChipText: moodChipText ?? this.moodChipText,
      aiBlockQuestionBg: aiBlockQuestionBg ?? this.aiBlockQuestionBg,
      aiBlockAnswerBg: aiBlockAnswerBg ?? this.aiBlockAnswerBg,
      statusError: statusError ?? this.statusError,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  DiaryTokens lerp(ThemeExtension<DiaryTokens>? other, double t) {
    if (other is! DiaryTokens) return this;
    return DiaryTokens(
      bgPrimary: Color.lerp(bgPrimary, other.bgPrimary, t)!,
      bgGlowTop: Color.lerp(bgGlowTop, other.bgGlowTop, t)!,
      bgGlowBottom: Color.lerp(bgGlowBottom, other.bgGlowBottom, t)!,
      surfaceGlass: Color.lerp(surfaceGlass, other.surfaceGlass, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      accentCoralStart: Color.lerp(accentCoralStart, other.accentCoralStart, t)!,
      accentCoralEnd: Color.lerp(accentCoralEnd, other.accentCoralEnd, t)!,
      moodChipBg: Color.lerp(moodChipBg, other.moodChipBg, t)!,
      moodChipText: Color.lerp(moodChipText, other.moodChipText, t)!,
      aiBlockQuestionBg:
          Color.lerp(aiBlockQuestionBg, other.aiBlockQuestionBg, t)!,
      aiBlockAnswerBg: Color.lerp(aiBlockAnswerBg, other.aiBlockAnswerBg, t)!,
      statusError: Color.lerp(statusError, other.statusError, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension DiaryTokensContext on BuildContext {
  DiaryTokens get tokens =>
      Theme.of(this).extension<DiaryTokens>() ?? DiaryTokens.light;
}
