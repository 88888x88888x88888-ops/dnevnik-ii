import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_strings.dart';
import '../repositories/diary_repository.dart';
import '../services/local_llm_service.dart';

final diaryRepositoryProvider = Provider<DiaryRepository>((ref) {
  return DiaryRepository();
});

final localLlmServiceProvider = StateProvider<LocalLLMService?>((ref) => null);

class DiaryState {
  final List<DiaryEntry> entries;
  final bool isLoadingFeed;
  final Set<String> analyzingEntryIds;
  final bool isAskingArchive;
  final String archivePartialText;
  final ArchiveAnswer? lastArchiveAnswer;
  final String? errorMessage;

  const DiaryState({
    this.entries = const [],
    this.isLoadingFeed = false,
    this.analyzingEntryIds = const {},
    this.isAskingArchive = false,
    this.archivePartialText = '',
    this.lastArchiveAnswer,
    this.errorMessage,
  });

  DiaryState copyWith({
    List<DiaryEntry>? entries,
    bool? isLoadingFeed,
    Set<String>? analyzingEntryIds,
    bool? isAskingArchive,
    String? archivePartialText,
    ArchiveAnswer? lastArchiveAnswer,
    bool clearArchiveAnswer = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DiaryState(
      entries: entries ?? this.entries,
      isLoadingFeed: isLoadingFeed ?? this.isLoadingFeed,
      analyzingEntryIds: analyzingEntryIds ?? this.analyzingEntryIds,
      isAskingArchive: isAskingArchive ?? this.isAskingArchive,
      archivePartialText: archivePartialText ?? this.archivePartialText,
      lastArchiveAnswer: clearArchiveAnswer
          ? null
          : (lastArchiveAnswer ?? this.lastArchiveAnswer),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class DiaryController extends Notifier<DiaryState> {
  DiaryRepository get _repo => ref.read(diaryRepositoryProvider);
  LocalLLMService? get _llm => ref.read(localLlmServiceProvider);

  @override
  DiaryState build() {
    Future.microtask(loadFeed);
    return const DiaryState(isLoadingFeed: true);
  }

  Future<void> loadFeed({int limit = 50}) async {
    state = state.copyWith(isLoadingFeed: true, clearError: true);
    try {
      final items = await _repo.getFeed(limit: limit);
      state = state.copyWith(entries: items, isLoadingFeed: false);
    } catch (e) {
      state = state.copyWith(
        isLoadingFeed: false,
        errorMessage: 'Ошибка загрузки дневника: $e',
      );
    }
  }

  Future<DiaryEntry?> createEntry({
    required String date,
    required String rawText,
    List<String> photoPaths = const [],
    bool runAiAnalysis = true,
  }) async {
    if (rawText.trim().isEmpty) return null;

    try {
      final created = await _repo.createEntry(
        date: date,
        rawText: rawText,
        photoPaths: photoPaths,
      );

      state = state.copyWith(
        entries: [created, ...state.entries],
        clearError: true,
      );

      if (runAiAnalysis && _llm != null) {
        unawaited(_analyzeEntryInBackground(created.id, created.rawText));
      }

      return created;
    } catch (e) {
      state = state.copyWith(errorMessage: 'Не удалось сохранить запись: $e');
      return null;
    }
  }

  Future<void> analyzeEntry(String entryId) async {
    final entry = state.entries.where((e) => e.id == entryId).firstOrNull;
    if (entry == null) return;
    if (_llm == null) {
      state = state.copyWith(errorMessage: 'Локальная модель ИИ не подключена.');
      return;
    }
    await _analyzeEntryInBackground(entry.id, entry.rawText);
  }

  Future<void> _analyzeEntryInBackground(String entryId, String text) async {
    final llm = _llm;
    if (llm == null) return;

    state = state.copyWith(
      analyzingEntryIds: {...state.analyzingEntryIds, entryId},
      clearError: true,
    );

    try {
      final isRu = ref.read(appLanguageProvider) == AppLang.ru;
      final analysis = await llm.analyzeEntry(text, isRu: isRu);
      final updated = await _repo.saveAnalysis(entryId, analysis);

      if (updated != null) {
        _replaceEntryInState(updated);
      }
    } catch (e) {
      state = state.copyWith(errorMessage: 'Ошибка анализа ИИ: $e');
    } finally {
      final nextSet = {...state.analyzingEntryIds}..remove(entryId);
      state = state.copyWith(analyzingEntryIds: nextSet);
    }
  }

  Future<void> answerFollowUp({
    required String entryId,
    required String question,
    required String answerText,
    bool reanalyzeAfter = false,
  }) async {
    if (answerText.trim().isEmpty) return;

    try {
      final formattedAddition = '— $question\n$answerText';
      final updated = await _repo.appendToEntry(entryId, formattedAddition);

      if (updated != null) {
        _replaceEntryInState(updated);

        if (reanalyzeAfter && _llm != null) {
          unawaited(_analyzeEntryInBackground(updated.id, updated.rawText));
        }
      }
    } catch (e) {
      state = state.copyWith(errorMessage: 'Не удалось дополнить запись: $e');
    }
  }

  Future<void> askArchive({
    required String question,
    String? dateFrom,
    String? dateTo,
    List<String> tags = const [],
  }) async {
    final llm = _llm;
    if (llm == null) {
      state = state.copyWith(
        errorMessage: 'Сначала скачайте локальную модель ИИ в настройках.',
      );
      return;
    }

    state = state.copyWith(
      isAskingArchive: true,
      archivePartialText: '',
      clearArchiveAnswer: true,
      clearError: true,
    );

    try {
      final contextEntries = await _repo.searchForArchive(
        query: question,
        dateFrom: dateFrom,
        dateTo: dateTo,
        tags: tags,
        limit: 6,
      );

      var lastEmitMs = 0;
      final isRu = ref.read(appLanguageProvider) == AppLang.ru;
      final result = await llm.askArchive(
        question,
        contextEntries,
        isRu: isRu,
        onToken: (partial) {
          final nowMs = DateTime.now().millisecondsSinceEpoch;
          if (nowMs - lastEmitMs >= 300) {
            lastEmitMs = nowMs;
            state = state.copyWith(archivePartialText: partial);
          }
        },
      );

      state = state.copyWith(
        isAskingArchive: false,
        lastArchiveAnswer: result,
        archivePartialText: '',
      );
    } catch (e) {
      state = state.copyWith(
        isAskingArchive: false,
        errorMessage: 'Ошибка поиска по архиву: $e',
      );
    }
  }

  void dismissArchiveAnswer() {
    state = state.copyWith(clearArchiveAnswer: true, clearError: true);
  }

  Future<void> deleteEntry(String id) async {
    await _repo.deleteEntry(id);
    state = state.copyWith(
      entries: state.entries.where((e) => e.id != id).toList(),
    );
  }

  void _replaceEntryInState(DiaryEntry updated) {
    final updatedList = state.entries.map((e) {
      return e.id == updated.id ? updated : e;
    }).toList();
    state = state.copyWith(entries: updatedList);
  }
}

final diaryControllerProvider =
    NotifierProvider<DiaryController, DiaryState>(DiaryController.new);

void unawaited(Future<void> future) {}
