import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:diary_app/services/app_update_service.dart';

class _FakeAdapter implements HttpClientAdapter {
  int callCount = 0;
  final Map<String, dynamic> payload;

  _FakeAdapter(this.payload);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    callCount++;
    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('isNewerVersion compares semantic versions accurately', () {
    expect(AppUpdateService.isNewerVersion('1.2.0', '1.1.0'), isTrue);
    expect(AppUpdateService.isNewerVersion('1.1.1', '1.1.0'), isTrue);
    expect(AppUpdateService.isNewerVersion('1.1.0', '1.1.0'), isFalse);
    expect(AppUpdateService.isNewerVersion('1.0.9', '1.1.0'), isFalse);
  });

  test('shouldRunWeeklyCheck enforces 7-day window', () {
    final now = 1700700000000;
    expect(AppUpdateService.shouldRunWeeklyCheck(0, now), isTrue);
    expect(
      AppUpdateService.shouldRunWeeklyCheck(now - kWeeklyUpdateCheckMs + 1000, now),
      isFalse,
    );
    expect(
      AppUpdateService.shouldRunWeeklyCheck(now - kWeeklyUpdateCheckMs, now),
      isTrue,
    );
  });

  test('checkWeeklyIfOnWifi skips network on cellular/offline and checks on Wi-Fi', () async {
    SharedPreferences.setMockInitialValues({});
    final adapter = _FakeAdapter({
      'tag_name': 'v1.2.0',
      'html_url': 'https://github.com/88888x88888x88888-ops/dnevnik-ii/releases/tag/v1.2.0',
      'assets': [
        {
          'name': 'dnevnik-ii-v1.2.0.apk',
          'browser_download_url': 'https://example.com/dnevnik-ii-v1.2.0.apk',
        },
      ],
    });
    final dio = Dio()..httpClientAdapter = adapter;

    // Not on Wi-Fi -> must not hit GitHub
    final noWifi = AppUpdateService(dio: dio, wifiOverride: () async => false);
    final resNoWifi = await noWifi.checkWeeklyIfOnWifi();
    expect(resNoWifi, isNull);
    expect(adapter.callCount, 0);

    // On Wi-Fi -> hits GitHub and caches + returns update
    final onWifi = AppUpdateService(dio: dio, wifiOverride: () async => true);
    final resWifi = await onWifi.checkWeeklyIfOnWifi();
    expect(adapter.callCount, 1);
    expect(resWifi, isNotNull);
    expect(resWifi!.hasUpdate, isTrue);
    expect(resWifi.latestVersion, '1.2.0');
    expect(resWifi.downloadUrl, 'https://example.com/dnevnik-ii-v1.2.0.apk');

    // Within 7 days -> reuses cached update without hitting network
    final resCached = await onWifi.checkWeeklyIfOnWifi();
    expect(adapter.callCount, 1);
    expect(resCached?.latestVersion, '1.2.0');

    // Dismissing hides it
    await onWifi.dismissUpdateVersion('1.2.0');
    final resDismissed = await onWifi.checkWeeklyIfOnWifi();
    expect(resDismissed, isNull);
  });
}
