import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_strings.dart';
import '../repositories/diary_repository.dart';
import '../theme/diary_theme_tokens.dart';
import 'glass_container.dart';
import 'spoiler_text.dart';

/// Преобразует ISO-дату `YYYY-MM-DD` в человеческий формат (`30 ноября`).
String formatHumanDate(String isoDate) {
  return S(AppLang.ru).formatHumanDate(isoDate);
}

String _formatEntryTime(int timestampMs) {
  final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}

/// Стеклянная карточка записи дневника (GlassContainer, radius 20).
class DiaryEntryCard extends ConsumerWidget {
  final DiaryEntry entry;
  final bool isAnalyzing;
  final VoidCallback onTap;
  final VoidCallback? onDelete;
  final void Function(List<String> paths, int index) onPhotoTap;
  final void Function(DiaryEntry entry, String question) onQuestionTap;

  const DiaryEntryCard({
    super.key,
    required this.entry,
    required this.isAnalyzing,
    required this.onTap,
    this.onDelete,
    required this.onPhotoTap,
    required this.onQuestionTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final s = ref.s;
    final answersMap = entry.followUpAnswers;

    return PressableScale(
      onTap: onTap,
      child: GlassContainer(
        borderRadius: 20,
        padding: const EdgeInsets.all(16),
        borderColor: isAnalyzing
            ? t.accentCoralStart.withValues(alpha: 0.55)
            : t.borderSubtle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(t, s),
            if (entry.photoPaths.isNotEmpty) ...[
              const SizedBox(height: 12),
              BentoPhotoGrid(
                photoPaths: entry.photoPaths,
                onPhotoTap: onPhotoTap,
              ),
            ],
            const SizedBox(height: 12),
            SpoilerText(
              entry.bodyText,
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w400,
                height: 1.5,
              ),
            ),
            if (entry.tags.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: entry.tags.map((tag) => DiaryTagPill(tag: tag)).toList(),
              ),
            ],
            if (entry.followUpQuestions.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...entry.followUpQuestions.map((q) {
                final answers = answersMap[q.trim()] ?? const [];
                return _buildReflectionBlock(t, q, answers);
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(DiaryTokens t, S s) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.formatHumanDate(entry.date),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _formatEntryTime(entry.createdAt),
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
        if (isAnalyzing)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: t.accentCoralStart,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  s.aiAnalyzing,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: t.accentCoralStart,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          )
        else if (entry.mood != null && entry.mood!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: DiaryMoodBadge(mood: entry.mood!),
          ),
        if (onDelete != null)
          SizedBox(
            width: 44,
            height: 44,
            child: PopupMenuButton<String>(
              padding: EdgeInsets.zero,
              icon: Icon(
                Icons.more_vert_rounded,
                size: 20,
                color: t.textSecondary,
              ),
              color: t.isDark ? const Color(0xFF141924) : const Color(0xFFFFFCF5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: t.borderSubtle),
              ),
              onSelected: (value) {
                if (value == 'delete') onDelete?.call();
              },
              itemBuilder: (_) => [
                PopupMenuItem<String>(
                  value: 'delete',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: t.statusError,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        s.deleteEntry,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: t.statusError,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildReflectionBlock(
    DiaryTokens t,
    String question,
    List<String> answers,
  ) {
    final hasAnswers = answers.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: PressableScale(
        onTap: () => onQuestionTap(entry, question),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: hasAnswers ? t.aiBlockAnswerBg : t.aiBlockQuestionBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: t.borderSubtle),
          ),
          child: hasAnswers
              ? IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: 3,
                        decoration: BoxDecoration(
                          color: t.accentCoralStart,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              question,
                              style: TextStyle(
                                color: t.textSecondary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ...answers.map(
                              (ans) => Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: SpoilerText(
                                  ans,
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontSize: 14,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.reply_rounded,
                        color: t.accentCoralStart,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        question,
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Скелетон карточки для состояния загрузки (radius 20).
class DiarySkeletonCard extends StatelessWidget {
  const DiarySkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return GlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _bar(t, width: 120, height: 18),
              _bar(t, width: 84, height: 24, radius: 12),
            ],
          ),
          const SizedBox(height: 14),
          _bar(t, width: double.infinity, height: 14),
          const SizedBox(height: 8),
          _bar(t, width: double.infinity, height: 14),
          const SizedBox(height: 8),
          _bar(t, width: 190, height: 14),
          const SizedBox(height: 14),
          Row(
            children: [
              _bar(t, width: 68, height: 24, radius: 12),
              const SizedBox(width: 8),
              _bar(t, width: 78, height: 24, radius: 12),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bar(
    DiaryTokens t, {
    required double width,
    required double height,
    double radius = 8,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: t.surfaceSubtle,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class DiaryMoodBadge extends StatelessWidget {
  final String mood;

  const DiaryMoodBadge({super.key, required this.mood});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final labelColor =
        t.isDark ? t.textPrimary.withValues(alpha: 0.92) : t.moodChipText;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: t.moodChipBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.favorite_rounded, color: t.accentCoralStart, size: 13),
          const SizedBox(width: 5),
          Text(
            mood,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              color: labelColor,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class DiaryTagPill extends StatelessWidget {
  final String tag;

  const DiaryTagPill({super.key, required this.tag});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: t.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '#$tag',
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          color: t.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// Бенто-сетка фотографий: 1 широкий, 2 рядом, 3+ (1 сверху + ряд снизу).
/// Поддерживает скрытые фото (размыты до первого нажатия).
class BentoPhotoGrid extends StatefulWidget {
  final List<String> photoPaths;
  final void Function(List<String> paths, int index) onPhotoTap;

  const BentoPhotoGrid({
    super.key,
    required this.photoPaths,
    required this.onPhotoTap,
  });

  @override
  State<BentoPhotoGrid> createState() => _BentoPhotoGridState();
}

class _BentoPhotoGridState extends State<BentoPhotoGrid> {
  final Set<int> _revealedIndexes = {};

  @override
  Widget build(BuildContext context) {
    final photoPaths = widget.photoPaths;
    if (photoPaths.isEmpty) return const SizedBox.shrink();

    if (photoPaths.length == 1) {
      return AspectRatio(
        aspectRatio: 16 / 9,
        child: _tile(context, 0, radius: 14),
      );
    }

    if (photoPaths.length == 2) {
      return SizedBox(
        height: 148,
        child: Row(
          children: [
            Expanded(child: _tile(context, 0, radius: 14)),
            const SizedBox(width: 8),
            Expanded(child: _tile(context, 1, radius: 14)),
          ],
        ),
      );
    }

    final bottomCount = (photoPaths.length - 1).clamp(2, 3);
    final remaining = photoPaths.length - 1 - bottomCount;

    return Column(
      children: [
        SizedBox(
          height: 142,
          width: double.infinity,
          child: _tile(context, 0, radius: 14),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 90,
          child: Row(
            children: List.generate(bottomCount, (i) {
              final idx = i + 1;
              final isLast = i == bottomCount - 1 && remaining > 0;
              return Expanded(
                flex: (bottomCount == 3 && i == 0) ? 2 : 1,
                child: Padding(
                  padding: EdgeInsets.only(right: i == bottomCount - 1 ? 0 : 8),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _tile(context, idx, radius: 12),
                      if (isLast)
                        IgnorePointer(
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '+$remaining',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _tile(BuildContext context, int index, {required double radius}) {
    final t = context.tokens;
    final storedPath = widget.photoPaths[index];
    final isHidden =
        isHiddenPhotoPath(storedPath) && !_revealedIndexes.contains(index);

    final image = Image.file(
      File(rawPhotoPath(storedPath)),
      fit: BoxFit.cover,
      cacheWidth: 720,
      errorBuilder: (_, __, ___) => Center(
        child: Icon(
          Icons.broken_image_outlined,
          color: t.textSecondary.withValues(alpha: 0.4),
          size: 26,
        ),
      ),
    );

    return GestureDetector(
      onTap: () {
        if (isHidden) {
          setState(() => _revealedIndexes.add(index));
        } else {
          widget.onPhotoTap(widget.photoPaths, index);
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          color: t.surfaceSubtle,
          child: isHidden
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                      child: image,
                    ),
                    Container(
                      color: Colors.black.withValues(alpha: 0.25),
                      alignment: Alignment.center,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.52),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.visibility_off_outlined,
                              color: Colors.white,
                              size: 15,
                            ),
                            SizedBox(width: 5),
                            Text(
                              'Скрыто',
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                )
              : image,
        ),
      ),
    );
  }
}
