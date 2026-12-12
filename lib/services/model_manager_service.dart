import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum DownloadStage { downloading, merging, verifying, completed }

class DownloadProgress {
  final DownloadStage stage;
  final double progress;
  final int downloadedBytes;
  final int totalBytes;

  const DownloadProgress({
    required this.stage,
    required this.progress,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
  });
}

class ModelPart {
  final String filename;
  final String url;
  final int sizeBytes;

  const ModelPart({
    required this.filename,
    required this.url,
    required this.sizeBytes,
  });

  factory ModelPart.fromJson(Map<String, dynamic> json) {
    return ModelPart(
      filename: json['filename'] as String,
      url: json['url'] as String,
      sizeBytes: (json['size_bytes'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'filename': filename,
        'url': url,
        'size_bytes': sizeBytes,
      };
}

class ModelManifest {
  final String id;
  final String tier;
  final String name;
  final String description;
  final String version;
  final int minRamMb;
  final int minFreeStorageMb;
  final int sizeBytes;
  final String sha256;
  final List<ModelPart> parts;
  final Map<String, dynamic> inference;

  const ModelManifest({
    required this.id,
    required this.tier,
    required this.name,
    required this.description,
    required this.version,
    required this.minRamMb,
    required this.minFreeStorageMb,
    required this.sizeBytes,
    required this.sha256,
    required this.parts,
    required this.inference,
  });

  factory ModelManifest.fromJson(Map<String, dynamic> json) {
    return ModelManifest(
      id: json['id'] as String,
      tier: (json['tier'] as String?) ?? 'standard',
      name: json['name'] as String,
      description: (json['description'] as String?) ?? '',
      version: (json['version'] as String?) ?? '1.0',
      minRamMb: (json['min_ram_mb'] as num).toInt(),
      minFreeStorageMb: (json['min_free_storage_mb'] as num).toInt(),
      sizeBytes: (json['size_bytes'] as num).toInt(),
      sha256: (json['sha256'] as String?) ?? '',
      parts: (json['parts'] as List)
          .map((e) => ModelPart.fromJson(e as Map<String, dynamic>))
          .toList(),
      inference: (json['inference'] as Map<String, dynamic>?) ?? {},
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'tier': tier,
        'name': name,
        'description': description,
        'version': version,
        'min_ram_mb': minRamMb,
        'min_free_storage_mb': minFreeStorageMb,
        'size_bytes': sizeBytes,
        'sha256': sha256,
        'parts': parts.map((p) => p.toJson()).toList(),
        'inference': inference,
      };
}

class ModelManagerService {
  final String manifestUrl;
  final Dio _dio;

  ModelManagerService({
    required this.manifestUrl,
    Dio? dio,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 20),
                receiveTimeout: const Duration(minutes: 10),
                followRedirects: true,
                maxRedirects: 10,
                headers: const {
                  'User-Agent': 'diary-app/1.0',
                },
              ),
            );

  /// Встроенный fallback-манифест с прямыми ссылками на Hugging Face
  static final List<ModelManifest> defaultModels = [
    ModelManifest(
      id: 'gemma3-1b-q4',
      tier: 'light',
      name: 'Gemma 3 1B (Лёгкая)',
      description: 'Быстрая модель для смартфонов с 4 ГБ ОЗУ.',
      version: '1.0',
      minRamMb: 3500,
      minFreeStorageMb: 1200,
      sizeBytes: 806058272,
      sha256:
          '8270790f3ab69fdfe860b7b64008d9a19986d8df7e407bb018184caa08798ebd',
      parts: const [
        ModelPart(
          filename: 'gemma-3-1b-it-Q4_K_M.gguf',
          url:
              'https://huggingface.co/unsloth/gemma-3-1b-it-GGUF/resolve/main/gemma-3-1b-it-Q4_K_M.gguf?download=true',
          sizeBytes: 806058272,
        ),
      ],
      inference: const {
        'context_size': 2048,
        'max_tokens': 512,
        'temperature_diary': 0.4,
        'temperature_archive': 0.15,
        'top_p': 0.9,
        'repeat_penalty': 1.1,
      },
    ),
    ModelManifest(
      id: 'qwen3-1.7b-q4',
      tier: 'optimal',
      name: 'Qwen 3 1.7B (Оптимальная)',
      description:
          'Высокое качество русского языка для смартфонов с 8–12 ГБ ОЗУ.',
      version: '1.0',
      minRamMb: 8500,
      minFreeStorageMb: 2000,
      sizeBytes: 1107409472,
      sha256:
          'b139949c5bd74937ad8ed8c8cf3d9ffb1e99c866c823204dc42c0d91fa181897',
      parts: const [
        ModelPart(
          filename: 'Qwen3-1.7B-Q4_K_M.gguf',
          url:
              'https://huggingface.co/unsloth/Qwen3-1.7B-GGUF/resolve/main/Qwen3-1.7B-Q4_K_M.gguf?download=true',
          sizeBytes: 1107409472,
        ),
      ],
      inference: const {
        'context_size': 2048,
        'max_tokens': 512,
        'temperature_diary': 0.4,
        'temperature_archive': 0.15,
        'top_p': 0.9,
        'repeat_penalty': 1.1,
      },
    ),
  ];

  /// Путь к локальному файлу модели
  Future<File> getModelFile(ModelManifest model) async {
    final appDir = await getApplicationDocumentsDirectory();
    final modelsDir = Directory(p.join(appDir.path, 'models'));
    return File(p.join(modelsDir.path, '${model.id}_v${model.version}.gguf'));
  }

  /// Быстрая проверка, скачана ли уже модель на устройство
  Future<bool> isModelInstalled(ModelManifest model) async {
    final file = await getModelFile(model);
    if (!await file.exists()) return false;
    final length = await file.length();
    if (model.sizeBytes > 0) {
      return length == model.sizeBytes;
    }
    return length > 0;
  }

  /// Возвращает ID всех уже скачанных моделей из списка
  Future<Set<String>> getInstalledModelIds(List<ModelManifest> models) async {
    final installed = <String>{};
    for (final model in models) {
      if (await isModelInstalled(model)) {
        installed.add(model.id);
      }
    }
    return installed;
  }

  /// Загрузка списка моделей из models.json (GitHub) с fallback на встроенный манифест Hugging Face
  Future<List<ModelManifest>> fetchAvailableModels() async {
    try {
      final response = await _dio.get<dynamic>(manifestUrl);
      final raw = response.data is String
          ? jsonDecode(response.data as String) as Map<String, dynamic>
          : response.data as Map<String, dynamic>;

      final list = (raw['models'] as List?) ?? [];
      final parsed = list
          .map((e) => ModelManifest.fromJson(e as Map<String, dynamic>))
          .toList();
      if (parsed.isNotEmpty) {
        return parsed;
      }
    } catch (_) {
      // Если GitHub-манифест недоступен, используем встроенный список Hugging Face
    }
    return List<ModelManifest>.from(defaultModels);
  }

  /// Скачивание (с поддержкой докачки Range), склейка частей и проверка SHA-256
  Future<File> downloadAndInstallModel(
    ModelManifest model, {
    CancelToken? cancelToken,
    void Function(DownloadProgress progress)? onProgress,
  }) async {
    final appDir = await getApplicationDocumentsDirectory();
    final modelsDir = Directory(p.join(appDir.path, 'models'));
    if (!await modelsDir.exists()) {
      await modelsDir.create(recursive: true);
    }

    final finalFile = File(p.join(modelsDir.path, '${model.id}_v${model.version}.gguf'));

    // Если файл уже скачан и размер совпадает — сразу возвращаем его без повторного скачивания
    if (await isModelInstalled(model)) {
      onProgress?.call(DownloadProgress(
        stage: DownloadStage.completed,
        progress: 1.0,
        downloadedBytes: model.sizeBytes,
        totalBytes: model.sizeBytes,
      ));
      return finalFile;
    }

    final partFiles = <File>[];
    int completedPartsBytes = 0;

    // 1. Скачивание всех частей с поддержкой докачки
    for (final part in model.parts) {
      final partFile = File(p.join(modelsDir.path, '${part.filename}.part'));
      partFiles.add(partFile);

      int existingBytes = await partFile.exists() ? await partFile.length() : 0;

      if (existingBytes < part.sizeBytes) {
        final response = await _dio.get<ResponseBody>(
          part.url,
          cancelToken: cancelToken,
          options: Options(
            responseType: ResponseType.stream,
            headers: existingBytes > 0 ? {'Range': 'bytes=$existingBytes-'} : null,
          ),
        );

        final isResuming = existingBytes > 0 && response.statusCode == 206;
        final sink = partFile.openWrite(
          mode: isResuming ? FileMode.append : FileMode.write,
        );
        if (!isResuming) existingBytes = 0;

        int receivedForPart = existingBytes;
        try {
          await for (final chunk in response.data!.stream) {
            if (cancelToken?.isCancelled ?? false) {
              throw DioException(
                requestOptions: RequestOptions(path: part.url),
                type: DioExceptionType.cancel,
              );
            }
            sink.add(chunk);
            receivedForPart += chunk.length;

            final totalDownloaded = completedPartsBytes + receivedForPart;
            onProgress?.call(DownloadProgress(
              stage: DownloadStage.downloading,
              progress: model.sizeBytes > 0
                  ? (totalDownloaded / model.sizeBytes).clamp(0.0, 1.0)
                  : 0.0,
              downloadedBytes: totalDownloaded,
              totalBytes: model.sizeBytes,
            ));
          }
        } finally {
          await sink.flush();
          await sink.close();
        }
      }

      completedPartsBytes += part.sizeBytes;
    }

    // 2. Склейка частей в один .gguf
    onProgress?.call(DownloadProgress(
      stage: DownloadStage.merging,
      progress: 0.0,
      downloadedBytes: model.sizeBytes,
      totalBytes: model.sizeBytes,
    ));

    if (partFiles.length == 1) {
      await partFiles.first.rename(finalFile.path);
    } else {
      final outSink = finalFile.openWrite(mode: FileMode.write);
      int mergedBytes = 0;
      try {
        for (final pf in partFiles) {
          await for (final chunk in pf.openRead()) {
            outSink.add(chunk);
            mergedBytes += chunk.length;
            onProgress?.call(DownloadProgress(
              stage: DownloadStage.merging,
              progress: model.sizeBytes > 0
                  ? (mergedBytes / model.sizeBytes).clamp(0.0, 1.0)
                  : 0.0,
              downloadedBytes: mergedBytes,
              totalBytes: model.sizeBytes,
            ));
          }
        }
      } finally {
        await outSink.flush();
        await outSink.close();
      }
      for (final pf in partFiles) {
        if (await pf.exists()) await pf.delete();
      }
    }

    // 3. Проверка SHA-256 с реальным прогрессом от 0% до 100%
    onProgress?.call(DownloadProgress(
      stage: DownloadStage.verifying,
      progress: 0.0,
      downloadedBytes: 0,
      totalBytes: model.sizeBytes,
    ));

    final isValid = await _verifySha256(
      finalFile,
      model.sha256,
      onProgress: (processed, total) {
        onProgress?.call(DownloadProgress(
          stage: DownloadStage.verifying,
          progress: total > 0 ? (processed / total).clamp(0.0, 1.0) : 1.0,
          downloadedBytes: processed,
          totalBytes: total,
        ));
      },
    );
    if (!isValid) {
      if (await finalFile.exists()) await finalFile.delete();
      throw Exception('Ошибка проверки целостности SHA-256. Попробуйте скачать модель заново.');
    }

    onProgress?.call(DownloadProgress(
      stage: DownloadStage.completed,
      progress: 1.0,
      downloadedBytes: model.sizeBytes,
      totalBytes: model.sizeBytes,
    ));

    return finalFile;
  }

  Future<bool> _verifySha256(
    File file,
    String expectedSha256, {
    void Function(int processedBytes, int totalBytes)? onProgress,
  }) async {
    if (expectedSha256.trim().isEmpty) return true;

    final totalBytes = await file.length();
    final digestSink = _SingleDigestSink();
    final inputSink = sha256.startChunkedConversion(digestSink);

    int processed = 0;
    int lastReportedPercent = -1;

    await for (final chunk in file.openRead()) {
      inputSink.add(chunk);
      processed += chunk.length;

      if (onProgress != null && totalBytes > 0) {
        final percent = ((processed * 100) ~/ totalBytes).clamp(0, 100);
        if (percent != lastReportedPercent) {
          lastReportedPercent = percent;
          onProgress(processed, totalBytes);
          // Даём UI-циклу отрисовать обновлённый прогресс
          await Future<void>.delayed(Duration.zero);
        }
      }
    }

    inputSink.close();
    final digest = digestSink.value;
    if (digest == null) return false;
    return digest.toString().toLowerCase() == expectedSha256.trim().toLowerCase();
  }
}

class _SingleDigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}
