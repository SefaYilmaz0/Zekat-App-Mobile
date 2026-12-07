import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';

class VersionCheckResult {
  final bool shouldUpdate;
  final bool isForce;
  final String updateUrl;
  final String messageTr;
  final String messageEn;

  const VersionCheckResult({
    required this.shouldUpdate,
    required this.isForce,
    required this.updateUrl,
    required this.messageTr,
    required this.messageEn,
  });
}

enum UpdateAction {
  none,
  completeFlexibleInstall,
  performImmediate,
  startFlexible,
  showFallbackDialog,
  unavailable,
}

class UpdateDecision {
  final UpdateAction action;
  final int? availableVersionCode;
  final VersionCheckResult? fallbackResult;

  const UpdateDecision({
    required this.action,
    this.availableVersionCode,
    this.fallbackResult,
  });
}

class PlayUpdateSnapshot {
  final UpdateAvailability updateAvailability;
  final InstallStatus installStatus;
  final bool immediateUpdateAllowed;
  final bool flexibleUpdateAllowed;
  final int? availableVersionCode;
  final int updatePriority;

  const PlayUpdateSnapshot({
    required this.updateAvailability,
    required this.installStatus,
    required this.immediateUpdateAllowed,
    required this.flexibleUpdateAllowed,
    this.availableVersionCode,
    this.updatePriority = 0,
  });

  factory PlayUpdateSnapshot.fromAppUpdateInfo(AppUpdateInfo info) {
    return PlayUpdateSnapshot(
      updateAvailability: info.updateAvailability,
      installStatus: info.installStatus,
      immediateUpdateAllowed: info.immediateUpdateAllowed,
      flexibleUpdateAllowed: info.flexibleUpdateAllowed,
      availableVersionCode: info.availableVersionCode,
      updatePriority: info.updatePriority,
    );
  }
}

abstract class PlayUpdateClient {
  Future<PlayUpdateSnapshot> checkForUpdate();
  Future<AppUpdateResult> performImmediateUpdate();
  Future<AppUpdateResult> startFlexibleUpdate();
  Future<void> completeFlexibleUpdate();
}

class GooglePlayUpdateClient implements PlayUpdateClient {
  @override
  Future<PlayUpdateSnapshot> checkForUpdate() async {
    final info = await InAppUpdate.checkForUpdate();
    return PlayUpdateSnapshot.fromAppUpdateInfo(info);
  }

  @override
  Future<AppUpdateResult> performImmediateUpdate() {
    return InAppUpdate.performImmediateUpdate();
  }

  @override
  Future<AppUpdateResult> startFlexibleUpdate() {
    return InAppUpdate.startFlexibleUpdate();
  }

  @override
  Future<void> completeFlexibleUpdate() {
    return InAppUpdate.completeFlexibleUpdate();
  }
}

class VersionCheckService {
  static const String _primaryVersionUrl =
      'https://raw.githubusercontent.com/SefaYilmaz0/Zekat-App-Mobile/master/version.json';
  static const String _fallbackVersionUrl =
      'https://zekatapp-17822178084.us-west1.run.app/version.json';
  static const String defaultPlayStoreUrl =
      'https://play.google.com/store/apps/details?id=com.sefayilmaz.zekatapp.zekat_app_mobile';

  final PlayUpdateClient _playClient;
  final Dio? dio;
  final Future<int> Function()? buildNumberReader;
  final bool _isAndroid;

