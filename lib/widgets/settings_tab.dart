import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_strings.dart';
import '../services/app_update_service.dart';
import '../services/local_llm_service.dart';
import '../theme/app_theme.dart';

class SettingsTab extends ConsumerStatefulWidget {
  final LocalLLMService? llm;
  final VoidCallback onOpenModelManager;
  final VoidCallback onExportBackup;
  final VoidCallback onRestoreBackup;

  const SettingsTab({
    super.key,
    required this.llm,
    required this.onOpenModelManager,
    required this.onExportBackup,
    required this.onRestoreBackup,
  });

  @override
  ConsumerState<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends ConsumerState<SettingsTab> {
  final _updateService = AppUpdateService();
  bool _checkingUpdate = false;
  AppUpdateInfo? _updateInfo;
  String? _updateError;

  Future<void> _checkUpdates() async {
    setState(() {
      _checkingUpdate = true;
      _updateError = null;
    });
    try {
      final info = await _updateService.checkForUpdate();
      if (!mounted) return;
      setState(() {
        _updateInfo = info;
        _checkingUpdate = false;
      });
    } catch (_) {
      if (!mounted) return;
      final s = S(ref.read(appLanguageProvider));
      setState(() {
        _checkingUpdate = false;
        _updateError = s.updateError;
      });
    }
  }

  Future<void> _downloadUpdate(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final themeMode = ref.watch(themeModeProvider);
    final lang = ref.watch(appLanguageProvider);
    final s = S(lang);
    final llm = widget.llm;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
      children: [
        _card(
          p,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(p, s.appearance),
              const SizedBox(height: 12),
              _buildThemeSwitcher(p, ref, themeMode, s),
              const SizedBox(height: 16),
              _sectionTitle(p, s.language),
              const SizedBox(height: 10),
              _buildLangSwitcher(p, ref, lang),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _card(
          p,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(p, s.localAi),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    llm != null ? Icons.check_circle_rounded : Icons.error_outline,
                    color: llm != null ? p.offlineAccent : p.accentCoral,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      llm != null
                          ? '${llm.manifest.name} (v${llm.manifest.version})'
                          : s.modelNotInstalled,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton(
                  onPressed: widget.onOpenModelManager,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.accentCoral,
                    side: BorderSide(color: p.accentCoral),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    llm != null ? s.changeModel : s.downloadModel,
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _card(
          p,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(p, s.backupTitle),
              const SizedBox(height: 8),
              Text(
                s.backupDesc,
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: widget.onExportBackup,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.offlineAccent,
                        side: BorderSide(color: p.offlineAccent),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.upload_file_outlined, size: 18),
                            const SizedBox(width: 6),
                            Text(
                              s.createBackup,
                              maxLines: 1,
                              softWrap: false,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: widget.onRestoreBackup,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.accentSky,
                        side: BorderSide(color: p.accentSky),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.restore_rounded, size: 18),
                            const SizedBox(width: 6),
                            Text(
                              s.restoreBackup,
                              maxLines: 1,
                              softWrap: false,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _buildUpdateCard(p, s),
      ],
    );
  }

  Widget _buildThemeSwitcher(
    AppPalette p,
    WidgetRef ref,
    ThemeMode current,
    S s,
  ) {
    final items = [
      (ThemeMode.system, Icons.brightness_auto_outlined, s.themeAuto),
      (ThemeMode.light, Icons.light_mode_outlined, s.themeLight),
      (ThemeMode.dark, Icons.dark_mode_outlined, s.themeDark),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.inputFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.cardBorder),
      ),
      child: Row(
        children: items.map((item) {
          final mode = item.$1;
          final icon = item.$2;
          final label = item.$3;
          final selected = current == mode;

          return Expanded(
            child: GestureDetector(
              onTap: () =>
                  ref.read(themeModeProvider.notifier).setThemeMode(mode),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? p.accentCoral : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        icon,
                        size: 16,
                        color: selected ? Colors.white : p.textPrimary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: selected ? Colors.white : p.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildLangSwitcher(AppPalette p, WidgetRef ref, AppLang current) {
    const items = [
      (AppLang.ru, 'Русский'),
      (AppLang.en, 'English'),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.inputFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.cardBorder),
      ),
      child: Row(
        children: items.map((item) {
          final lang = item.$1;
          final label = item.$2;
          final selected = current == lang;

          return Expanded(
            child: GestureDetector(
              onTap: () => ref.read(appLanguageProvider.notifier).setLang(lang),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? p.accentCoral : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      color: selected ? Colors.white : p.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildUpdateCard(AppPalette p, S s) {
    final info = _updateInfo;
    return _card(
      p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(p, s.updateTitle),
          const SizedBox(height: 8),
          Text(
            s.currentVersionLabel(kAppVersion),
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (_updateError != null) ...[
            const SizedBox(height: 8),
            Text(
              _updateError!,
              style: TextStyle(color: p.danger, fontSize: 13),
            ),
          ] else if (info != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  info.hasUpdate
                      ? Icons.system_update_rounded
                      : Icons.check_circle_outline_rounded,
                  color: info.hasUpdate ? p.accentCoral : p.offlineAccent,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    info.hasUpdate
                        ? s.updateAvailableLabel(info.latestVersion)
                        : s.upToDateLabel(info.currentVersion),
                    style: TextStyle(
                      color: info.hasUpdate ? p.accentCoral : p.offlineAccent,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          if (info != null && info.hasUpdate)
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: () => _downloadUpdate(info.downloadUrl),
                icon: const Icon(Icons.download_rounded, size: 18),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    s.downloadUpdateBtn(info.latestVersion),
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.accentCoral,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton(
                onPressed: _checkingUpdate ? null : _checkUpdates,
                style: OutlinedButton.styleFrom(
                  foregroundColor: p.accentCoral,
                  side: BorderSide(color: p.accentCoral),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _checkingUpdate
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: p.accentCoral,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            s.checkingUpdates,
                            maxLines: 1,
                            softWrap: false,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          s.checkUpdatesBtn,
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _card(AppPalette p, {required Widget child, Color? borderColor}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor ?? p.cardBorder),
        boxShadow: p.softShadow,
      ),
      child: child,
    );
  }

  Widget _sectionTitle(AppPalette p, String text) {
    return Text(
      text,
      style: TextStyle(
        color: p.textSecondary,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      ),
    );
  }
}
