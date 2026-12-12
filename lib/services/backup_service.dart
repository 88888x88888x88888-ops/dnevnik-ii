import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';

import '../repositories/diary_repository.dart';
import '../widgets/spoiler_text.dart';

class BackupService {
  static const _dbName = 'personal_diary.db';
  static const _photosFolder = 'diary_photos';

  final DiaryRepository _repository;

  BackupService(this._repository);

  /// 1. Создание ZIP-бэкапа и отправка в системное меню «Поделиться»
  Future<File> exportAndShareBackup() async {
    await _repository.close();

    final dbDir = await getDatabasesPath();
    final dbFile = File(p.join(dbDir, _dbName));
    final appDir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(appDir.path, _photosFolder));

    if (!await dbFile.exists()) {
      throw Exception('База данных дневника ещё не создана.');
    }

    final tempDir = await getTemporaryDirectory();
    final dateTag = DateTime.now().toIso8601String().substring(0, 10);
    final zipPath = p.join(tempDir.path, 'diary_backup_$dateTag.zip');

    final encoder = ZipFileEncoder();
    encoder.create(zipPath);

    await encoder.addFile(dbFile, _dbName);

    if (await photosDir.exists()) {
      await for (final entity in photosDir.list(recursive: false)) {
        if (entity is File) {
          final fileName = p.basename(entity.path);
          await encoder.addFile(entity, '$_photosFolder/$fileName');
        }
      }
    }

    encoder.close();

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(zipPath)],
        subject: 'Резервная копия личного дневника ($dateTag)',
      ),
    );

    return File(zipPath);
  }

  /// 2. Выбор ZIP-файла и полное восстановление дневника
  Future<bool> pickAndRestoreBackup() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );

    if (picked == null || picked.path == null) {
      return false;
    }

    final zipFile = File(picked.path!);
    await restoreFromZip(zipFile);
    return true;
  }

  Future<void> restoreFromZip(File zipFile) async {
    final inputStream = InputFileStream(zipFile.path);
    final archive = ZipDecoder().decodeStream(inputStream);

    final hasDb = archive.files.any((f) => f.isFile && f.name == _dbName);
    if (!hasDb) {
      inputStream.close();
      throw Exception('В выбранном архиве не найдена база данных дневника.');
    }

    await _repository.close();

    final dbDir = await getDatabasesPath();
    final targetDbPath = p.join(dbDir, _dbName);
    final appDir = await getApplicationDocumentsDirectory();
    final targetPhotosDir = Directory(p.join(appDir.path, _photosFolder));

    if (!await targetPhotosDir.exists()) {
      await targetPhotosDir.create(recursive: true);
    }

    for (final file in archive.files) {
      if (!file.isFile) continue;

      if (file.name == _dbName) {
        final outStream = OutputFileStream(targetDbPath);
        file.writeContent(outStream);
        outStream.close();
      } else if (file.name.startsWith('$_photosFolder/')) {
        final photoName = p.basename(file.name);
        if (photoName.isEmpty) continue;

        final targetPhotoPath = p.join(targetPhotosDir.path, photoName);
        final outStream = OutputFileStream(targetPhotoPath);
        file.writeContent(outStream);
        outStream.close();
      }
    }

    inputStream.close();

    await _remapPhotoPaths(targetPhotosDir.path);
  }

  Future<void> _remapPhotoPaths(String currentPhotosDir) async {
    final db = await _repository.database;
    final rows = await db.query('entries', columns: ['id', 'photo_paths']);

    final batch = db.batch();
    for (final row in rows) {
      final raw = row['photo_paths'] as String?;
      if (raw == null || raw.isEmpty || raw == '[]') continue;

      final paths = (jsonDecode(raw) as List).map((e) => e.toString()).toList();
      final remapped = paths.map((oldPath) {
        final hidden = isHiddenPhotoPath(oldPath);
        final fileName = p.basename(rawPhotoPath(oldPath));
        final joined = p.join(currentPhotosDir, fileName);
        return hidden ? '$kHiddenPhotoPrefix$joined' : joined;
      }).toList();

      batch.update(
        'entries',
        {'photo_paths': jsonEncode(remapped)},
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
    await batch.commit(noResult: true);
  }
}
