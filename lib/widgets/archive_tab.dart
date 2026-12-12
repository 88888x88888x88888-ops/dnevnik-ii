import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_strings.dart';
import '../providers/diary_controller.dart';
import '../services/local_llm_service.dart';
import '../theme/app_theme.dart';
import 'spoiler_text.dart';

class ArchiveTab extends ConsumerStatefulWidget {
  final TextEditingController controller;
  final DiaryState state;
  final VoidCallback onSubmit;
  final ValueChanged<String> onOpenEntry;
  final VoidCallback onDismissAnswer;

  const ArchiveTab({
    super.key,
    required this.controller,
    required this.state,
    required this.onSubmit,
    required this.onOpenEntry,
    required this.onDismissAnswer,
  });

  @override
  ConsumerState<ArchiveTab> createState() => _ArchiveTabState();
}

class _ArchiveTabState extends ConsumerState<ArchiveTab> {
  static const double _minInputHeight = 112.0; // ~4 строки
  double _inputHeight = _minInputHeight;
  Timer? _loadingTimer;
  int _loadingTick = 0;

  @override
  void initState() {
    super.initState();
    _syncLoadingTimer();
  }

  @override
  void didUpdateWidget(covariant ArchiveTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.isAskingArchive != widget.state.isAskingArchive) {
      _syncLoadingTimer();
    }
  }

  void _syncLoadingTimer() {
    _loadingTimer?.cancel();
    _loadingTimer = null;
    if (widget.state.isAskingArchive) {
      _loadingTick = 0;
      _loadingTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (!mounted) return;
        setState(() => _loadingTick++);
      });
    }
  }

  @override
  void dispose() {
    _loadingTimer?.cancel();
    super.dispose();
  }

  void _handleSubmit() {
    if (_inputHeight > _minInputHeight) {
      setState(() => _inputHeight = _minInputHeight);
    }
    widget.onSubmit();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = ref.s;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxInputHeight =
            (constraints.maxHeight - 135).clamp(_minInputHeight, 700.0);
        final currentHeight =
            _inputHeight.clamp(_minInputHeight, maxInputHeight);
        final isExpanded = currentHeight >= maxInputHeight - 24;

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: p.cardSurface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: p.cardBorder),
                  boxShadow: p.softShadow,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 10, 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: currentHeight,
                              child: TextField(
                                controller: widget.controller,
                                maxLines: null,
                                expands: true,
                                textAlignVertical: TextAlignVertical.top,
                                keyboardType: TextInputType.multiline,
                                textInputAction: TextInputAction.newline,
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 15,
                                  height: 1.45,
                                ),
                                decoration: InputDecoration(
                                  hintText: s.archiveHint,
                                  hintMaxLines: 4,
                                  hintStyle: TextStyle(
                                    color: p.textSecondary,
                                    height: 1.45,
                                  ),
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.only(
                                    top: 4,
                                    bottom: 6,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: isExpanded
                                    ? s.collapseField
                                    : s.expandField,
                                onPressed: () {
                                  setState(() {
                                    _inputHeight = isExpanded
                                        ? _minInputHeight
                                        : maxInputHeight;
                                  });
                                },
                                icon: Icon(
                                  isExpanded
                                      ? Icons.close_fullscreen_rounded
                                      : Icons.open_in_full_rounded,
                                  size: 18,
                                  color: p.textSecondary,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              const SizedBox(height: 6),
                              SizedBox(
                                height: 44,
                                width: 44,
                                child: ElevatedButton(
                                  onPressed: widget.state.isAskingArchive
                                      ? null
                                      : _handleSubmit,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: p.accentCoral,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: EdgeInsets.zero,
                                    shape: const CircleBorder(),
                                  ),
                                  child:
                                      const Icon(Icons.search_rounded, size: 22),
                                ),
                              ),
                              const SizedBox(height: 4),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // Ручка перетягивания вниз до конца экрана
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragUpdate: (details) {
                        setState(() {
                          _inputHeight = (_inputHeight + details.delta.dy)
                              .clamp(_minInputHeight, maxInputHeight);
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Center(
                          child: Container(
                            width: 42,
                            height: 4,
                            decoration: BoxDecoration(
                              color: p.cardBorder,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (widget.state.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    widget.state.errorMessage!,
                    style: TextStyle(color: p.danger, fontSize: 13),
                  ),
                ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 110),
                  child: widget.state.isAskingArchive
                      ? _buildLoading(p, s, widget.state.archivePartialText)
                      : widget.state.lastArchiveAnswer != null
                          ? _buildAnswerCard(
                              p, s, widget.state.lastArchiveAnswer!)
                          : Padding(
                              padding: const EdgeInsets.only(
                                top: 28,
                                left: 16,
                                right: 16,
                              ),
                              child: Text(
                                s.archiveEmptyHint,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: 14,
                                  height: 1.55,
                                ),
                              ),
                            ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLoading(AppPalette p, S s, String partialText) {
    final hasTokens = partialText.isNotEmpty;
    final dots = '.' * ((_loadingTick % 3) + 1);
    final prefillProgress = (0.04 + _loadingTick * 0.025).clamp(0.04, 0.22);
    final progress = hasTokens
        ? (0.22 + (partialText.length / 260.0) * 0.73).clamp(0.22, 0.95)
        : prefillProgress;
    final percent = (progress * 100).round();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
      decoration: BoxDecoration(
        color: p.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.accentCoral.withValues(alpha: 0.35)),
        boxShadow: p.softShadow,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: p.moodBg,
              shape: BoxShape.circle,
              border: Border.all(
                color: p.accentCoral.withValues(alpha: 0.35),
                width: 2,
              ),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.auto_awesome_rounded,
              color: p.accentCoral,
              size: 24,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            hasTokens ? '${s.archiveWriting}$dots' : '${s.archiveReading}$dots',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: p.inputFill,
              valueColor: AlwaysStoppedAnimation<Color>(p.accentCoral),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$percent%',
            style: TextStyle(
              color: p.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnswerCard(AppPalette p, S s, ArchiveAnswer answer) {
    return Dismissible(
      key: ValueKey('archive_${answer.answer.hashCode}'),
      direction: DismissDirection.horizontal,
      onDismissed: (_) => widget.onDismissAnswer(),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 14, 20),
        decoration: BoxDecoration(
          color: p.cardSurface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: p.cardBorder),
          boxShadow: p.softShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: SpoilerText(
                      answer.answer,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 15,
                        height: 1.55,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: widget.onDismissAnswer,
                  tooltip: 'Скрыть ответ',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
            if (answer.citations.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                s.archiveSources,
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: answer.citations.map((c) {
                  return ActionChip(
                    onPressed: () => widget.onOpenEntry(c.entryId),
                    backgroundColor: p.moodBg,
                    side: BorderSide(
                      color: p.accentCoral.withValues(alpha: 0.35),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    avatar: Icon(
                      Icons.calendar_today_rounded,
                      size: 14,
                      color: p.accentCoral,
                    ),
                    label: Text(
                      s.formatHumanDate(c.date),
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: p.moodText,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
