import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

/// Фирменная капсула быстрого голосового ввода (Voice Pill).
class VoicePill extends ConsumerWidget {
  final VoidCallback onTap;

  const VoicePill({super.key, required this.onTap});

  static const List<double> _barHeights = [
    5, 12, 20, 13, 26, 15, 22, 11, 16, 6,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final s = ref.s;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(32),
          child: Ink(
            padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
            decoration: BoxDecoration(
              color: p.cardSurface,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: p.cardBorder),
              boxShadow: p.softShadow,
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: p.accentCoral,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: p.accentCoral.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.mic_none_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: _barHeights.map((h) {
                    return Container(
                      width: 3.5,
                      height: h,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: p.accentSky.withValues(alpha: h > 16 ? 0.9 : 0.55),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      s.voiceHint,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: p.textSecondary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
