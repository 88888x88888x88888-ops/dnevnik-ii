import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/diary_theme_tokens.dart';

/// Переиспользуемый контейнер матового стекла (Glassmorphism).
class GlassContainer extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final Color? color;
  final Color? borderColor;
  final Gradient? gradient;
  final List<BoxShadow>? boxShadow;

  const GlassContainer({
    super.key,
    required this.child,
    this.borderRadius = 20,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.color,
    this.borderColor,
    this.gradient,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(borderRadius);

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: boxShadow ?? t.glassShadow,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            width: width,
            height: height,
            padding: padding,
            decoration: BoxDecoration(
              color: gradient == null ? (color ?? t.surfaceGlass) : null,
              gradient: gradient,
              borderRadius: radius,
              border: Border.all(
                width: 1,
                color: borderColor ?? t.borderSubtle,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Фоновый слой с `bgPrimary` и заметными мягкими радиальными свечениями.
class AmbientBackgroundGlow extends StatelessWidget {
  const AmbientBackgroundGlow({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(color: t.bgPrimary),
        child: Stack(
          children: [
            // Верхнее-левое свечение (Cyan #38BDF8 opacity 0.25, плавный большой радиус)
            Positioned(
              top: -40,
              left: -170,
              child: Container(
                width: 560,
                height: 560,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      t.isDark
                          ? const Color.fromRGBO(56, 189, 248, 0.25)
                          : const Color.fromRGBO(240, 116, 82, 0.16),
                      t.bgGlowTop.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            // Верхнее-правое свечение
            Positioned(
              top: -120,
              right: -120,
              child: Container(
                width: 440,
                height: 440,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      t.isDark
                          ? const Color.fromRGBO(59, 130, 246, 0.18)
                          : const Color.fromRGBO(253, 224, 71, 0.28),
                      t.bgGlowBottom.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            // Нижнее-правое свечение (Violet #A855F7 opacity 0.25, плавный большой радиус)
            Positioned(
              bottom: -150,
              right: -160,
              child: Container(
                width: 600,
                height: 600,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      t.isDark
                          ? const Color.fromRGBO(168, 85, 247, 0.25)
                          : const Color.fromRGBO(253, 224, 71, 0.24),
                      t.bgGlowBottom.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            // Нижнее-левое мягкое голубое свечение в Light Theme
            if (!t.isDark)
              Positioned(
                bottom: 20,
                left: -100,
                child: Container(
                  width: 320,
                  height: 320,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        t.bgGlowTop,
                        t.bgGlowTop.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Интерактивная обёртка с плавной анимацией нажатия `scale: 0.97` (120ms).
class PressableScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final HitTestBehavior behavior;

  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.behavior = HitTestBehavior.opaque,
  });

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: widget.behavior,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
