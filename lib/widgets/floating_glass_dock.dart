import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_strings.dart';
import '../theme/diary_theme_tokens.dart';
import 'glass_container.dart';

/// Плавающая стеклянная нижняя панель с точным концентрическим вырезом под `+`.
class FloatingGlassBottomDock extends ConsumerWidget {
  final int currentIndex;
  final bool hasActiveDateFilter;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onCalendarTap;
  final VoidCallback onAddTap;

  const FloatingGlassBottomDock({
    super.key,
    required this.currentIndex,
    required this.hasActiveDateFilter,
    required this.onSelectTab,
    required this.onCalendarTap,
    required this.onAddTap,
  });

  static const double _dockHeight = 64.0;
  static const double _buttonSize = 52.0; // радиус 26
  static const double _buttonTop = 0.0; // центр кнопки на y = 26, верх дока на y = 24

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final s = ref.s;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: SizedBox(
          height: _dockHeight + 24,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              // Стеклянная панель с концентрическим круговым вырезом
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: _dockHeight,
                child: CustomPaint(
                  foregroundPainter: _NotchedDockBorderPainter(
                    borderColor: t.borderSubtle,
                  ),
                  child: ClipPath(
                    clipper: _NotchedDockClipper(),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                      child: Container(
                        color: t.surfaceGlass,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: _feedDockItem(
                                t,
                                active: currentIndex == 0,
                                label: s.tabFeed,
                                onTap: () => onSelectTab(0),
                              ),
                            ),
                            Expanded(
                              child: _dockItem(
                                t,
                                active:
                                    hasActiveDateFilter && currentIndex == 0,
                                icon: Icons.calendar_today_outlined,
                                activeIcon: Icons.calendar_today_rounded,
                                label: s.tabCalendar,
                                onTap: onCalendarTap,
                              ),
                            ),
                            const Expanded(child: SizedBox()),
                            Expanded(
                              child: _dockItem(
                                t,
                                active: currentIndex == 1,
                                icon: Icons.auto_awesome_outlined,
                                activeIcon: Icons.auto_awesome_rounded,
                                label: s.tabArchive,
                                onTap: () => onSelectTab(1),
                              ),
                            ),
                            Expanded(
                              child: _dockItem(
                                t,
                                active: currentIndex == 2,
                                icon: Icons.settings_outlined,
                                activeIcon: Icons.settings_rounded,
                                label: s.tabSettings,
                                onTap: () => onSelectTab(2),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Центральная круглая кнопка `+` с тонким крестиком
              Positioned(
                top: _buttonTop,
                child: PressableScale(
                  onTap: onAddTap,
                  child: Container(
                    width: _buttonSize,
                    height: _buttonSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          t.isDark
                              ? const Color(0xFFFF8A3D)
                              : t.accentCoralStart,
                          t.accentCoralEnd,
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: t.isDark ? 0.55 : 0.22,
                          ),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                        BoxShadow(
                          color: t.accentCoralStart.withValues(alpha: 0.35),
                          blurRadius: 16,
                          blurStyle: BlurStyle.outer,
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: CustomPaint(
                      size: const Size(18, 18),
                      painter: _ThinPlusPainter(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _feedDockItem(
    DiaryTokens t, {
    required bool active,
    required String label,
    required VoidCallback onTap,
  }) {
    final color = active ? t.accentCoralStart : t.textSecondary;

    return PressableScale(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CustomPaint(
                painter: _FeedDiaryIconPainter(
                  color: color,
                  gradientEnd: t.accentCoralEnd,
                  filled: active,
                ),
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dockItem(
    DiaryTokens t, {
    required bool active,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required VoidCallback onTap,
  }) {
    final color = active ? t.accentCoralStart : t.textSecondary;

    return PressableScale(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(active ? activeIcon : icon, color: color, size: 22),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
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

/// Точный контур дока с концентрической круговой выемкой вокруг кнопки `+`
/// (касательные скругления плеч + равномерный зазор 6px по всей дуге).
Path _buildNotchedDockPath(Size size) {
  final w = size.width;
  final h = size.height;
  const cornerR = 22.0;
  final cx = w / 2;

  // Центр круга кнопки относительно верхнего края дока: (cx, cy)
  const cy = 2.0;
  const notchR = 32.0; // радиус кнопки 26 + зазор 6px
  const shoulderR = 10.0; // плавное скругление плеча на верхней грани

  final dy = shoulderR - cy; // расстояние по Y между центрами дуги и плеча
  final dist = notchR + shoulderR;
  final dx = math.sqrt(dist * dist - dy * dy);
  final t = notchR / dist;

  final pLeftStart = Offset(cx - dx, 0);
  final pLeftTangent = Offset(cx - dx * t, cy + dy * t);
  final pRightTangent = Offset(cx + dx * t, cy + dy * t);
  final pRightEnd = Offset(cx + dx, 0);

  return Path()
    ..moveTo(cornerR, 0)
    ..lineTo(pLeftStart.dx, pLeftStart.dy)
    ..arcToPoint(
      pLeftTangent,
      radius: const Radius.circular(shoulderR),
      clockwise: true,
    )
    ..arcToPoint(
      pRightTangent,
      radius: const Radius.circular(notchR),
      clockwise: false,
    )
    ..arcToPoint(
      pRightEnd,
      radius: const Radius.circular(shoulderR),
      clockwise: true,
    )
    ..lineTo(w - cornerR, 0)
    ..arcToPoint(Offset(w, cornerR), radius: const Radius.circular(cornerR))
    ..lineTo(w, h - cornerR)
    ..arcToPoint(Offset(w - cornerR, h), radius: const Radius.circular(cornerR))
    ..lineTo(cornerR, h)
    ..arcToPoint(Offset(0, h - cornerR), radius: const Radius.circular(cornerR))
    ..lineTo(0, cornerR)
    ..arcToPoint(Offset(cornerR, 0), radius: const Radius.circular(cornerR))
    ..close();
}

class _NotchedDockClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => _buildNotchedDockPath(size);

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _NotchedDockBorderPainter extends CustomPainter {
  final Color borderColor;

  const _NotchedDockBorderPainter({required this.borderColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawPath(_buildNotchedDockPath(size), paint);
  }

  @override
  bool shouldRepaint(covariant _NotchedDockBorderPainter oldDelegate) =>
      oldDelegate.borderColor != borderColor;
}

class _ThinPlusPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final midX = size.width / 2;
    final midY = size.height / 2;
    canvas.drawLine(Offset(midX, 0), Offset(midX, size.height), paint);
    canvas.drawLine(Offset(0, midY), Offset(size.width, midY), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Иконка закрытого дневника «Лента» 1-в-1 с эталона:
/// вертикальная книга с закладкой сверху и изогнутым обрезом страниц снизу.
class _FeedDiaryIconPainter extends CustomPainter {
  final Color color;
  final Color gradientEnd;
  final bool filled;

  const _FeedDiaryIconPainter({
    required this.color,
    required this.gradientEnd,
    required this.filled,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final coverRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.14, h * 0.06, w * 0.72, h * 0.72),
      topLeft: const Radius.circular(4),
      topRight: const Radius.circular(4),
      bottomLeft: const Radius.circular(2),
      bottomRight: const Radius.circular(2),
    );

    // Нижняя кромка страниц (изогнутый корешок)
    final bottomStrip = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.14, h * 0.84, w * 0.72, h * 0.12),
      bottomLeft: const Radius.circular(4),
      bottomRight: const Radius.circular(3),
    );

    if (filled) {
      final body = Path()
        ..addRRect(coverRect)
        ..addRRect(bottomStrip);
      // Вырез-закладка сверху ближе к правому краю
      final bookmark = Path()
        ..moveTo(w * 0.54, h * 0.04)
        ..lineTo(w * 0.72, h * 0.04)
        ..lineTo(w * 0.72, h * 0.40)
        ..lineTo(w * 0.63, h * 0.32)
        ..lineTo(w * 0.54, h * 0.40)
        ..close();

      final finalPath = Path.combine(PathOperation.difference, body, bookmark);
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, gradientEnd],
        ).createShader(Rect.fromLTWH(0, 0, w, h));
      canvas.drawPath(finalPath, paint);
    } else {
      final stroke = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.14, h * 0.08, w * 0.72, h * 0.84),
          const Radius.circular(4),
        ),
        stroke,
      );
      canvas.drawLine(
        Offset(w * 0.16, h * 0.76),
        Offset(w * 0.84, h * 0.76),
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FeedDiaryIconPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.gradientEnd != gradientEnd ||
      oldDelegate.filled != filled;
}
