import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kAppVersion = '1.1.2';
const String kGithubRepo = '88888x88888x88888-ops/dnevnik-ii';
const int kWeeklyUpdateCheckMs = 7 * 24 * 60 * 60 * 1000;

const String _prefLastCheckMs = 'app_update_last_check_ms';
const String _prefDismissedVer = 'app_update_dismissed_version';
const String _prefCachedVer = 'app_update_cached_version';
const String _prefCachedDownloadUrl = 'app_update_cached_download_url';
const String _prefCachedReleaseUrl = 'app_update_cached_release_url';

class AppUpdateInfo {
  final bool hasUpdate;
  final String currentVersion;
  final String latestVersion;
  final String downloadUrl;
  final String releaseUrl;

  const AppUpdateInfo({
    required this.hasUpdate,
    required this.currentVersion,
    required this.latestVersion,
    required this.downloadUrl,
    required this.releaseUrl,
  });
}

class AppUpdateService {
  static const _channel = MethodChannel('com.diary.app/device_profiler');
  final Dio _dio;
  final Future<bool> Function()? _wifiOverride;

  AppUpdateService({
    Dio? dio,
    Future<bool> Function()? wifiOverride,
  })  : _wifiOverride = wifiOverride,
        _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'Accept': 'application/vnd.github+json',
                  'User-Agent': 'dnevnik-ii-app/$kAppVersion',
                },
              ),
            );

  Future<bool> isOnWifi() async {
    final override = _wifiOverride;
    if (override != null) return override();
    try {
      final res = await _channel.invokeMethod<bool>('isOnWifi');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static bool shouldRunWeeklyCheck(int lastCheckMs, int nowMs) {
    if (lastCheckMs <= 0 || nowMs < lastCheckMs) return true;
    return (nowMs - lastCheckMs) >= kWeeklyUpdateCheckMs;
  }

  @visibleForTesting
  static bool isNewerVersion(String candidate, String current) =>
      _isNewerVersion(candidate, current);

  Future<AppUpdateInfo> checkForUpdate({bool recordCheckTimestamp = true}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      'https://api.github.com/repos/$kGithubRepo/releases/latest',
    );
    final data = response.data ?? const <String, dynamic>{};
    final rawTag = (data['tag_name'] as String?)?.trim() ?? kAppVersion;
    final latest = rawTag.startsWith('v') || rawTag.startsWith('V')
        ? rawTag.substring(1)
        : rawTag;
    final htmlUrl = (data['html_url'] as String?) ??
        'https://github.com/$kGithubRepo/releases/latest';

    String downloadUrl = htmlUrl;
    final assets = data['assets'];
    if (assets is List) {
      for (final item in assets) {
        if (item is Map<String, dynamic>) {
          final name = (item['name'] as String?)?.toLowerCase() ?? '';
          final url = item['browser_download_url'] as String?;
          if (name.endsWith('.apk') && url != null && url.isNotEmpty) {
            downloadUrl = url;
            break;
          }
        }
      }
    }

    final info = AppUpdateInfo(
      hasUpdate: _isNewerVersion(latest, kAppVersion),
      currentVersion: kAppVersion,
      latestVersion: latest,
      downloadUrl: downloadUrl,
      releaseUrl: htmlUrl,
    );

    if (recordCheckTimestamp) {
      await _persistCheckOutcome(info);
    }
    return info;
  }

  /// Auto-checks GitHub Releases at most once every 7 days and ONLY on Wi-Fi.
  /// Returns an [AppUpdateInfo] if a newer release is known and not dismissed.
  Future<AppUpdateInfo?> checkWeeklyIfOnWifi({DateTime? now}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
      final lastMs = prefs.getInt(_prefLastCheckMs) ?? 0;
      final dismissed = prefs.getString(_prefDismissedVer) ?? '';

      if (shouldRunWeeklyCheck(lastMs, nowMs)) {
        if (await isOnWifi()) {
          final info = await checkForUpdate(recordCheckTimestamp: true);
          if (info.hasUpdate && info.latestVersion != dismissed) {
            return info;
          }
          return null;
        }
      }

      final cachedVer = prefs.getString(_prefCachedVer) ?? '';
      if (cachedVer.isNotEmpty &&
          _isNewerVersion(cachedVer, kAppVersion) &&
          cachedVer != dismissed) {
        return AppUpdateInfo(
          hasUpdate: true,
          currentVersion: kAppVersion,
          latestVersion: cachedVer,
          downloadUrl: prefs.getString(_prefCachedDownloadUrl) ??
              'https://github.com/$kGithubRepo/releases/latest',
          releaseUrl: prefs.getString(_prefCachedReleaseUrl) ??
              'https://github.com/$kGithubRepo/releases/latest',
        );
      }
    } catch (_) {
      // Never block or crash app startup on background update checks
    }
    return null;
  }

  Future<void> dismissUpdateVersion(String version) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefDismissedVer, version);
    } catch (_) {}
  }

  Future<void> _persistCheckOutcome(AppUpdateInfo info) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        _prefLastCheckMs,
        DateTime.now().millisecondsSinceEpoch,
      );
      if (info.hasUpdate) {
        await prefs.setString(_prefCachedVer, info.latestVersion);
        await prefs.setString(_prefCachedDownloadUrl, info.downloadUrl);
        await prefs.setString(_prefCachedReleaseUrl, info.releaseUrl);
      } else {
        await prefs.remove(_prefCachedVer);
      }
    } catch (_) {}
  }

  static bool _isNewerVersion(String candidate, String current) {
    List<int> parse(String v) => v
        .split('+')
        .first
        .split('-')
        .first
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();

    final a = parse(candidate);
    final b = parse(current);
    final len = a.length > b.length ? a.length : b.length;
    for (int i = 0; i < len; i++) {
      final av = i < a.length ? a[i] : 0;
      final bv = i < b.length ? b[i] : 0;
      if (av != bv) return av > bv;
    }
    return false;
  }
}
