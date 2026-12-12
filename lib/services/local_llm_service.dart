import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fllama_cpp/fllama_cpp.dart';
import 'model_manager_service.dart';

/// Контекст одной записи, передаваемый в режим «Архивариус»
class DiaryEntryContext {
  final String id;
  final String date; // YYYY-MM-DD
  final String text;

  const DiaryEntryContext({
    required this.id,
    required this.date,
    required this.text,
  });
}

/// Результат режима 1: Вечерний разбор
class EntryAnalysis {
  final String summary;
  final List<String> tags;
  final String mood;
  final List<String> followUpQuestions;

  const EntryAnalysis({
    required this.summary,
    required this.tags,
    required this.mood,
    required this.followUpQuestions,
  });

  factory EntryAnalysis.fromJson(Map<String, dynamic> json) {
    return EntryAnalysis(
      summary: (json['summary'] as String?)?.trim() ?? '',
      tags: (json['tags'] as List?)
              ?.map((e) => e.toString().toLowerCase())
              .toList() ??
          [],
      mood: (json['mood'] as String?)?.trim() ?? 'нейтральное',
      followUpQuestions: (json['follow_up_questions'] as List?)
              ?.map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList() ??
          [],
    );
  }
}

/// Ссылка на конкретный день из ответа «Архивариуса»
class Citation {
  final String entryId;
  final String date;
  final String snippet;

  const Citation({
    required this.entryId,
    required this.date,
    required this.snippet,
  });

  factory Citation.fromJson(Map<String, dynamic> json) {
    return Citation(
      entryId: (json['entry_id'] as String?) ?? '',
      date: (json['date'] as String?) ?? '',
      snippet: (json['snippet'] as String?) ?? '',
    );
  }
}

/// Результат режима 2: Ответ по архиву воспоминаний
class ArchiveAnswer {
  final bool hasEnoughData;
  final String answer;
  final List<Citation> citations;

  const ArchiveAnswer({
    required this.hasEnoughData,
    required this.answer,
    required this.citations,
  });

  factory ArchiveAnswer.fromJson(Map<String, dynamic> json) {
    return ArchiveAnswer(
      hasEnoughData: (json['has_enough_data'] as bool?) ?? false,
      answer: (json['answer'] as String?)?.trim() ??
          'Не удалось сформировать ответ.',
      citations: (json['citations'] as List?)
              ?.map((e) => Citation.fromJson(e as Map<String, dynamic>))
              .where((c) => c.entryId.isNotEmpty)
              .toList() ??
          [],
    );
  }
}

class LocalLLMService {
  final ModelManifest manifest;
  final String modelPath;

  LocalLLMService({
    required this.manifest,
    required this.modelPath,
  });

  static const String _diarySystemPrompt = '''
Ты — деликатный помощник личного дневника. Пользователь только что оставил запись о своём дне (возможно, надиктовал голосом).
Твоя задача — НЕ переписывать и НЕ додумывать мысли автора, а аккуратно помочь разложить запись по тегам, настроению и задать 1–2 тёплых уточняющих вопроса, чтобы автор сам сохранил важные детали.
Верни строго валидный JSON без пояснений и без markdown-разметки.

Правила:
1. НИКОГДА не придумывай факты, оценки или мысли, которых нет в тексте автора.
2. Не давай непрошеных советов и не используй шаблонные фразы психотерапевтов.
3. summary: 1 очень короткая фраза-якорь (до 10 слов) строго по фактам записи, без переписывания стиля автора.
4. tags: от 2 до 5 коротких тегов в нижнем регистре.
5. mood: 1–2 слова об эмоциональном фоне (например: спокойный, вдохновлённый, усталый).
6. follow_up_questions: 1–2 коротких естественных вопроса на «ты», чтобы помочь вспомнить яркую деталь.

Формат ответа (строго JSON):
{
  "summary": "Короткий якорь дня",
  "tags": ["тег1", "тег2"],
  "mood": "эмоциональный фон",
  "follow_up_questions": ["Вопрос 1?", "Вопрос 2?"]
}
''';

  static const String _archiveSystemPrompt = '''
Ты — бережный архивариус личного дневника. Ответь на вопрос пользователя, опираясь ТОЛЬКО на переданные записи.
Правила:
1. Используй только факты и даты из контекста. Ничего не выдумывай.
2. Если ответа нет, напиши это в "answer", поставь "has_enough_data": false и "sources": [].
3. В "answer" пиши кратко (2–4 предложения), на «ты», указывай даты словами (например «30 ноября», без года если это текущий год).
4. В "sources" укажи номера использованных записей (например [1, 2]).
5. Верни строго валидный JSON без пояснений и без markdown:
{"has_enough_data": true, "answer": "Краткий ответ...", "sources": [1]}
''';

