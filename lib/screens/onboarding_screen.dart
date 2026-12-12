import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_strings.dart';
import '../providers/diary_controller.dart';
import '../services/device_profiler.dart';
import '../services/local_llm_service.dart';
import '../services/model_manager_service.dart';
import '../theme/app_theme.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  final String manifestUrl;
  final VoidCallback onFinished;

  const OnboardingScreen({
    super.key,
    required this.manifestUrl,
    required this.onFinished,
  });

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _profiler = DeviceProfiler();
  late final ModelManagerService _modelManager;

  bool _isScanning = true;
  String? _initError;

  DeviceSpecs? _specs;
  List<ModelManifest> _models = [];
  Set<String> _installedIds = {};
  ModelRecommendation? _recommendation;
  ModelManifest? _selectedModel;

  bool _isDownloading = false;
  DownloadProgress? _progress;
  CancelToken? _cancelToken;
  String? _downloadError;

  @override
  void initState() {
    super.initState();
    _modelManager = ModelManagerService(manifestUrl: widget.manifestUrl);
    _scanAndFetchModels();
  }

  @override
  void dispose() {
    _cancelToken?.cancel('Screen disposed');
    super.dispose();
  }

  Future<void> _scanAndFetchModels() async {
    setState(() {
      _isScanning = true;
      _initError = null;
    });

    try {
      final results = await Future.wait([
        _profiler.getDeviceSpecs(),
        _modelManager.fetchAvailableModels(),
      ]);

      final specs = results[0] as DeviceSpecs;
      final models = results[1] as List<ModelManifest>;
      final installed = await _modelManager.getInstalledModelIds(models);
      final rec = _profiler.recommendModel(models, specs);
      final activeId = ref.read(localLlmServiceProvider)?.manifest.id;

      ModelManifest? initialSelected;
      if (activeId != null) {
        initialSelected = models.where((m) => m.id == activeId).firstOrNull;
      }
      initialSelected ??=
          rec.recommended ?? (models.isNotEmpty ? models.first : null);

      if (!mounted) return;
      setState(() {
        _specs = specs;
        _models = models;
        _installedIds = installed;
        _recommendation = rec;
        _selectedModel = initialSelected;
        _isScanning = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initError =
            'Не удалось проверить устройство или загрузить список моделей.\n$e';
        _isScanning = false;
      });
    }
  }

  Future<void> _activateOrDownload() async {
    final model = _selectedModel;
    if (model == null) return;

    // Если модель уже скачана — переключаемся мгновенно без повторной закачки
    if (_installedIds.contains(model.id) &&
        await _modelManager.isModelInstalled(model)) {
      final file = await _modelManager.getModelFile(model);
      ref.read(localLlmServiceProvider.notifier).state = LocalLLMService(
        manifest: model,
        modelPath: file.path,
      );
      if (!mounted) return;
      widget.onFinished();
      return;
    }

    _cancelToken = CancelToken();
    setState(() {
      _isDownloading = true;
      _downloadError = null;
      _progress = const DownloadProgress(
        stage: DownloadStage.downloading,
        progress: 0.0,
      );
    });

    try {
      final file = await _modelManager.downloadAndInstallModel(
        model,
        cancelToken: _cancelToken,
        onProgress: (prog) {
          if (!mounted) return;
          setState(() => _progress = prog);
        },
      );

      ref.read(localLlmServiceProvider.notifier).state = LocalLLMService(
        manifest: model,
        modelPath: file.path,
      );

      if (!mounted) return;
      widget.onFinished();
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        setState(() {
          _isDownloading = false;
          _progress = null;
        });
      } else {
        setState(() {
          _isDownloading = false;
          _downloadError =
              'Соединение прервалось. Скачанная часть сохранена — нажмите «Докачать модель», чтобы продолжить.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _downloadError = _humanizeDownloadError(e);
      });
    }
  }

  String _humanizeDownloadError(Object error) {
    final msg = error.toString();
    if (error is HttpException ||
        error is SocketException ||
        error is TimeoutException ||
        error is HandshakeException ||
        msg.contains('HttpConnection') ||
        msg.contains('Connection closed') ||
        msg.contains('SocketException') ||
        msg.contains('Failed host lookup')) {
      return 'Соединение прервалось во время загрузки. Скачанная часть сохранена — нажмите «Докачать модель», чтобы продолжить.';
    }
    if (msg.contains('SHA-256')) {
      return 'Файл повредился при передаче. Нажмите «Докачать модель», чтобы загрузить заново.';
    }
    if (msg.contains('No space left') || msg.contains('ENOSPC')) {
      return 'Недостаточно свободного места на телефоне. Освободите память и попробуйте снова.';
    }
    return 'Сбой загрузки модели. Проверьте интернет и нажмите «Докачать модель».';
  }

  void _cancelDownload() {
    _cancelToken?.cancel('Cancelled by user');
  }

  String _formatBytes(int bytes) {
    final gb = bytes / (1024 * 1024 * 1024);
    if (gb >= 1.0) return '${gb.toStringAsFixed(2)} ГБ';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(0)} МБ';
  }

  String _stageLabel(DownloadStage stage) {
    switch (stage) {
      case DownloadStage.downloading:
        return 'Скачивание весов модели...';
      case DownloadStage.merging:
        return 'Склейка частей файла...';
      case DownloadStage.verifying:
        return 'Проверка целостности SHA-256...';
      case DownloadStage.completed:
        return 'Готово! Запуск дневника...';
    }
  }

  Color _stageColor(AppPalette p, DownloadStage stage) {
    switch (stage) {
      case DownloadStage.downloading:
        return p.accentSky;
      case DownloadStage.merging:
        return p.accentCoral;
      case DownloadStage.verifying:
        return p.warningBorder;
      case DownloadStage.completed:
        return p.offlineAccent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final lang = ref.watch(appLanguageProvider);
    final s = S(lang);

    return PopScope(
      canPop: !_isDownloading,
      child: Scaffold(
        backgroundColor: p.scaffoldBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: p.offlineBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          color: p.offlineAccent,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '100% OFFLINE AI',
                          style: TextStyle(
                            color: p.offlineAccent,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: _isDownloading
                            ? null
                            : () => ref
                                .read(appLanguageProvider.notifier)
                                .setLang(
                                  lang == AppLang.ru ? AppLang.en : AppLang.ru,
                                ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: p.cardSurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: p.cardBorder),
                          ),
                          child: Text(
                            lang == AppLang.ru ? 'RU' : 'EN',
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      TextButton(
                        onPressed: _isDownloading ? null : widget.onFinished,
                        child: Text(
                          s.skip,
                          style: TextStyle(
                            color: _isDownloading
                                ? p.textSecondary.withValues(alpha: 0.4)
                                : p.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                s.onboardingTitle,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                s.onboardingSubtitle,
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: _isScanning
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: p.accentCoral),
                            const SizedBox(height: 16),
                            Text(
                              s.scanningDevice,
                              style: TextStyle(color: p.textSecondary),
                            ),
                          ],
                        ),
                      )
                    : _initError != null
                        ? _buildErrorState(p, s)
                        : SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_specs != null)
                                  _buildSpecsCard(p, s, _specs!),
                                const SizedBox(height: 16),
                                if (_recommendation?.warning != null)
                                  _buildWarningBanner(
                                    p,
                                    _recommendation!.warning!,
                                  ),
                                if (_models.isNotEmpty) ...[
                                  Text(
                                    s.chooseModel,
                                    style: TextStyle(
                                      color: p.textSecondary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  ..._models.map(
                                    (m) => _buildModelCard(
                                      p,
                                      s,
                                      m,
                                      isRecommended:
                                          _recommendation?.recommended?.id ==
                                              m.id,
                                      isSelected: _selectedModel?.id == m.id,
                                      isInstalled: _installedIds.contains(m.id),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
              ),
              if (!_isScanning && _initError == null) ...[
                const SizedBox(height: 12),
                if (_downloadError != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: p.danger.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: p.danger.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.wifi_off_rounded,
                          color: p.danger,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _downloadError!,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 13,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (_isDownloading && _progress != null)
                  _buildProgressSection(p, s, _progress!)
                else
                  _buildActionButton(p, s),
              ],
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildSpecsCard(AppPalette p, S s, DeviceSpecs specs) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.cardBorder),
        boxShadow: p.softShadow,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _specItem(
            p,
            Icons.memory,
            '${(specs.totalRamMb / 1024).toStringAsFixed(1)} GB',
            s.ramLabel,
            p.accentSky,
          ),
          _specItem(
            p,
            Icons.storage_outlined,
            '${(specs.freeStorageMb / 1024).toStringAsFixed(1)} GB',
            s.freeLabel,
            p.accentCoral,
          ),
          _specItem(
            p,
            Icons.developer_board,
            specs.isArm64 ? 'ARM64' : specs.cpuArch,
            s.cpuLabel,
            specs.isArm64 ? p.offlineAccent : p.danger,
          ),
        ],
      ),
    );
  }

  Widget _specItem(
    AppPalette p,
    IconData icon,
    String value,
    String label,
    Color accent,
  ) {
    return Column(
      children: [
        Icon(icon, color: accent, size: 20),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            color: p.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
        Text(
          label,
          style: TextStyle(color: p.textSecondary, fontSize: 11.5),
        ),
      ],
    );
  }

  Widget _buildWarningBanner(AppPalette p, String warning) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.warningBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.warningBorder.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: p.warningBorder, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              warning,
              style: TextStyle(color: p.warningText, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModelCard(
    AppPalette p,
    S s,
    ModelManifest model, {
    required bool isRecommended,
    required bool isSelected,
    required bool isInstalled,
  }) {
    return GestureDetector(
      onTap: _isDownloading ? null : () => setState(() => _selectedModel = model),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.cardSurface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected ? p.accentCoral : p.cardBorder,
            width: isSelected ? 1.8 : 1,
          ),
          boxShadow: p.softShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    model.name,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 15.5,
                    ),
                  ),
                ),
                if (isInstalled)
                  Container(
                    margin: const EdgeInsets.only(left: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: p.offlineBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      s.downloadedBadge,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: p.offlineAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (isRecommended)
                  Container(
                    margin: const EdgeInsets.only(left: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: p.moodBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      s.recommendedBadge,
                      style: TextStyle(
                        color: p.moodText,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              model.description,
              style: TextStyle(
                color: p.textSecondary,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Размер: ${_formatBytes(model.sizeBytes)} • v${model.version}',
              style: TextStyle(
                color: p.textSecondary.withValues(alpha: 0.75),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressSection(AppPalette p, S s, DownloadProgress progress) {
    final accent = _stageColor(p, progress.stage);
    final percent = (progress.progress * 100).clamp(0, 100).toStringAsFixed(0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
        boxShadow: p.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  _stageLabel(progress.stage),
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
              Text(
                '$percent%',
                style: TextStyle(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress.progress.clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: p.inputFill,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                progress.totalBytes > 0
                    ? '${_formatBytes(progress.downloadedBytes)} / ${_formatBytes(progress.totalBytes)}'
                    : s.preparingDownload,
                style: TextStyle(color: p.textSecondary, fontSize: 12),
              ),
              if (progress.stage == DownloadStage.downloading)
                GestureDetector(
                  onTap: _cancelDownload,
                  child: Text(
                    s.cancel,
                    style: TextStyle(
                      color: p.danger,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: p.warningBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: p.warningBorder.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: p.warningBorder,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.doNotCloseWarning,
                    style: TextStyle(
                      color: p.warningText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(AppPalette p, S s) {
    final model = _selectedModel;
    final canProceed = model != null && (_specs?.isArm64 ?? false);
    final isInstalled = model != null && _installedIds.contains(model.id);

    final label = model == null
        ? s.modelUnavailable
        : isInstalled
            ? s.selectInstalledBtn
            : _downloadError != null
                ? s.resumeDownloadBtn
                : s.downloadAndStart(_formatBytes(model.sizeBytes));

    return SizedBox(
      height: 52,
      child: ElevatedButton(
        onPressed: canProceed ? _activateOrDownload : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: p.accentCoral,
          foregroundColor: Colors.white,
          disabledBackgroundColor: p.cardBorder,
          disabledForegroundColor: p.textSecondary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
    );
  }

  Widget _buildErrorState(AppPalette p, S s) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: p.cardSurface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: p.cardBorder),
          boxShadow: p.softShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off_rounded, color: p.danger, size: 36),
            const SizedBox(height: 12),
            Text(
              _initError!,
              style: TextStyle(color: p.textSecondary, fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _scanAndFetchModels,
              style: ElevatedButton.styleFrom(
                backgroundColor: p.accentCoral,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(s.retry),
            ),
          ],
        ),
      ),
    );
  }
}
