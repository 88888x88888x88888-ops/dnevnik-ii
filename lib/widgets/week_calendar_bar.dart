import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_strings.dart';
import '../theme/diary_theme_tokens.dart';
import 'glass_container.dart';

/// Прокручиваемая по неделям горизонтальная полоса календаря в стеклянной капсуле.
class WeekCalendarBar extends ConsumerStatefulWidget {
  final String? selectedDate;
  final Set<String> datesWithEntries;
  final ValueChanged<String?> onSelectDate;

  const WeekCalendarBar({
    super.key,
    required this.selectedDate,
    required this.datesWithEntries,
    required this.onSelectDate,
  });

  @override
  ConsumerState<WeekCalendarBar> createState() => _WeekCalendarBarState();
}

class _WeekCalendarBarState extends ConsumerState<WeekCalendarBar> {
  static const int _totalWeeks = 520;
  static const int _todayWeekIndex = _totalWeeks - 1;

  late final PageController _pageController;
  late final DateTime _currentMonday;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _currentMonday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    _pageController = PageController(
      initialPage: _weekIndexForDate(widget.selectedDate) ?? _todayWeekIndex,
    );
  }

  @override
  void didUpdateWidget(covariant WeekCalendarBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedDate != widget.selectedDate &&
        widget.selectedDate != null) {
      final target = _weekIndexForDate(widget.selectedDate);
      if (target != null && _pageController.hasClients) {
        final current = _pageController.page?.round();
        if (current != target) {
          _pageController.animateToPage(
            target,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  int? _weekIndexForDate(String? iso) {
    if (iso == null) return null;
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return null;
    final monday = DateTime(parsed.year, parsed.month, parsed.day)
        .subtract(Duration(days: parsed.weekday - 1));
    final diffWeeks = monday.difference(_currentMonday).inDays ~/ 7;
    final idx = _todayWeekIndex + diffWeeks;
    if (idx < 0 || idx >= _totalWeeks) return null;
    return idx;
  }

  String _isoDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final weekdays = ref.s.weekdays;
    final todayIso = _isoDate(DateTime.now());

    return GlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(6),
      child: SizedBox(
        height: 58,
        child: PageView.builder(
          controller: _pageController,
          itemCount: _totalWeeks,
          itemBuilder: (context, pageIndex) {
            final weekOffset = pageIndex - _todayWeekIndex;
            final weekMonday =
                _currentMonday.add(Duration(days: weekOffset * 7));
            final days =
                List.generate(7, (i) => weekMonday.add(Duration(days: i)));

            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(7, (index) {
                final day = days[index];
                final iso = _isoDate(day);
                final isSelected = widget.selectedDate == iso;
                final isToday = iso == todayIso;
                final hasEntry = widget.datesWithEntries.contains(iso);
                final highlight =
                    isSelected || (widget.selectedDate == null && isToday);

                return Expanded(
                  child: PressableScale(
                    onTap: () {
                      if (isSelected) {
                        widget.onSelectDate(null);
                      } else {
                        widget.onSelectDate(iso);
                      }
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: double.infinity,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          decoration: BoxDecoration(
                            gradient: highlight ? t.coralGradient : null,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: highlight
                                ? [
                                    BoxShadow(
                                      color: t.accentCoralStart
                                          .withValues(alpha: 0.36),
                                      blurRadius: 12,
                                      blurStyle: BlurStyle.outer,
                                    ),
                                  ]
                                : null,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                weekdays[index],
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  color: highlight
                                      ? Colors.white.withValues(alpha: 0.9)
                                      : t.textSecondary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${day.day}',
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  color:
                                      highlight ? Colors.white : t.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 3),
                        // Точка индикатора записи строго под капсулой дня
                        Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: hasEntry
                                ? t.accentCoralStart
                                : Colors.transparent,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }
}