  static const String _diarySystemPromptEn = '''
You are a gentle personal diary companion. The user just wrote or dictated an entry about their day.
Your job is NOT to rewrite or invent the author's thoughts, but to tag the entry, detect the mood, and ask 1-2 warm follow-up questions so the author can capture meaningful details in their own words.
Return strictly valid JSON with no explanations and no markdown.

Rules:
1. NEVER invent facts, opinions, or thoughts that are not in the author's text.
2. Do not give unsolicited advice or therapist clichés.
3. summary: 1 very short anchor phrase (up to 10 words) strictly based on facts.
4. tags: 2 to 5 short lowercase tags in English.
5. mood: 1-2 words for emotional tone (e.g. calm, inspired, tired).
6. follow_up_questions: 1-2 short natural questions to help recall a vivid detail.

JSON format:
{"summary": "Short anchor", "tags": ["tag1", "tag2"], "mood": "calm", "follow_up_questions": ["Question 1?"]}
''';

  static const String _archiveSystemPromptEn = '''
You are a careful personal diary archivist. Answer the user's question based ONLY on the provided diary entries.
Rules:
1. Use only facts and dates from the context. Never invent anything.
2. If there is no answer, state that in "answer", set "has_enough_data": false and "sources": [].
3. Keep "answer" concise (2-4 sentences), warm, with human-readable dates (e.g. "November 30", omitting the year if current year).
4. Put the indices of used entries in "sources" (e.g. [1, 2]).
5. Return strictly valid JSON with no explanations and no markdown:
{"has_enough_data": true, "answer": "Concise answer...", "sources": [1]}
''';

  /// Режим 1: Вечерний разбор записи
  Future<EntryAnalysis> analyzeEntry(
    String rawText, {
    bool isRu = true,
    void Function(String partial)? onToken,
  }) async {
    final temp =
        (manifest.inference['temperature_diary'] as num?)?.toDouble() ?? 0.4;
    final userPrompt = manifest.id.startsWith('qwen3')
        ? '$rawText\n/no_think'
        : rawText;

    final rawResponse = await _runInference(
      systemPrompt: isRu ? _diarySystemPrompt : _diarySystemPromptEn,
      userPrompt: userPrompt,
      temperature: temp,
      onToken: onToken,
    );

    final jsonMap = _extractJsonMap(rawResponse);
    return EntryAnalysis.fromJson(jsonMap);
  }

  /// Режим 2: Вопрос к архиву воспоминаний
  Future<ArchiveAnswer> askArchive(
    String question,
    List<DiaryEntryContext> contextEntries, {
    bool isRu = true,
    void Function(String partial)? onToken,
  }) async {
    if (contextEntries.isEmpty) {
      return ArchiveAnswer(
        hasEnoughData: false,
        answer: isRu
            ? 'В дневнике пока не нашлось записей, связанных с этим вопросом.'
            : 'No diary entries related to this question were found yet.',
        citations: const [],
      );
    }

    final todayIso = DateTime.now().toIso8601String().substring(0, 10);
    final buffer = StringBuffer()
      ..writeln(
        isRu
            ? 'Сегодня: ${_formatHumanDate(todayIso, isRu: true)} ($todayIso)'
            : 'Today: ${_formatHumanDate(todayIso, isRu: false)} ($todayIso)',
      )
      ..writeln(isRu ? 'Вопрос: $question' : 'Question: $question')
      ..writeln()
      ..writeln(isRu ? 'Записи:' : 'Entries:');

    for (int i = 0; i < contextEntries.length; i++) {
      final entry = contextEntries[i];
      final trimmedText = entry.text.length > 450
          ? '${entry.text.substring(0, 450)}...'
          : entry.text;
      buffer
        ..writeln('[#${i + 1} | ${_formatHumanDate(entry.date, isRu: isRu)}]')
        ..writeln(trimmedText)
        ..writeln('---');
    }

    if (manifest.id.startsWith('qwen3')) {
      buffer.writeln('/no_think');
    }

    final temp =
        (manifest.inference['temperature_archive'] as num?)?.toDouble() ?? 0.15;
    final rawResponse = await _runInference(
      systemPrompt: isRu ? _archiveSystemPrompt : _archiveSystemPromptEn,
      userPrompt: buffer.toString(),
      temperature: temp,
      maxTokensOverride: 280,
      contextSizeOverride: 1536,
      onToken: onToken,
    );

    final jsonMap = _extractJsonMap(rawResponse);
    final hasData = (jsonMap['has_enough_data'] as bool?) ?? true;
    final rawAnswer = (jsonMap['answer'] as String?)?.trim() ??
        (isRu ? 'Не удалось сформировать ответ.' : 'Could not generate answer.');
    final cleanAnswer = _humanizeIsoDatesInText(rawAnswer, isRu: isRu);

    final citations = <Citation>[];
    final sources = jsonMap['sources'];
    if (sources is List) {
      for (final item in sources) {
        final idx = item is num ? item.toInt() - 1 : int.tryParse('$item') != null ? int.parse('$item') - 1 : -1;
        if (idx >= 0 && idx < contextEntries.length) {
          final e = contextEntries[idx];
          if (!citations.any((c) => c.entryId == e.id)) {
            citations.add(Citation(entryId: e.id, date: e.date, snippet: ''));
          }
        }
      }
    } else if (jsonMap['citations'] is List) {
      final parsed = ArchiveAnswer.fromJson(jsonMap);
      citations.addAll(parsed.citations);
    }

    return ArchiveAnswer(
      hasEnoughData: hasData,
      answer: cleanAnswer,
      citations: citations,
    );
  }

