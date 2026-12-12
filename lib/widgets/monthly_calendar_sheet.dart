import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

/// Месячный и годовой календарь (в стиле Google Календаря) для поиска записей.
class MonthlyCalendarSheet extends ConsumerStatefulWidget {
  final String? selectedDate;
  final Set<String> datesWithEntries;
  final ValueChanged<String?> onSelectDate;

  const MonthlyCalendarSheet({
    super.key,
    required this.selectedDate,
    required this.datesWithEntries,
    required this.onSelectDate,
  });

  @override
  ConsumerState<MonthlyCalendarSheet> createState() =>
      _MonthlyCalendarSheetState();
}

class _MonthlyCalendarSheetState extends ConsumerState<MonthlyCalendarSheet> {
  late int _viewYear;
  late int _viewMonth;
  bool _pickingMonthYear = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.selectedDate != null
        ? (DateTime.tryParse(widget.selectedDate!) ?? DateTime.now())
        : DateTime.now();
    _viewYear = initial.year;
    _viewMonth = initial.month;
  }

  String _isoDate(int y, int m, int d) {
    final ys = y.toString().padLeft(4, '0');
    final ms = m.toString().padLeft(2, '0');
    final ds = d.toString().padLeft(2, '0');
    return '$ys-$ms-$ds';
  }

  void _shiftMonth(int delta) {
    final next = DateTime(_viewYear, _viewMonth + delta, 1);
    setState(() {
      _viewYear = next.year;
      _viewMonth = next.month;
    });
  }

  void _pickDate(String? iso) {
    widget.onSelectDate(iso);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = ref.s;
    final now = DateTime.now();
    final todayIso = _isoDate(now.year, now.month, now.day);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: p.cardBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () {
                    if (_pickingMonthYear) {
                      setState(() => _viewYear--);
                    } else {
                      _shiftMonth(-1);
                    }
                  },
                  icon: Icon(Icons.chevron_left_rounded, color: p.textPrimary),
                ),
                InkWell(
                  onTap: () =>
                      setState(() => _pickingMonthYear = !_pickingMonthYear),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _pickingMonthYear
                              ? '$_viewYear'
                              : '${s.monthsFull[_viewMonth - 1]} $_viewYear',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          _pickingMonthYear
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: p.accentCoral,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () {
                    if (_pickingMonthYear) {
                      setState(() => _viewYear++);
                    } else {
                      _shiftMonth(1);
                    }
                  },
                  icon: Icon(Icons.chevron_right_rounded, color: p.textPrimary),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_pickingMonthYear)
              _buildMonthYearPicker(p, s)
            else
              _buildMonthGrid(p, s, todayIso),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pickDate(todayIso),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.accentCoral,
                      side: BorderSide(color: p.accentCoral),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        s.today,
                        maxLines: 1,
                        softWrap: false,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _pickDate(null),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: p.accentCoral,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        s.allFeed,
                        maxLines: 1,
                        softWrap: false,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthYearPicker(AppPalette p, S s) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 12,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 2.3,
      ),
      itemBuilder: (context, idx) {
        final month = idx + 1;
        final isSelected = month == _viewMonth;
        final prefix =
            '${_viewYear.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-';
        final hasEntriesInMonth =
            widget.datesWithEntries.any((d) => d.startsWith(prefix));

        return GestureDetector(
          onTap: () {
            setState(() {
              _viewMonth = month;
              _pickingMonthYear = false;
            });
          },
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected ? p.accentCoral : p.inputFill,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected ? p.accentCoral : p.cardBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  s.monthsShort[idx],
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: isSelected ? Colors.white : p.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (hasEntriesInMonth) ...[
                  const SizedBox(width: 5),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected ? Colors.white : p.accentCoral,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMonthGrid(AppPalette p, S s, String todayIso) {
    final firstDay = DateTime(_viewYear, _viewMonth, 1);
    final leadingBlanks = firstDay.weekday - 1;
    final daysInMonth = DateTime(_viewYear, _viewMonth + 1, 0).day;
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: s.weekdays
              .map(
                (w) => Expanded(
                  child: Center(
                    child: Text(
                      w,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: p.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: totalCells,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            childAspectRatio: 1.0,
          ),
          itemBuilder: (context, index) {
            final dayNum = index - leadingBlanks + 1;
            if (dayNum < 1 || dayNum > daysInMonth) {
              return const SizedBox.shrink();
            }

            final iso = _isoDate(_viewYear, _viewMonth, dayNum);
            final isSelected = widget.selectedDate == iso;
            final isToday = iso == todayIso;
            final hasEntry = widget.datesWithEntries.contains(iso);

            return GestureDetector(
              onTap: () => _pickDate(iso),
              child: Container(
                decoration: BoxDecoration(
                  color: isSelected ? p.accentCoral : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: isToday && !isSelected
                      ? Border.all(color: p.accentCoral, width: 1.4)
                      : null,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$dayNum',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : isToday
                                ? p.accentCoral
                                : p.textPrimary,
                        fontSize: 14,
                        fontWeight: (isSelected || isToday || hasEntry)
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hasEntry
                            ? (isSelected ? Colors.white : p.accentCoral)
                            : Colors.transparent,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