  VersionCheckService({
    PlayUpdateClient? playClient,
    this.dio,
    this.buildNumberReader,
    bool? isAndroidOverride,
  }) : _playClient = playClient ?? GooglePlayUpdateClient(),
       _isAndroid =
           isAndroidOverride ??
           (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  Future<int> _readCurrentBuildNumber() async {
    if (buildNumberReader != null) {
      return buildNumberReader!();
    }
    final packageInfo = await PackageInfo.fromPlatform();
    return int.tryParse(packageInfo.buildNumber) ?? 0;
  }

  Future<UpdateDecision> evaluateUpdate() async {
    if (_isAndroid) {
      try {
        final info = await _playClient.checkForUpdate();

        if (info.installStatus == InstallStatus.downloaded) {
          return UpdateDecision(
            action: UpdateAction.completeFlexibleInstall,
            availableVersionCode: info.availableVersionCode,
          );
        }

        if (info.updateAvailability ==
            UpdateAvailability.developerTriggeredUpdateInProgress) {
          return UpdateDecision(
            action: UpdateAction.performImmediate,
            availableVersionCode: info.availableVersionCode,
          );
        }

        if (info.updateAvailability == UpdateAvailability.updateAvailable) {
          var isForce = info.updatePriority >= 4;
          if (!isForce) {
            final remote = await checkVersion();
            if (remote != null && remote.shouldUpdate && remote.isForce) {
              isForce = true;
            }
          }

          if (isForce && info.immediateUpdateAllowed) {
            return UpdateDecision(
              action: UpdateAction.performImmediate,
              availableVersionCode: info.availableVersionCode,
            );
          }
          if (info.flexibleUpdateAllowed) {
            return UpdateDecision(
              action: UpdateAction.startFlexible,
              availableVersionCode: info.availableVersionCode,
            );
          }
          if (info.immediateUpdateAllowed) {
            return UpdateDecision(
              action: UpdateAction.performImmediate,
              availableVersionCode: info.availableVersionCode,
            );
          }
          return UpdateDecision(
            action: UpdateAction.none,
            availableVersionCode: info.availableVersionCode,
          );
        }

        return const UpdateDecision(action: UpdateAction.none);
      } catch (_) {
        final fallback = await checkVersion();
        if (fallback != null && fallback.shouldUpdate && fallback.isForce) {
          return UpdateDecision(
            action: UpdateAction.showFallbackDialog,
            fallbackResult: fallback,
          );
        }
        return const UpdateDecision(action: UpdateAction.unavailable);
      }
    }

    final fallback = await checkVersion();
    if (fallback != null && fallback.shouldUpdate) {
      return UpdateDecision(
        action: UpdateAction.showFallbackDialog,
        fallbackResult: fallback,
      );
    }
    return const UpdateDecision(action: UpdateAction.none);
  }

  Future<AppUpdateResult> performImmediateUpdate() async {
    try {
      return await _playClient.performImmediateUpdate();
    } catch (_) {
      return AppUpdateResult.inAppUpdateFailed;
    }
  }

  Future<AppUpdateResult> startFlexibleUpdate() async {
    try {
      return await _playClient.startFlexibleUpdate();
    } catch (_) {
      return AppUpdateResult.inAppUpdateFailed;
    }
  }

  Future<void> completeFlexibleUpdate() async {
    try {
      await _playClient.completeFlexibleUpdate();
    } catch (_) {}
  }

  Future<VersionCheckResult?> checkVersion() async {
    final dio =
        this.dio ??
        Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 4),
            receiveTimeout: const Duration(seconds: 4),
          ),
        );

    Response<dynamic>? response;
    try {
      response = await dio.get(_primaryVersionUrl);
    } catch (_) {
      try {
        response = await dio.get(_fallbackVersionUrl);
      } catch (_) {
        return null;
      }
    }

    if (response.statusCode == 200 && response.data != null) {
      try {
        final Map<String, dynamic> data = response.data is String
            ? jsonDecode(response.data as String) as Map<String, dynamic>
            : response.data as Map<String, dynamic>;

        final minVersionCode = (data['min_version_code'] as num?)?.toInt() ?? 0;
        final latestVersionCode =
            (data['latest_version_code'] as num?)?.toInt() ?? 0;
        if (minVersionCode <= 0 && latestVersionCode <= 0) {
          return null;
        }

        final forceUpdate = data['force_update'] as bool? ?? false;
        String updateUrl = (data['update_url'] as String?)?.trim() ?? '';
        if (updateUrl.isEmpty) {
          updateUrl = defaultPlayStoreUrl;
        }
        final messageTr =
            data['message_tr'] as String? ??
            'Yeni bir sürüm mevcut. Lütfen güncelleyin.';
        final messageEn =
            data['message_en'] as String? ??
            'A new version is available. Please update.';

        final currentBuildNumber = await _readCurrentBuildNumber();

        if (currentBuildNumber < minVersionCode) {
          return VersionCheckResult(
            shouldUpdate: true,
            isForce: true,
            updateUrl: updateUrl,
            messageTr: messageTr,
            messageEn: messageEn,
          );
        } else if (currentBuildNumber < latestVersionCode) {
          return VersionCheckResult(
            shouldUpdate: true,
            isForce: forceUpdate,
            updateUrl: updateUrl,
            messageTr: messageTr,
            messageEn: messageEn,
          );
        }
      } catch (_) {
        return null;
      }
    }
    return null;
  }
}
