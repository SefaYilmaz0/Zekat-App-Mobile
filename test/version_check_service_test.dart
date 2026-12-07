import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:zekat_app_mobile/core/utils/version_check_service.dart';

class _FakePlayUpdateClient implements PlayUpdateClient {
  final PlayUpdateSnapshot? snapshot;
  final Object? checkError;

  _FakePlayUpdateClient({this.snapshot, this.checkError});

  @override
  Future<PlayUpdateSnapshot> checkForUpdate() async {
    if (checkError != null) {
      throw checkError!;
    }
    return snapshot!;
  }

  @override
  Future<void> completeFlexibleUpdate() async {}

  @override
  Future<AppUpdateResult> performImmediateUpdate() async =>
      AppUpdateResult.success;

  @override
  Future<AppUpdateResult> startFlexibleUpdate() async =>
      AppUpdateResult.success;
}

class _FakeHttpClientAdapter implements HttpClientAdapter {
  final Map<String, dynamic> versionJson;
  final int statusCode;

  _FakeHttpClientAdapter({
    required this.versionJson,
    this.statusCode = 200,
  });

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(versionJson),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Dio _buildFakeDio(Map<String, dynamic> versionJson, {int statusCode = 200}) {
  final dio = Dio();
  dio.httpClientAdapter = _FakeHttpClientAdapter(
    versionJson: versionJson,
    statusCode: statusCode,
  );
  return dio;
}

Map<String, dynamic> _sampleVersionJson({
  int minVersionCode = 16,
  int latestVersionCode = 72,
  bool forceUpdate = false,
}) {
  return {
    'min_version_code': minVersionCode,
    'latest_version_code': latestVersionCode,
    'force_update': forceUpdate,
    'update_url':
        'https://play.google.com/store/apps/details?id=com.sefayilmaz.zekatapp.zekat_app_mobile',
    'message_tr': 'Yeni sürüm hazır.',
    'message_en': 'New version available.',
  };
}

void main() {
  group('VersionCheckService.evaluateUpdate', () {
    test('1. Play updateAvailable with flexible allowed -> startFlexible', () async {
      final service = VersionCheckService(
        isAndroidOverride: true,
        playClient: _FakePlayUpdateClient(
          snapshot: const PlayUpdateSnapshot(
            updateAvailability: UpdateAvailability.updateAvailable,
            installStatus: InstallStatus.unknown,
            immediateUpdateAllowed: true,
            flexibleUpdateAllowed: true,
            availableVersionCode: 73,
            updatePriority: 0,
          ),
        ),
        dio: _buildFakeDio(_sampleVersionJson(minVersionCode: 16, latestVersionCode: 73)),
        buildNumberReader: () async => 71,
      );

      final decision = await service.evaluateUpdate();

      expect(decision.action, UpdateAction.startFlexible);
      expect(decision.availableVersionCode, 73);
    });

    test('2. Play updateAvailable with priority >= 4 -> performImmediate', () async {
      final service = VersionCheckService(
        isAndroidOverride: true,
        playClient: _FakePlayUpdateClient(
          snapshot: const PlayUpdateSnapshot(
            updateAvailability: UpdateAvailability.updateAvailable,
            installStatus: InstallStatus.unknown,
            immediateUpdateAllowed: true,
            flexibleUpdateAllowed: true,
            availableVersionCode: 73,
            updatePriority: 4,
          ),
        ),
        dio: _buildFakeDio(_sampleVersionJson(minVersionCode: 16, latestVersionCode: 73)),
        buildNumberReader: () async => 71,
      );

      final decision = await service.evaluateUpdate();

      expect(decision.action, UpdateAction.performImmediate);
      expect(decision.availableVersionCode, 73);
    });

    test('3. Play updateAvailable with buildNumber < min_version_code -> performImmediate', () async {
      final service = VersionCheckService(
        isAndroidOverride: true,
        playClient: _FakePlayUpdateClient(
          snapshot: const PlayUpdateSnapshot(
            updateAvailability: UpdateAvailability.updateAvailable,
            installStatus: InstallStatus.unknown,
            immediateUpdateAllowed: true,
            flexibleUpdateAllowed: true,
            availableVersionCode: 73,
            updatePriority: 0,
          ),
        ),
        dio: _buildFakeDio(_sampleVersionJson(minVersionCode: 50, latestVersionCode: 73)),
        buildNumberReader: () async => 40,
      );

      final decision = await service.evaluateUpdate();

      expect(decision.action, UpdateAction.performImmediate);
    });

    test('4. Play updateAvailable with only immediate allowed -> performImmediate', () async {
      final service = VersionCheckService(
        isAndroidOverride: true,
        playClient: _FakePlayUpdateClient(
          snapshot: const PlayUpdateSnapshot(
            updateAvailability: UpdateAvailability.updateAvailable,
            installStatus: InstallStatus.unknown,
            immediateUpdateAllowed: true,
            flexibleUpdateAllowed: false,
            availableVersionCode: 73,
          ),
        ),
        dio: _buildFakeDio(_sampleVersionJson(minVersionCode: 16, latestVersionCode: 73)),
        buildNumberReader: () async => 71,
      );

      final decision = await service.evaluateUpdate();

      expect(decision.action, UpdateAction.performImmediate);
    });

    test('5. Play developerTriggeredUpdateInProgress -> performImmediate', () async {
      final service = VersionCheckService(
        isAndroidOverride: true,
        playClient: _FakePlayUpdateClient(
          snapshot: const PlayUpdateSnapshot(
            updateAvailability:
                UpdateAvailability.developerTriggeredUpdateInProgress,
            installStatus: InstallStatus.downloading,
            immediateUpdateAllowed: true,
            flexibleUpdateAllowed: true,
            availableVersionCode: 73,
          ),
        ),
        dio: _buildFakeDio(_sampleVersionJson()),
        buildNumberReader: () async => 71,
      );

      final decision = await service.evaluateUpdate();

      expect(decision.action, UpdateAction.performImmediate);
    });

    test('6. Play installStatus downloaded -> completeFlexibleInstall', () async {
      final service = VersionCheckService(
        isAndroidOverride: true,
        playClient: _FakePlayUpdateClient(
          snapshot: const PlayUpdateSnapshot(
            updateAvailability:
                UpdateAvailability.developerTriggeredUpdateInProgress,
            installStatus: InstallStatus.downloaded,
            immediateUpdateAllowed: false,
            flexibleUpdateAllowed: true,
            availableVersionCode: 73,
          ),
        ),
        dio: _buildFakeDio(_sampleVersionJson()),
        buildNumberReader: () async => 71,
      );

      final decision = await service.evaluateUpdate();

      expect(decision.action, UpdateAction.completeFlexibleInstall);
      expect(decision.availableVersionCode, 73);
    });

    test('7. Play updateNotAvailable ignores newer version.json (no premature popup)', () async {
      final service = VersionCheckService(
        isAndroidOverride: true,
        playClient: _FakePlayUpdateClient(
          snapshot: const PlayUpdateSnapshot(
            updateAvailability: UpdateAvailability.updateNotAvailable,
            installStatus: InstallStatus.unknown,
            immediateUpdateAllowed: false,
            flexibleUpdateAllowed: false,
          ),
        ),
        dio: _buildFakeDio(_sampleVersionJson(minVersionCode: 16, latestVersionCode: 999)),
        buildNumberReader: () async => 71,
      );

      final decision = await service.evaluateUpdate();

      expect(decision.action, UpdateAction.none);
      expect(decision.fallbackResult, isNull);
    });

    test('8a. Play throws and buildNumber < min_version_code -> showFallbackDialog (force)', () async {
      final service = VersionCheckService(
        isAndroidOverride: true,
        playClient: _FakePlayUpdateClient(checkError: Exception('Install Error (-10)')),
        dio: _buildFakeDio(_sampleVersionJson(minVersionCode: 50, latestVersionCode: 73)),
        buildNumberReader: () async => 40,
      );

      final decision = await service.evaluateUpdate();

      expect(decision.action, UpdateAction.showFallbackDialog);
      expect(decision.fallbackResult, isNotNull);
      expect(decision.fallbackResult!.isForce, isTrue);
    });

    test('8b. Play throws and buildNumber >= min_version_code -> unavailable', () async {
      final service = VersionCheckService(
        isAndroidOverride: true,
        playClient: _FakePlayUpdateClient(checkError: Exception('Install Error (-10)')),
        dio: _buildFakeDio(_sampleVersionJson(minVersionCode: 16, latestVersionCode: 999)),
        buildNumberReader: () async => 71,
      );

      final decision = await service.evaluateUpdate();

      expect(decision.action, UpdateAction.unavailable);
      expect(decision.fallbackResult, isNull);
    });

    test('9. Non-Android falls back to version.json (showFallbackDialog when outdated, none when current)', () async {
      final outdatedService = VersionCheckService(
        isAndroidOverride: false,
        playClient: _FakePlayUpdateClient(checkError: Exception('Unused')),
        dio: _buildFakeDio(_sampleVersionJson(minVersionCode: 16, latestVersionCode: 75)),
        buildNumberReader: () async => 71,
      );

      final outdatedDecision = await outdatedService.evaluateUpdate();
      expect(outdatedDecision.action, UpdateAction.showFallbackDialog);
      expect(outdatedDecision.fallbackResult?.isForce, isFalse);

      final currentService = VersionCheckService(
        isAndroidOverride: false,
        playClient: _FakePlayUpdateClient(checkError: Exception('Unused')),
        dio: _buildFakeDio(_sampleVersionJson(minVersionCode: 16, latestVersionCode: 71)),
        buildNumberReader: () async => 71,
      );

      final currentDecision = await currentService.evaluateUpdate();
      expect(currentDecision.action, UpdateAction.none);
    });
  });
}
