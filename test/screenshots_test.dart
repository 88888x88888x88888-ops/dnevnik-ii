import 'dart:io';

import 'package:diary_app/l10n/app_strings.dart';
import 'package:diary_app/providers/diary_controller.dart';
import 'package:diary_app/repositories/diary_repository.dart';
import 'package:diary_app/screens/home_screen.dart';
import 'package:diary_app/services/local_llm_service.dart';
import 'package:diary_app/services/model_manager_service.dart';
import 'package:diary_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DemoDiaryController extends DiaryController {
  final DiaryState _initial;
  _DemoDiaryController(this._initial);

  @override
  DiaryState build() => _initial;
}

class _FixedLangNotifier extends AppLanguageNotifier {
  final AppLang _lang;
  _FixedLangNotifier(this._lang);

  @override
  AppLang build() => _lang;
}

class _FixedThemeNotifier extends ThemeModeNotifier {
  final ThemeMode _mode;
  _FixedThemeNotifier(this._mode);

  @override
  ThemeMode build() => _mode;
}

Future<void> _loadRealFonts() async {
  // Load MaterialIcons from Flutter SDK
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      r'C:\flutter';
  final candidates = [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    r'C:\src\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf',
    r'C:\Users\photo\development\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf',
    r'C:\Users\photo\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf',
  ];
  for (final path in candidates) {
    final f = File(path);
    if (f.existsSync()) {
      final loader = FontLoader('MaterialIcons');
      loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await loader.load();
      break;
    }
  }

  // Load Segoe UI as Roboto fallback for crisp Cyrillic + Latin rendering
  final regular = File(r'C:\Windows\Fonts\segoeui.ttf');
  final bold = File(r'C:\Windows\Fonts\segoeuib.ttf');
  if (regular.existsSync()) {
    for (final family in ['Roboto', 'Segoe UI']) {
      final loader = FontLoader(family);
      loader.addFont(
          Future.value(ByteData.sublistView(regular.readAsBytesSync())));
      if (bold.existsSync()) {
        loader.addFont(
            Future.value(ByteData.sublistView(bold.readAsBytesSync())));
      }
      await loader.load();
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await _loadRealFonts();
  });

  final demoLlm = LocalLLMService(
    manifest: ModelManagerService.defaultModels.first,
    modelPath: '/demo/gemma.gguf',
  );

  final now = DateTime.now();
  String isoOffset(int daysAgo) {
    final d = now.subtract(Duration(days: daysAgo));
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  final ruEntries = [
    DiaryEntry(
      id: 'demo-1',
      date: isoOffset(0),
      rawText:
          'Утром прогулялся по парку с кофе, воздух свежий и спокойный. Днём наконец закончил важную задачу и оставил ||маленькую личную заметку на будущее||.\n\n— Что больше всего порадовало сегодня?\nТихая прогулка без спешки и вкусный эспрессо.',
      tags: const ['прогулка', 'кофе', 'итоги'],
      mood: 'спокойный',
      followUpQuestions: const [
        'Что больше всего порадовало сегодня?',
        'Что хочется сохранить из этого дня?',
      ],
      createdAt: now.millisecondsSinceEpoch,
      updatedAt: now.millisecondsSinceEpoch,
    ),
    DiaryEntry(
      id: 'demo-2',
      date: isoOffset(1),
      rawText:
          'Вечером читал книгу у окна и набросал пару идей для поездки на выходные к морю.',
      tags: const ['книга', 'идеи', 'выходные'],
      mood: 'вдохновлённый',
      followUpQuestions: const ['Куда именно хочется поехать?'],
      createdAt: now.millisecondsSinceEpoch - 86400000,
      updatedAt: now.millisecondsSinceEpoch - 86400000,
    ),
  ];

  final enEntries = [
    DiaryEntry(
      id: 'demo-en-1',
      date: isoOffset(0),
      rawText:
          'Went for a morning walk in the park with coffee, crisp air and zero rush. Wrapped up a big milestone and saved a ||private personal note||.\n\n— What stood out the most today?\nA quiet morning walk before the city woke up.',
      tags: const ['walk', 'coffee', 'focus'],
      mood: 'calm',
      followUpQuestions: const [
        'What stood out the most today?',
      ],
      createdAt: now.millisecondsSinceEpoch,
      updatedAt: now.millisecondsSinceEpoch,
    ),
    DiaryEntry(
      id: 'demo-en-2',
      date: isoOffset(1),
      rawText:
          'Spent the evening reading by the window and sketching out ideas for a weekend trip.',
      tags: const ['reading', 'ideas', 'travel'],
      mood: 'inspired',
      followUpQuestions: const ['Which place are you thinking about?'],
      createdAt: now.millisecondsSinceEpoch - 86400000,
      updatedAt: now.millisecondsSinceEpoch - 86400000,
    ),
  ];

  Future<void> pumpScreen(
    WidgetTester tester, {
    required ThemeMode mode,
    required AppLang lang,
    required DiaryState state,
    int tapNavIndex = 0,
  }) async {
    tester.view.physicalSize = const Size(412 * 2, 860 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          diaryControllerProvider.overrideWith(() => _DemoDiaryController(state)),
          localLlmServiceProvider.overrideWith((ref) => demoLlm),
          appLanguageProvider.overrideWith(() => _FixedLangNotifier(lang)),
          themeModeProvider.overrideWith(() => _FixedThemeNotifier(mode)),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: mode,
          home: HomeScreen(onOpenModelManager: () {}),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    if (tapNavIndex > 0) {
      final s = S(lang);
      final label = tapNavIndex == 1 ? s.tabArchive : s.tabSettings;
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('render feed_light_ru', (tester) async {
    await pumpScreen(
      tester,
      mode: ThemeMode.light,
      lang: AppLang.ru,
      state: DiaryState(entries: ruEntries),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../assets/screenshots/feed_light_ru.png'),
    );
  });

  testWidgets('render feed_dark_ru', (tester) async {
    await pumpScreen(
      tester,
      mode: ThemeMode.dark,
      lang: AppLang.ru,
      state: DiaryState(entries: ruEntries),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../assets/screenshots/feed_dark_ru.png'),
    );
  });

  testWidgets('render archive_dark_ru', (tester) async {
    await pumpScreen(
      tester,
      mode: ThemeMode.dark,
      lang: AppLang.ru,
      tapNavIndex: 1,
      state: DiaryState(
        entries: ruEntries,
        lastArchiveAnswer: ArchiveAnswer(
          hasEnoughData: true,
          answer:
              'Вчера вечером ты читал книгу у окна и планировал поездку на выходные к морю, а сегодня утром спокойно прогулялся по парку с кофе.',
          citations: [
            Citation(entryId: 'demo-1', date: isoOffset(0), snippet: ''),
            Citation(entryId: 'demo-2', date: isoOffset(1), snippet: ''),
          ],
        ),
      ),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../assets/screenshots/archive_dark_ru.png'),
    );
  });

  testWidgets('render settings_light_ru', (tester) async {
    await pumpScreen(
      tester,
      mode: ThemeMode.light,
      lang: AppLang.ru,
      tapNavIndex: 2,
      state: DiaryState(entries: ruEntries),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../assets/screenshots/settings_light_ru.png'),
    );
  });

  testWidgets('render feed_dark_en', (tester) async {
    await pumpScreen(
      tester,
      mode: ThemeMode.dark,
      lang: AppLang.en,
      state: DiaryState(entries: enEntries),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../assets/screenshots/feed_dark_en.png'),
    );
  });
}