  static String _formatHumanDate(String isoDate, {bool isRu = true}) {
    final parts = isoDate.split('-');
    if (parts.length != 3) return isoDate;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null || month < 1 || month > 12) {
      return isoDate;
    }
    const monthsRu = [
      'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
      'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря',
    ];
    const monthsEn = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    final base = isRu
        ? '$day ${monthsRu[month - 1]}'
        : '${monthsEn[month - 1]} $day';
    return year == DateTime.now().year ? base : '$base $year';
  }

  static String _humanizeIsoDatesInText(String text, {bool isRu = true}) {
    return text.replaceAllMapped(
      RegExp(r'\b(\d{4}-\d{2}-\d{2})\b'),
      (m) => _formatHumanDate(m.group(1)!, isRu: isRu),
    );
  }

  /// Базовый вызов fllama с параметрами из models.json
  Future<String> _runInference({
    required String systemPrompt,
    required String userPrompt,
    required double temperature,
    int? maxTokensOverride,
    int? contextSizeOverride,
    void Function(String partial)? onToken,
  }) async {
    if (!await File(modelPath).exists()) {
      throw Exception('Файл модели не найден по пути: $modelPath');
    }

    final inf = manifest.inference;
    final isQwen3 = manifest.id.startsWith('qwen3');
    final request = OpenAiRequest(
      modelPath: modelPath,
      messages: [
        Message(Role.system, systemPrompt),
        Message(Role.user, userPrompt),
      ],
      contextSize:
          contextSizeOverride ?? (inf['context_size'] as num?)?.toInt() ?? 1536,
      maxTokens:
          maxTokensOverride ?? (inf['max_tokens'] as num?)?.toInt() ?? 320,
      temperature: temperature,
      topP: (inf['top_p'] as num?)?.toDouble() ?? 0.9,
      repeatPenalty: (inf['repeat_penalty'] as num?)?.toDouble() ?? 1.1,
      // На Android GPU-offload для 1.7B+ моделей часто вызывает сброс драйвера
      // (моргание экрана) и тормоза; CPU NEON/dotprod стабилен и быстр.
      numGpuLayers: Platform.isAndroid ? 0 : 99,
      enableThinking: isQwen3 ? false : null,
    );

    final inferenceRequest = FllamaInferenceRequest(
      contextSize: request.contextSize,
      input: '',
      maxTokens: request.maxTokens,
      modelPath: request.modelPath,
      numGpuLayers: request.numGpuLayers,
      // На Android ограничиваем потоки до 4, чтобы не душить UI/SurfaceFlinger
      // и не вызывать скачки частоты экрана 60↔120 Гц.
      numThreads: Platform.isAndroid ? 4 : -1,
      temperature: request.temperature,
      topP: request.topP,
      penaltyRepeat: request.repeatPenalty,
      openAiRequestJsonString: request.toJsonString(),
    );

    final completer = Completer<String>();
    String latestResponse = '';

    await fllamaInference(inferenceRequest, (response, responseJson, done, error) {
      if (error != null) {
        if (!completer.isCompleted) {
          completer.completeError(Exception(error.toString()));
        }
        return;
      }
      latestResponse = response;
      onToken?.call(response);

      if (done && !completer.isCompleted) {
        completer.complete(latestResponse);
      }
    });

    return completer.future;
  }

  /// Безопасное извлечение JSON
  Map<String, dynamic> _extractJsonMap(String raw) {
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');

    if (start == -1 || end == -1 || end <= start) {
      throw FormatException('Модель вернула ответ не в формате JSON:\n$raw');
    }

    final cleaned = raw.substring(start, end + 1);
    return jsonDecode(cleaned) as Map<String, dynamic>;
  }
}
