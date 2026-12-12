import 'package:flutter/services.dart';
import 'model_manager_service.dart';

class DeviceSpecs {
  final int totalRamMb;
  final int freeStorageMb;
  final String cpuArch;
  final bool isArm64;

  const DeviceSpecs({
    required this.totalRamMb,
    required this.freeStorageMb,
    required this.cpuArch,
    required this.isArm64,
  });

  factory DeviceSpecs.fromMap(Map<Object?, Object?> map) {
    final arch = (map['cpuArch'] as String?) ?? 'unknown';
    return DeviceSpecs(
      totalRamMb: (map['totalRamMb'] as num?)?.toInt() ?? 0,
      freeStorageMb: (map['freeStorageMb'] as num?)?.toInt() ?? 0,
      cpuArch: arch,
      isArm64: (map['isArm64'] as bool?) ?? false,
    );
  }
}

class ModelRecommendation {
  final ModelManifest? recommended;
  final String? warning;

  const ModelRecommendation({this.recommended, this.warning});
}

class DeviceProfiler {
  static const _channel = MethodChannel('com.diary.app/device_profiler');

  Future<DeviceSpecs> getDeviceSpecs() async {
    final result = await _channel.invokeMethod<Map<Object?, Object?>>('getSpecs');
    if (result == null) {
      throw Exception('Не удалось получить характеристики устройства.');
    }
    return DeviceSpecs.fromMap(result);
  }

  ModelRecommendation recommendModel(
    List<ModelManifest> models,
    DeviceSpecs specs,
  ) {
    if (!specs.isArm64) {
      return const ModelRecommendation(
        warning:
            'Устройство не поддерживает 64-битную архитектуру (arm64). Локальный ИИ недоступен.',
      );
    }

    final ramCompatible = models
        .where((m) => specs.totalRamMb >= m.minRamMb)
        .toList()
      ..sort((a, b) => b.minRamMb.compareTo(a.minRamMb));

    if (ramCompatible.isEmpty) {
      return ModelRecommendation(
        warning:
            'Недостаточно ОЗУ (${specs.totalRamMb} МБ). Минимум для локального ИИ — 4 ГБ.',
      );
    }

    for (final model in ramCompatible) {
      if (specs.freeStorageMb >= model.minFreeStorageMb) {
        return ModelRecommendation(recommended: model);
      }
    }

    final lightest = ramCompatible.last;
    return ModelRecommendation(
      recommended: lightest,
      warning:
          'Недостаточно памяти на устройстве. Освободите минимум ${lightest.minFreeStorageMb} МБ.',
    );
  }
}
