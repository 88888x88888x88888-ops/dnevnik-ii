import 'dart:convert';
import 'dart:io';

import 'package:fllama_cpp/fllama_cpp.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'providers/diary_controller.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/local_llm_service.dart';
import 'services/model_manager_service.dart';
import 'theme/app_theme.dart';

const String kManifestUrl =
    'https://raw.githubusercontent.com/88888x88888x88888-ops/diary-models/main/models.json';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Запрещаем fllama загружать Vulkan GPU-бэкенд на Android до первого вызова,
  // чтобы избежать конфликта с Vulkan-рендерером Flutter и моргания экрана.
  if (Platform.isAndroid) {
    try {
      fllamaSetGpuAllowed(false);
    } catch (_) {}
  }
  runApp(
    const ProviderScope(
      child: DiaryApp(),
    ),
  );
}

class DiaryApp extends ConsumerWidget {
  const DiaryApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'Дневник ИИ',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      themeAnimationDuration: const Duration(milliseconds: 250),
      themeAnimationCurve: Curves.easeOut,
      home: const _AppBootstrap(),
    );
  }
}

/// Экран инициализации: проверяет локальную модель и выбирает стартовый экран
class _AppBootstrap extends ConsumerStatefulWidget {
  const _AppBootstrap();

  @override
  ConsumerState<_AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends ConsumerState<_AppBootstrap> {
  static const _kOnboardingDone = 'onboarding_done';
  static const _kModelPath = 'active_model_path';
  static const _kModelMeta = 'active_model_meta';

  bool _isBootstrapping = true;
  bool _showHome = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  /// Восстановление установленной модели полностью в офлайне
  Future<void> _bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    final onboardingDone = prefs.getBool(_kOnboardingDone) ?? false;
    final savedPath = prefs.getString(_kModelPath);
    final savedMeta = prefs.getString(_kModelMeta);

    if (savedPath != null &&
        savedMeta != null &&
        await File(savedPath).exists()) {
      try {
        final jsonMap = jsonDecode(savedMeta) as Map<String, dynamic>;
        final manifest = ModelManifest.fromJson(jsonMap);

        ref.read(localLlmServiceProvider.notifier).state = LocalLLMService(
          manifest: manifest,
          modelPath: savedPath,
        );
      } catch (_) {
        await prefs.remove(_kModelPath);
        await prefs.remove(_kModelMeta);
      }
    }

    if (!mounted) return;
    setState(() {
      _showHome = onboardingDone;
      _isBootstrapping = false;
    });
  }

  /// Сохранение выбранной модели после онбординга или смены модели
  Future<void> _persistActiveModel() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOnboardingDone, true);

    final llm = ref.read(localLlmServiceProvider);
    if (llm != null) {
      await prefs.setString(_kModelPath, llm.modelPath);
      await prefs.setString(_kModelMeta, jsonEncode(llm.manifest.toJson()));
    }
  }

  void _openModelManager() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => OnboardingScreen(
          manifestUrl: kManifestUrl,
          onFinished: () async {
            await _persistActiveModel();
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    if (_isBootstrapping) {
      return Scaffold(
        backgroundColor: p.scaffoldBg,
        body: Center(
          child: CircularProgressIndicator(color: p.accentCoral),
        ),
      );
    }

    if (!_showHome) {
      return OnboardingScreen(
        manifestUrl: kManifestUrl,
        onFinished: () async {
          await _persistActiveModel();
          if (!mounted) return;
          setState(() => _showHome = true);
        },
      );
    }

    return HomeScreen(
      onOpenModelManager: _openModelManager,
    );
  }
}
