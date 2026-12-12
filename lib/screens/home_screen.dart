import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_strings.dart';
import '../providers/diary_controller.dart';
import '../repositories/diary_repository.dart';
import '../services/app_update_service.dart';
import '../services/backup_service.dart';
import '../theme/app_theme.dart';
import '../widgets/archive_tab.dart';
import '../widgets/create_entry_sheet.dart';
import '../widgets/diary_entry_card.dart';
import '../widgets/floating_glass_dock.dart';
import '../widgets/glass_container.dart';
import '../widgets/monthly_calendar_sheet.dart';
import '../widgets/photo_viewer_screen.dart';
import '../widgets/quick_capture_row.dart';
import '../widgets/settings_tab.dart';
import '../widgets/spoiler_text.dart';
import '../widgets/week_calendar_bar.dart';

class HomeScreen extends ConsumerStatefulWidget {
  final VoidCallback onOpenModelManager;

  const HomeScreen({
    super.key,
    required this.onOpenModelManager,
  });

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _currentIndex = 0;
  String? _selectedDate;
  bool _isSearching = false;
  List<DiaryEntry>? _searchResults;
  AppUpdateInfo? _weeklyUpdate;
  final _updateService = AppUpdateService();
  final _searchController = TextEditingController();
  final _archiveController = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(seconds: 2), _checkWeeklyUpdate);
  }

  Future<void> _checkWeeklyUpdate() async {
    final info = await _updateService.checkWeeklyIfOnWifi();
    if (mounted && info != null && info.hasUpdate) {
      setState(() => _weeklyUpdate = info);
    }
  }

  Future<void> _launchUpdateDownload(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _archiveController.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _isSearching = !_isSearching;
      if (!_isSearching) {
        _searchController.clear();
        _searchResults = null;
      }
    });
  }

  Future<void> _runLocalSearch(String query) async {
    if (query.trim().isEmpty) {
      if (mounted) setState(() => _searchResults = null);
      return;
    }
    final repo = ref.read(diaryRepositoryProvider);
    final results = await repo.searchEntriesByText(query);
    if (mounted && _isSearching && _searchController.text == query) {
      setState(() => _searchResults = results);
    }
  }

  void _openPhotoViewer(List<String> paths, int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PhotoViewerScreen(
          photoPaths: paths,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  void _openMonthlyCalendar(Set<String> datesWithEntries) {
    final p = context.palette;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => MonthlyCalendarSheet(
        selectedDate: _selectedDate,
        datesWithEntries: datesWithEntries,
        onSelectDate: (date) {
          setState(() {
            _selectedDate = date;
            _currentIndex = 0;
          });
        },
      ),
    );
  }

  void _showCreateEntrySheet({
    bool autoStartDictation = false,
    ImageSource? autoPickSource,
  }) {
    final p = context.palette;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CreateEntrySheet(
        autoStartDictation: autoStartDictation,
        autoPickSource: autoPickSource,
        initialDate: _selectedDate,
      ),
    );
  }

  Future<bool> _confirmAndDeleteEntry(DiaryEntry entry) async {
    final t = context.tokens;
    final p = context.palette;
    final s = S(ref.read(appLanguageProvider));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: t.borderSubtle),
        ),
        title: Text(
          s.deleteTitle,
          style: TextStyle(
            color: t.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          s.deleteConfirm(entry.date),
          style: TextStyle(color: t.textSecondary, fontSize: 14, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel, style: TextStyle(color: t.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: t.statusError,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(s.delete),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(diaryControllerProvider.notifier).deleteEntry(entry.id);
      return true;
    }
    return false;
  }

  Future<void> _openEntryById(String entryId) async {
    final repo = ref.read(diaryRepositoryProvider);
    final entry = await repo.getById(entryId);
    if (!mounted || entry == null) return;

    final t = context.tokens;
    final p = context.palette;
    final s = S(ref.read(appLanguageProvider));
    final answersMap = entry.followUpAnswers;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.4,
        maxChildSize: 0.94,
        expand: false,
        builder: (_, scrollCtrl) => SingleChildScrollView(
          controller: scrollCtrl,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: t.borderSubtle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.formatHumanDate(entry.date),
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (entry.mood != null && entry.mood!.isNotEmpty)
                    DiaryMoodBadge(mood: entry.mood!),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: s.deleteEntry,
                    onPressed: () async {
                      final deleted = await _confirmAndDeleteEntry(entry);
                      if (deleted && ctx.mounted) {
                        Navigator.of(ctx).pop();
                      }
                    },
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: t.statusError,
                      size: 21,
                    ),
                  ),
                ],
              ),
              if (entry.photoPaths.isNotEmpty) ...[
                const SizedBox(height: 16),
                BentoPhotoGrid(
                  photoPaths: entry.photoPaths,
                  onPhotoTap: _openPhotoViewer,
                ),
              ],
              const SizedBox(height: 16),
              SpoilerText(
                entry.bodyText,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 15.5,
                  height: 1.55,
                ),
              ),
              if (entry.tags.isNotEmpty) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: entry.tags.map((tag) => DiaryTagPill(tag: tag)).toList(),
                ),
              ],
              if (entry.followUpQuestions.isNotEmpty) ...[
                const SizedBox(height: 18),
                ...entry.followUpQuestions.map((q) {
                  final answers = answersMap[q.trim()] ?? const [];
                  final hasAnswers = answers.isNotEmpty;
                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: hasAnswers
                          ? t.aiBlockAnswerBg
                          : t.aiBlockQuestionBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: t.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.reply_rounded,
                              color: t.accentCoralStart,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                q,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (hasAnswers) ...[
                          const SizedBox(height: 8),
                          ...answers.map(
                            (ans) => Padding(
                              padding: const EdgeInsets.only(top: 4),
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
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showFollowUpDialog(DiaryEntry entry, String question) {
    final answerCtrl = TextEditingController();
    final t = context.tokens;
    final p = context.palette;
    final s = S(ref.read(appLanguageProvider));

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: t.borderSubtle),
        ),
        title: Text(
          question,
          style: TextStyle(
            color: t.textPrimary,
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            TextField(
              controller: answerCtrl,
              autofocus: true,
              maxLines: 4,
              style: TextStyle(color: t.textPrimary, fontSize: 14.5),
              decoration: InputDecoration(
                hintText: s.answerHint,
                hintStyle: TextStyle(color: t.textSecondary),
                filled: true,
                fillColor: t.surfaceSubtle,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: t.borderSubtle),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: t.accentCoralStart),
                ),
              ),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () => wrapSelectionWithSpoiler(answerCtrl),
              icon: Icon(
                Icons.visibility_off_outlined,
                size: 16,
                color: t.textSecondary,
              ),
              label: Text(
                s.hideTextBtn,
                style: TextStyle(color: t.textSecondary, fontSize: 12.5),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel, style: TextStyle(color: t.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              final ans = answerCtrl.text.trim();
              if (ans.isEmpty) return;
              Navigator.pop(ctx);
              ref.read(diaryControllerProvider.notifier).answerFollowUp(
                    entryId: entry.id,
                    question: question,
                    answerText: ans,
                  );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: t.accentCoralStart,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(s.appendBtn),
          ),
        ],
      ),
    );
  }

  void _submitArchiveQuestion() {
    final q = _archiveController.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    ref.read(diaryControllerProvider.notifier).askArchive(question: q);
  }

  Future<void> _exportBackup() async {
    try {
      final service = BackupService(ref.read(diaryRepositoryProvider));
      await service.exportAndShareBackup();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка экспорта: $e')),
      );
    }
  }

  Future<void> _restoreBackup() async {
    try {
      final service = BackupService(ref.read(diaryRepositoryProvider));
      final ok = await service.pickAndRestoreBackup();
      if (ok && mounted) {
        await ref.read(diaryControllerProvider.notifier).loadFeed();
        if (!mounted) return;
        final s = S(ref.read(appLanguageProvider));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.backupRestored)),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка восстановления: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final s = ref.s;
    final state = ref.watch(diaryControllerProvider);
    final llm = ref.watch(localLlmServiceProvider);
    final datesWithEntries = state.entries.map((e) => e.date).toSet();

    return Scaffold(
      backgroundColor: t.bgPrimary,
      body: Stack(
        children: [
          const AmbientBackgroundGlow(),
          SafeArea(
            bottom: false,
            child: IndexedStack(
              index: _currentIndex,
              children: [
                _buildFeedTab(t, s, state, datesWithEntries),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSimpleTabHeader(t, s.tabArchive),
                    Expanded(
                      child: ArchiveTab(
                        controller: _archiveController,
                        state: state,
                        onSubmit: _submitArchiveQuestion,
                        onOpenEntry: _openEntryById,
                        onDismissAnswer: () => ref
                            .read(diaryControllerProvider.notifier)
                            .dismissArchiveAnswer(),
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSimpleTabHeader(t, s.tabSettings),
                    Expanded(
                      child: SettingsTab(
                        llm: llm,
                        onOpenModelManager: widget.onOpenModelManager,
                        onExportBackup: _exportBackup,
                        onRestoreBackup: _restoreBackup,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: FloatingGlassBottomDock(
              currentIndex: _currentIndex,
              hasActiveDateFilter: _selectedDate != null,
              onSelectTab: (i) => setState(() => _currentIndex = i),
              onCalendarTap: () => _openMonthlyCalendar(datesWithEntries),
              onAddTap: () => _showCreateEntrySheet(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleTabHeader(DiaryTokens t, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Text(
        title,
        style: TextStyle(
          color: t.textPrimary,
          fontSize: 26,
          fontWeight: FontWeight.w700,
          height: 1.2,
        ),
      ),
    );
  }

  Widget _buildFeedTab(
    DiaryTokens t,
    S s,
    DiaryState state,
    Set<String> datesWithEntries,
  ) {
    final baseEntries = _isSearching && _searchResults != null
        ? _searchResults!
        : state.entries;
    final filteredEntries = _selectedDate == null
        ? baseEntries
        : baseEntries.where((e) => e.date == _selectedDate).toList();

    final themeIcon = Icons.brightness_6_outlined;

    return CustomScrollView(
      slivers: [
        // 1. Шапка: «Сегодня» + дата, справа ThemeToggleButton и SearchButton
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.today,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.formatTodaySubtitle(DateTime.now()),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textSecondary,
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                PressableScale(
                  onTap: () =>
                      ref.read(themeModeProvider.notifier).cycleThemeMode(),
                  child: GlassContainer(
                    width: 44,
                    height: 44,
                    borderRadius: 14,
                    child: Icon(themeIcon, color: t.textPrimary, size: 21),
                  ),
                ),
                const SizedBox(width: 8),
                PressableScale(
                  onTap: _toggleSearch,
                  child: GlassContainer(
                    width: 44,
                    height: 44,
                    borderRadius: 14,
                    borderColor: _isSearching
                        ? t.accentCoralStart.withValues(alpha: 0.6)
                        : t.borderSubtle,
                    child: Icon(
                      _isSearching ? Icons.close_rounded : Icons.search_rounded,
                      color: _isSearching ? t.accentCoralStart : t.textPrimary,
                      size: 22,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Строка мгновенного локального поиска по базе SQLite (без ИИ)
        if (_isSearching)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: GlassContainer(
                borderRadius: 16,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                borderColor: t.accentCoralStart.withValues(alpha: 0.45),
                child: Row(
                  children: [
                    Icon(
                      Icons.search_rounded,
                      color: t.textSecondary,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        autofocus: true,
                        onChanged: _runLocalSearch,
                        style: TextStyle(color: t.textPrimary, fontSize: 15),
                        decoration: InputDecoration(
                          hintText: s.searchHint,
                          hintStyle: TextStyle(color: t.textSecondary),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    if (_searchController.text.isNotEmpty)
                      IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchResults = null);
                        },
                        icon: Icon(
                          Icons.cancel_rounded,
                          color: t.textSecondary,
                          size: 18,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ),
            ),
          ),

        // Баннер доступного обновления (раз в неделю при наличии Wi-Fi)
        if (_weeklyUpdate != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: GlassContainer(
                borderRadius: 16,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                borderColor: t.accentCoralStart.withValues(alpha: 0.45),
                child: Row(
                  children: [
                    Icon(
                      Icons.system_update_rounded,
                      color: t.accentCoralStart,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.updateBannerTitle(_weeklyUpdate!.latestVersion),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            s.updateBannerSubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () =>
                          _launchUpdateDownload(_weeklyUpdate!.downloadUrl),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        s.updateBannerAction,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: t.accentCoralStart,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () async {
                        final ver = _weeklyUpdate!.latestVersion;
                        setState(() => _weeklyUpdate = null);
                        await _updateService.dismissUpdateVersion(ver);
                      },
                      icon: Icon(
                        Icons.close_rounded,
                        color: t.textSecondary,
                        size: 18,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
            ),
          ),

        // Неблокирующий баннер ошибок сверху
        if (state.errorMessage != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: t.statusError.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: t.statusError.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline_rounded,
                        color: t.statusError, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        state.errorMessage!,
                        style: TextStyle(color: t.textPrimary, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // 2. Недельная лента календаря в стеклянной капсуле
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: WeekCalendarBar(
              selectedDate: _selectedDate,
              datesWithEntries: datesWithEntries,
              onSelectDate: (d) => setState(() => _selectedDate = d),
            ),
          ),
        ),

        // 3. Панель быстрого ввода (4 кнопки)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: QuickCaptureRow(
              onDictate: () =>
                  _showCreateEntrySheet(autoStartDictation: true),
              onPhoto: () =>
                  _showCreateEntrySheet(autoPickSource: ImageSource.gallery),
              onCamera: () =>
                  _showCreateEntrySheet(autoPickSource: ImageSource.camera),
              onText: () => _showCreateEntrySheet(),
            ),
          ),
        ),

        // 4. Лента записей (Loading / Empty / Populated)
        if (state.isLoadingFeed)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
            sliver: SliverList.separated(
              itemCount: 2,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, __) => const DiarySkeletonCard(),
            ),
          )
        else if (filteredEntries.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
            sliver: SliverToBoxAdapter(
              child: GlassContainer(
                borderRadius: 20,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_stories_outlined,
                      color: t.accentCoralStart,
                      size: 34,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _isSearching && _searchController.text.trim().isNotEmpty
                          ? s.searchEmpty
                          : _selectedDate == null
                              ? s.emptyGlassTitle
                              : s.emptyForDate(_selectedDate!),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.emptyGlassSubtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                    if (_selectedDate != null) ...[
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => setState(() => _selectedDate = null),
                        child: Text(
                          s.showAllFeed,
                          style: TextStyle(
                            color: t.accentCoralStart,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
            sliver: SliverList.separated(
              itemCount: filteredEntries.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, index) {
                final entry = filteredEntries[index];
                final isAnalyzing =
                    state.analyzingEntryIds.contains(entry.id);
                return DiaryEntryCard(
                  entry: entry,
                  isAnalyzing: isAnalyzing,
                  onTap: () => _openEntryById(entry.id),
                  onDelete: () => _confirmAndDeleteEntry(entry),
                  onPhotoTap: _openPhotoViewer,
                  onQuestionTap: _showFollowUpDialog,
                );
              },
            ),
          ),
      ],
    );
  }
}
