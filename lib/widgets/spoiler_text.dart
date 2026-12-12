import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

final RegExp kSpoilerPattern = RegExp(r'\|\|(.+?)\|\|', dotAll: true);

const String kHiddenPhotoPrefix = 'hidden::';

bool isHiddenPhotoPath(String path) => path.startsWith(kHiddenPhotoPrefix);

String rawPhotoPath(String path) =>
    isHiddenPhotoPath(path) ? path.substring(kHiddenPhotoPrefix.length) : path;

String toggleHiddenPhotoPath(String path) => isHiddenPhotoPath(path)
    ? rawPhotoPath(path)
    : '$kHiddenPhotoPrefix$path';

/// Оборачивает выделенный текст в `||...||` или вставляет маркеры в позицию курсора.
void wrapSelectionWithSpoiler(TextEditingController controller) {
  final value = controller.value;
  final text = value.text;
  final sel = value.selection;

  if (!sel.isValid) {
    final nextText = text.isEmpty ? '||||' : '$text ||||';
    controller.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextText.length - 2),
    );
    return;
  }

  final start = sel.start;
  final end = sel.end;

  if (start == end) {
    final nextText = '${text.substring(0, start)}||||${text.substring(end)}';
    controller.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: start + 2),
    );
    return;
  }

  final selected = text.substring(start, end);
  final alreadyWrapped = selected.startsWith('||') &&
      selected.endsWith('||') &&
      selected.length >= 4;

  if (alreadyWrapped) {
    final unwrapped = selected.substring(2, selected.length - 2);
    final nextText =
        '${text.substring(0, start)}$unwrapped${text.substring(end)}';
    controller.value = TextEditingValue(
      text: nextText,
      selection: TextSelection(
        baseOffset: start,
        extentOffset: start + unwrapped.length,
      ),
    );
  } else {
    final wrapped = '||$selected||';
    final nextText = '${text.substring(0, start)}$wrapped${text.substring(end)}';
    controller.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: start + wrapped.length),
    );
  }
}

/// Текст с поддержкой скрытых фрагментов `||скрытый текст||` в стиле Telegram.
/// Тап по скрытому фрагменту плавно раскрывает или снова скрывает его.
class SpoilerText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow overflow;
  final bool forceReveal;

  const SpoilerText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow = TextOverflow.clip,
    this.forceReveal = false,
  });

  @override
  State<SpoilerText> createState() => _SpoilerTextState();
}

class _SpoilerTextState extends State<SpoilerText> {
  final Set<int> _revealedIndexes = {};

  @override
  void didUpdateWidget(covariant SpoilerText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _revealedIndexes.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final matches = kSpoilerPattern.allMatches(widget.text).toList();
    if (matches.isEmpty) {
      return Text(
        widget.text,
        style: widget.style,
        maxLines: widget.maxLines,
        overflow: widget.overflow,
      );
    }

    final palette = context.palette;
    final baseStyle = widget.style ??
        TextStyle(color: palette.textPrimary, fontSize: 15, height: 1.48);

    final spans = <InlineSpan>[];
    int cursor = 0;

    for (int i = 0; i < matches.length; i++) {
      final m = matches[i];
      if (m.start > cursor) {
        spans.add(TextSpan(
          text: widget.text.substring(cursor, m.start),
          style: baseStyle,
        ));
      }

      final secret = m.group(1) ?? '';
      final isRevealed = widget.forceReveal || _revealedIndexes.contains(i);

      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: GestureDetector(
            onTap: () {
              setState(() {
                if (_revealedIndexes.contains(i)) {
                  _revealedIndexes.remove(i);
                } else {
                  _revealedIndexes.add(i);
                }
              });
            },
            child: _SpoilerChip(
              secret: secret,
              isRevealed: isRevealed,
              style: baseStyle,
              palette: palette,
            ),
          ),
        ),
      );

      cursor = m.end;
    }

    if (cursor < widget.text.length) {
      spans.add(TextSpan(
        text: widget.text.substring(cursor),
        style: baseStyle,
      ));
    }

    return Text.rich(
      TextSpan(children: spans),
      maxLines: widget.maxLines,
      overflow: widget.overflow,
    );
  }
}

class _SpoilerChip extends StatelessWidget {
  final String secret;
  final bool isRevealed;
  final TextStyle style;
  final AppPalette palette;

  const _SpoilerChip({
    required this.secret,
    required this.isRevealed,
    required this.style,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    if (isRevealed) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(
          color: palette.spoilerBg.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(secret, style: style),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: palette.spoilerBg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: 0.0,
            child: Text(secret, style: style),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: _SpoilerNoisePainter(
                dotColor: palette.spoilerDots,
                seed: secret.hashCode,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpoilerNoisePainter extends CustomPainter {
  final Color dotColor;
  final int seed;

  const _SpoilerNoisePainter({required this.dotColor, required this.seed});

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(seed);
    final paint = Paint()..style = PaintingStyle.fill;
    final count = ((size.width * size.height) / 26).clamp(14, 90).toInt();

    for (int i = 0; i < count; i++) {
      final dx = rng.nextDouble() * size.width;
      final dy = rng.nextDouble() * size.height;
      final r = 0.7 + rng.nextDouble() * 1.1;
      paint.color = dotColor.withValues(alpha: 0.35 + rng.nextDouble() * 0.5);
      canvas.drawCircle(Offset(dx, dy), r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpoilerNoisePainter oldDelegate) =>
      oldDelegate.dotColor != dotColor || oldDelegate.seed != seed;
}
