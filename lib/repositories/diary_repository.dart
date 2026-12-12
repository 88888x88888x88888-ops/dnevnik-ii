import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../services/local_llm_service.dart';

/// Полная модель записи дневника в БД
class DiaryEntry {
  final String id;
  final String date; // YYYY-MM-DD
  final String rawText;
  final String? summary;
  final List<String> tags;
  final String? mood;
  final List<String> followUpQuestions;
  final List<String> photoPaths;
  final int createdAt;
  final int updatedAt;

  const DiaryEntry({
    required this.id,
    required this.date,
    required this.rawText,
    this.summary,
    this.tags = const [],
    this.mood,
    this.followUpQuestions = const [],
    this.photoPaths = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  /// Извлекает ответы пользователя, сохранённые в формате `— <вопрос>\n<ответ>`.
  Map<String, List<String>> get followUpAnswers {
    final result = <String, List<String>>{};
    final blocks = rawText.split(RegExp(r'\n{2,}'));
    for (final block in blocks) {
      final trimmed = block.trim();
      if (!trimmed.startsWith('— ')) continue;
      final newlineIdx = trimmed.indexOf('\n');
      if (newlineIdx == -1) continue;
      final question = trimmed.substring(2, newlineIdx).trim();
      final answer = trimmed.substring(newlineIdx + 1).trim();
      if (question.isNotEmpty && answer.isNotEmpty) {
        result.putIfAbsent(question, () => []).add(answer);
      }
    }
    return result;
  }

  /// Основной авторский текст записи без технических блоков `— Вопрос\nОтвет`,
  /// которые отображаются отдельно прямо под соответствующим вопросом.
  String get bodyText {
    final knownQuestions = followUpQuestions.map((q) => q.trim()).toSet();
    final blocks = rawText.split(RegExp(r'\n{2,}'));
    final kept = <String>[];

    for (final block in blocks) {
      final trimmed = block.trim();
      if (trimmed.startsWith('— ')) {
        final newlineIdx = trimmed.indexOf('\n');
        if (newlineIdx != -1) {
          final q = trimmed.substring(2, newlineIdx).trim();
          if (knownQuestions.contains(q)) {
            continue;
          }
        }
      }
      if (trimmed.isNotEmpty) {
        kept.add(trimmed);
      }
    }
    return kept.isEmpty ? rawText : kept.join('\n\n');
  }

  bool get hasSpoilers => rawText.contains('||');

  DiaryEntryContext toArchiveContext() {
    final buffer = StringBuffer(rawText);
    if (mood != null && mood!.isNotEmpty) {
      buffer.write('\n[Настроение: $mood]');
    }
    if (tags.isNotEmpty) {
      buffer.write('\n[Теги: ${tags.join(', ')}]');
    }
    return DiaryEntryContext(
      id: id,
      date: date,
      text: buffer.toString(),
    );
  }

  String buildSearchIndex() {
    return [
      rawText,
      summary ?? '',
      mood ?? '',
      tags.join(' '),
    ].join(' ').toLowerCase();
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'date': date,
        'raw_text': rawText,
        'summary': summary,
        'tags': jsonEncode(tags),
        'mood': mood,
        'follow_up_questions': jsonEncode(followUpQuestions),
        'photo_paths': jsonEncode(photoPaths),
        'search_text': buildSearchIndex(),
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory DiaryEntry.fromMap(Map<String, Object?> map) {
    List<String> decodeList(Object? value) {
      if (value == null || value is! String || value.isEmpty) return [];
      return (jsonDecode(value) as List).map((e) => e.toString()).toList();
    }

    return DiaryEntry(
      id: map['id'] as String,
      date: map['date'] as String,
      rawText: map['raw_text'] as String,
      summary: map['summary'] as String?,
      tags: decodeList(map['tags']),
      mood: map['mood'] as String?,
      followUpQuestions: decodeList(map['follow_up_questions']),
      photoPaths: decodeList(map['photo_paths']),
      createdAt: map['created_at'] as int,
      updatedAt: map['updated_at'] as int,
    );
  }

  DiaryEntry copyWith({
    String? rawText,
    String? summary,
    List<String>? tags,
    String? mood,
    List<String>? followUpQuestions,
    List<String>? photoPaths,
    int? updatedAt,
  }) {
    return DiaryEntry(
      id: id,
      date: date,
      rawText: rawText ?? this.rawText,
      summary: summary ?? this.summary,
      tags: tags ?? this.tags,
      mood: mood ?? this.mood,
      followUpQuestions: followUpQuestions ?? this.followUpQuestions,
      photoPaths: photoPaths ?? this.photoPaths,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class DiaryRepository {
  static const _dbName = 'personal_diary.db';
  static const _dbVersion = 1;
  static const _table = 'entries';

  final _uuid = const Uuid();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDb();
    return _database!;
  }

  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);

    return openDatabase(
      fullPath,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_table (
            id TEXT PRIMARY KEY,
            date TEXT NOT NULL,
            raw_text TEXT NOT NULL,
            summary TEXT,
            tags TEXT NOT NULL,
            mood TEXT,
            follow_up_questions TEXT NOT NULL,
            photo_paths TEXT NOT NULL,
            search_text TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');

        await db.execute('CREATE INDEX idx_entries_date ON $_table(date DESC)');
      },
    );
  }

  Future<DiaryEntry> createEntry({
    required String date,
    required String rawText,
    List<String> photoPaths = const [],
  }) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;

    final entry = DiaryEntry(
      id: _uuid.v4(),
      date: date,
      rawText: rawText.trim(),
      photoPaths: photoPaths,
      createdAt: now,
      updatedAt: now,
    );

    await db.insert(_table, entry.toMap());
    return entry;
  }

  Future<DiaryEntry?> saveAnalysis(String entryId, EntryAnalysis analysis) async {
    final existing = await getById(entryId);
    if (existing == null) return null;

    final updated = existing.copyWith(
      summary: analysis.summary,
      tags: analysis.tags,
      mood: analysis.mood,
      followUpQuestions: analysis.followUpQuestions,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );

    final db = await database;
    await db.update(
      _table,
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [entryId],
    );
    return updated;
  }

  Future<DiaryEntry?> appendToEntry(String entryId, String addition) async {
    final existing = await getById(entryId);
    if (existing == null) return null;

    final updated = existing.copyWith(
      rawText: '${existing.rawText}\n\n${addition.trim()}',
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );

    final db = await database;
    await db.update(
      _table,
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [entryId],
    );
    return updated;
  }

  Future<DiaryEntry?> getById(String id) async {
    final db = await database;
    final rows = await db.query(
      _table,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DiaryEntry.fromMap(rows.first);
  }

  Future<List<DiaryEntry>> getFeed({int limit = 30, int offset = 0}) async {
    final db = await database;
    final rows = await db.query(
      _table,
      orderBy: 'date DESC, created_at DESC',
      limit: limit,
      offset: offset,
    );
    return rows.map(DiaryEntry.fromMap).toList();
  }

  Future<void> deleteEntry(String id) async {
    final db = await database;
    await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }

  /// Мгновенный локальный поиск по базе SQLite без ИИ (текст, теги, настроение, дата).
  Future<List<DiaryEntry>> searchEntriesByText(
    String query, {
    int limit = 50,
  }) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return getFeed(limit: limit);

    final db = await database;
    final pattern = '%$q%';
    final rows = await db.query(
      _table,
      where: 'search_text LIKE ? OR date LIKE ?',
      whereArgs: [pattern, pattern],
      orderBy: 'date DESC, created_at DESC',
      limit: limit,
    );
    return rows.map(DiaryEntry.fromMap).toList();
  }

  Future<List<DiaryEntryContext>> searchForArchive({
    String? query,
    String? dateFrom,
    String? dateTo,
    List<String> tags = const [],
    int limit = 15,
  }) async {
    final db = await database;
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    final inferredRange =
        (dateFrom == null && dateTo == null && query != null)
            ? _inferDateRangeFromQuery(query)
            : null;
    final effectiveFrom = dateFrom ?? inferredRange?.$1;
    final effectiveTo = dateTo ?? inferredRange?.$2;

    if (effectiveFrom != null && effectiveFrom.isNotEmpty) {
      whereClauses.add('date >= ?');
      whereArgs.add(effectiveFrom);
    }
    if (effectiveTo != null && effectiveTo.isNotEmpty) {
      whereClauses.add('date <= ?');
      whereArgs.add(effectiveTo);
    }

    if (tags.isNotEmpty) {
      final tagConditions = tags.map((_) => 'tags LIKE ?').join(' OR ');
      whereClauses.add('($tagConditions)');
      for (final tag in tags) {
        whereArgs.add('%"${tag.toLowerCase()}"%');
      }
    }

    final hasDateFilter = inferredRange != null;
    if (!hasDateFilter && query != null && query.trim().isNotEmpty) {
      final keywords = _extractKeywords(query);
      if (keywords.isNotEmpty) {
        final wordConditions =
            keywords.map((_) => 'search_text LIKE ?').join(' OR ');
        whereClauses.add('($wordConditions)');
        for (final word in keywords) {
          whereArgs.add('%$word%');
        }
      }
    }

    var rows = await db.query(
      _table,
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
      orderBy: 'date DESC, created_at DESC',
      limit: limit,
    );

    // Если поиск по буквальным словам ничего не нашёл (например, вопрос
    // общий или перефразирован) — передаём нейросети последние записи,
    // чтобы ИИ реально проанализировал дневник, а не сдавался заранее.
    if (rows.isEmpty && !hasDateFilter) {
      rows = await db.query(
        _table,
        orderBy: 'date DESC, created_at DESC',
        limit: limit,
      );
    }

    return rows
        .map((row) => DiaryEntry.fromMap(row).toArchiveContext())
        .toList();
  }

  (String, String)? _inferDateRangeFromQuery(String query) {
    final q = query.toLowerCase();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    String fmt(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    if (q.contains('позавчера')) {
      final d = today.subtract(const Duration(days: 2));
      return (fmt(d), fmt(d));
    }
    if (q.contains('вчера')) {
      final d = today.subtract(const Duration(days: 1));
      return (fmt(d), fmt(d));
    }
    if (q.contains('сегодня')) {
      return (fmt(today), fmt(today));
    }
    if (q.contains('прошлой неделе') || q.contains('прошлую неделю')) {
      final thisMonday = today.subtract(Duration(days: today.weekday - 1));
      final prevMonday = thisMonday.subtract(const Duration(days: 7));
      final prevSunday = thisMonday.subtract(const Duration(days: 1));
      return (fmt(prevMonday), fmt(prevSunday));
    }
    if (q.contains('этой неделе') || q.contains('эту неделю')) {
      final thisMonday = today.subtract(Duration(days: today.weekday - 1));
      return (fmt(thisMonday), fmt(today));
    }
    if (q.contains('прошлом месяце') || q.contains('прошлый месяц')) {
      final prevMonthStart = DateTime(today.year, today.month - 1, 1);
      final prevMonthEnd = DateTime(today.year, today.month, 0);
      return (fmt(prevMonthStart), fmt(prevMonthEnd));
    }
    if (q.contains('этом месяце') || q.contains('этот месяц')) {
      final monthStart = DateTime(today.year, today.month, 1);
      return (fmt(monthStart), fmt(today));
    }
    return null;
  }

  List<String> _extractKeywords(String input) {
    final stopWords = {
      'меня', 'тебя', 'было', 'были', 'когда', 'какие', 'какой',
      'прошлом', 'прошлой', 'этом', 'этой', 'если', 'хочу', 'чтобы',
      'писал', 'писала', 'записывал', 'записывала', 'расскажи', 'напомни',
      'вчера', 'сегодня', 'позавчера', 'неделе', 'месяце',
    };

    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 4 && !stopWords.contains(w))
        .toSet()
        .take(6)
        .toList();
  }
}
