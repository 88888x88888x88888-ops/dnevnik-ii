import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_strings.dart';
import '../theme/diary_theme_tokens.dart';
import 'glass_container.dart';

/// Панель быстрого ввода: 4 компактные кнопки внутри одной стеклянной капсулы.
class QuickCaptureRow extends ConsumerWidget {
  final VoidCallback onDictate;
  final VoidCallback onPhoto;
  final VoidCallback onCamera;
  final VoidCallback onText;

  const QuickCaptureRow({
    super.key,
    required this.onDictate,
    required this.onPhoto,
    required this.onCamera,
    required this.onText,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final s = ref.s;

    return GlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(6),
      child: Row(
        children: [
          Expanded(
            child: PressableScale(
              onTap: onDictate,
              child: Container(
                height: 60,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                decoration: BoxDecoration(
                  gradient: t.isDark
                      ? LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            t.accentCoralStart.withValues(alpha: 0.22),
                            t.surfaceSubtle,
                          ],
                        )
                      : t.coralGradient,
                  borderRadius: BorderRadius.circular(14),
                  border: t.isDark
                      ? Border.all(
                          color: t.accentCoralStart.withValues(alpha: 0.40),
                        )
                      : null,
                  boxShadow: t.isDark
                      ? null
                      : [
                          BoxShadow(
                            color: t.accentCoralStart.withValues(alpha: 0.30),
                            blurRadius: 12,
                            blurStyle: BlurStyle.outer,
                          ),
                        ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.mic_rounded,
                      color: t.isDark ? t.accentCoralStart : Colors.white,
                      size: 24,
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        s.quickDictate,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: t.isDark ? t.textPrimary : Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _neutralAction(
              t,
              icon: Icons.image_outlined,
              label: s.quickPhoto,
              onTap: onPhoto,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _neutralAction(
              t,
              icon: Icons.photo_camera_outlined,
              label: s.quickCamera,
              onTap: onCamera,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _neutralAction(
              t,
              icon: Icons.keyboard_outlined,
              label: s.quickText,
              onTap: onText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _neutralAction(
    DiaryTokens t, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final iconColor = t.isDark
        ? Color.lerp(t.textSecondary, t.textPrimary, 0.35)!
        : t.textPrimary;

    return PressableScale(
      onTap: onTap,
      child: Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: t.surfaceSubtle,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.borderSubtle),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: iconColor, size: 24),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
