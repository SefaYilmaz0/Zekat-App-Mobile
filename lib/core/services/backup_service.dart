import 'dart:convert';
import 'dart:io';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';

import '../../features/assets/domain/asset_model.dart';
import '../../features/history/domain/history_model.dart';
import '../domain/app_state.dart';
import '../domain/enums.dart';
import '../providers/app_state_provider.dart';
import '../utils/hijri_date_helper.dart';
import 'notification_service.dart';

const int backupSchemaVersion = 1;

class BackupPayload {
  final int version;
  final DateTime exportedAt;
  final AppState appState;
  final List<AssetModel> assets;
  final List<HistoryModel> history;
  final Map<String, dynamic> settings;

  const BackupPayload({
    required this.version,
    required this.exportedAt,
    required this.appState,
    required this.assets,
    required this.history,
    required this.settings,
  });
}

class BackupService {
  static const List<String> _supportedSettingKeys = [
    'zakat_hijri_month',
    'zakat_hijri_day',
    'notifications_enabled',
    'currency_format',
  ];

  static String encodeToJson({
    required AppState appState,
    required Iterable<AssetModel> assets,
    required Iterable<HistoryModel> history,
    required Map<String, dynamic> settings,
    DateTime? exportedAt,
  }) {
    final timestamp = exportedAt ?? DateTime.now();
    final filteredSettings = <String, dynamic>{};
    for (final key in _supportedSettingKeys) {
      if (settings.containsKey(key) && settings[key] != null) {
        filteredSettings[key] = settings[key];
      }
    }

    final map = <String, dynamic>{
      'version': backupSchemaVersion,
      'exportedAt': timestamp.toIso8601String(),
      'appState': _encodeAppState(appState),
      'settings': filteredSettings,
      'assets': assets.map(_encodeAsset).toList(),
      'history': history.map(_encodeHistory).toList(),
    };

    return const JsonEncoder.withIndent('  ').convert(map);
  }

  static BackupPayload decodeFromJson(String jsonString) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(jsonString);
    } on FormatException catch (e) {
      throw FormatException('Invalid backup JSON: ${e.message}');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup root must be a JSON object.');
    }

    final version = decoded['version'];
    if (version != backupSchemaVersion) {
      throw FormatException(
        'Unsupported backup version: $version (expected $backupSchemaVersion).',
      );
    }

    final exportedAtRaw = decoded['exportedAt'];
    final exportedAt = exportedAtRaw is String
        ? (DateTime.tryParse(exportedAtRaw) ?? DateTime.now())
        : DateTime.now();

    final appStateMap = decoded['appState'];
    if (appStateMap is! Map<String, dynamic>) {
      throw const FormatException('Missing or invalid "appState" object.');
    }
    final appState = _decodeAppState(appStateMap);

    final rawAssets = decoded['assets'];
    if (rawAssets is! List) {
      throw const FormatException('Missing or invalid "assets" list.');
    }
    final assets = <AssetModel>[];
    for (final item in rawAssets) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Each item in "assets" must be an object.');
      }
      assets.add(_decodeAsset(item));
    }

    final rawHistory = decoded['history'];
    if (rawHistory is! List) {
      throw const FormatException('Missing or invalid "history" list.');
    }
    final history = <HistoryModel>[];
    for (final item in rawHistory) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException(
          'Each item in "history" must be an object.',
        );
      }
      history.add(_decodeHistory(item));
    }

    final rawSettings = decoded['settings'];
    final settings = _decodeSettings(rawSettings);

    return BackupPayload(
      version: backupSchemaVersion,
      exportedAt: exportedAt,
      appState: appState,
      assets: assets,
      history: history,
      settings: settings,
    );
  }

  static String exportCurrentDataToJson() {
    final appStateBox = Hive.box<AppState>('appState');
    final assetsBox = Hive.box<AssetModel>('assets');
    final historyBox = Hive.box<HistoryModel>('history');
    final settingsBox = Hive.box('settings');

    final appState =
        appStateBox.get('current') ??
        AppState(
          sect: Sect.hanefi,
          currency: AppCurrency.tryCurrency,
          isDark: false,
          language: Language.tr,
          onboardingComplete: false,
          nisabType: NisabType.gold,
        );

    final settingsMap = <String, dynamic>{};
    for (final key in _supportedSettingKeys) {
      if (settingsBox.containsKey(key)) {
        settingsMap[key] = settingsBox.get(key);
      }
    }

    return encodeToJson(
      appState: appState,
      assets: assetsBox.values,
      history: historyBox.values,
      settings: settingsMap,
    );
  }

  static Future<File> writeBackupFile(String jsonContent) async {
    final dir = await getTemporaryDirectory();
    final now = DateTime.now();
    final yyyy = now.year.toString().padLeft(4, '0');
    final mo = now.month.toString().padLeft(2, '0');
    final dd = now.day.toString().padLeft(2, '0');
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final fileName = 'zekatapp_yedek_$yyyy$mo${dd}_$hh$mm.json';
    final file = File('${dir.path}${Platform.pathSeparator}$fileName');
    return file.writeAsString(jsonContent, flush: true);
  }

  static Future<void> restoreToHive({
    required BackupPayload payload,
    required AppStateNotifier appStateNotifier,
  }) async {
    final assetsBox = Hive.box<AssetModel>('assets');
    await assetsBox.clear();
    for (final asset in payload.assets) {
      await assetsBox.put(asset.id, asset);
    }

    final historyBox = Hive.box<HistoryModel>('history');
    await historyBox.clear();
    for (final item in payload.history) {
      await historyBox.add(item);
    }

    final settingsBox = Hive.box('settings');
    for (final key in _supportedSettingKeys) {
      if (payload.settings.containsKey(key)) {
        await settingsBox.put(key, payload.settings[key]);
      } else {
        await settingsBox.delete(key);
      }
    }

    appStateNotifier.restoreState(payload.appState);

    final notifEnabled =
        settingsBox.get('notifications_enabled', defaultValue: false) as bool;
    final hMonth = settingsBox.get('zakat_hijri_month') as int?;
    final hDay = settingsBox.get('zakat_hijri_day') as int?;
    if (notifEnabled && hMonth != null && hDay != null) {
      final days = HijriDateHelper.getDaysUntilNextZakat(hMonth, hDay);
      if (days != null && days > 0) {
        await NotificationService().scheduleZakatReminders(
          daysUntilAnniversary: days,
          isTr: payload.appState.language == Language.tr,
        );
        return;
      }
    }
    await NotificationService().cancelAllReminders();
  }

  static Map<String, dynamic> _encodeAppState(AppState state) {
    return {
      'sect': state.sect.name,
      'currency': state.currency.name,
      'isDark': state.isDark,
      'language': state.language.name,
      'onboardingComplete': state.onboardingComplete,
      'nisabType': state.nisabType.name,
    };
  }

  static AppState _decodeAppState(Map<String, dynamic> map) {
    final sect = _parseEnum(Sect.values, map['sect'], 'appState.sect');
    final currency = _parseEnum(
      AppCurrency.values,
      map['currency'],
      'appState.currency',
    );
    final language = _parseEnum(
      Language.values,
      map['language'],
      'appState.language',
    );
    final nisabType = _parseEnum(
      NisabType.values,
      map['nisabType'],
      'appState.nisabType',
    );

    final isDark = map['isDark'];
    final onboardingComplete = map['onboardingComplete'];
    if (isDark is! bool || onboardingComplete is! bool) {
      throw const FormatException(
        'Invalid boolean fields in "appState" (isDark, onboardingComplete).',
      );
    }

    return AppState(
      sect: sect,
      currency: currency,
      isDark: isDark,
      language: language,
      onboardingComplete: onboardingComplete,
      nisabType: nisabType,
    );
  }

  static Map<String, dynamic> _encodeAsset(AssetModel asset) {
    return {
      'id': asset.id,
      'name': asset.name,
      'category': asset.category.name,
      'value': asset.value,
      if (asset.previousValue != null) 'previousValue': asset.previousValue,
      if (asset.description != null) 'description': asset.description,
      if (asset.details != null) 'details': _stringifyMap(asset.details!),
    };
  }

  static AssetModel _decodeAsset(Map<String, dynamic> map) {
    final id = map['id'];
    final name = map['name'];
    final value = map['value'];
    if (id is! String || id.isEmpty || name is! String || value is! num) {
      throw const FormatException(
        'Asset is missing required fields (id, name, value).',
      );
    }

    final category = _parseEnum(
      AssetCategory.values,
      map['category'],
      'asset.category',
    );
    final previousValue = map['previousValue'];
    final description = map['description'];
    final rawDetails = map['details'];

    Map<dynamic, dynamic>? details;
    if (rawDetails != null) {
      if (rawDetails is! Map) {
        throw const FormatException('Asset "details" must be a JSON object.');
      }
      details = Map<dynamic, dynamic>.from(rawDetails);
    }

    return AssetModel(
      id: id,
      name: name,
      category: category,
      value: value.toDouble(),
      previousValue: previousValue is num ? previousValue.toDouble() : null,
      description: description is String ? description : null,
      details: details,
    );
  }

  static Map<String, dynamic> _encodeHistory(HistoryModel item) {
    return {
      'id': item.id,
      'period': item.period,
      'gregorian': item.gregorian,
      'amount': item.amount,
      'currency': item.currency,
      'status': item.status,
      'assetCount': item.assetCount,
      'date': item.date,
      'assets': item.assets.map(_encodeAsset).toList(),
      'liabilities': item.liabilities.map(_encodeAsset).toList(),
      if (item.hijriDate != null) 'hijriDate': item.hijriDate,
      if (item.totalAssets != null) 'totalAssets': item.totalAssets,
      if (item.totalDebts != null) 'totalDebts': item.totalDebts,
      if (item.netZakatableAmount != null)
        'netZakatableAmount': item.netZakatableAmount,
      if (item.nisabThreshold != null) 'nisabThreshold': item.nisabThreshold,
      if (item.paymentMethod != null) 'paymentMethod': item.paymentMethod,
      if (item.periodKey != null) 'periodKey': item.periodKey,
    };
  }

  static HistoryModel _decodeHistory(Map<String, dynamic> map) {
    final id = map['id'];
    final period = map['period'];
    final gregorian = map['gregorian'];
    final amount = map['amount'];
    final currency = map['currency'];
    final status = map['status'];
    final assetCount = map['assetCount'];
    final date = map['date'];
    final rawAssets = map['assets'];
    final rawLiabilities = map['liabilities'];

    if (id is! int ||
        period is! String ||
        gregorian is! String ||
        amount is! num ||
        currency is! String ||
        status is! String ||
        assetCount is! int ||
        date is! String ||
        rawAssets is! List ||
        rawLiabilities is! List) {
      throw const FormatException('History record is missing required fields.');
    }

    final assets = rawAssets.map((e) {
      if (e is! Map<String, dynamic>) {
        throw const FormatException('Invalid asset inside history.assets.');
      }
      return _decodeAsset(e);
    }).toList();

    final liabilities = rawLiabilities.map((e) {
      if (e is! Map<String, dynamic>) {
        throw const FormatException(
          'Invalid asset inside history.liabilities.',
        );
      }
      return _decodeAsset(e);
    }).toList();

    return HistoryModel(
      id: id,
      period: period,
      gregorian: gregorian,
      amount: amount.toDouble(),
      currency: currency,
      status: status,
      assetCount: assetCount,
      date: date,
      assets: assets,
      liabilities: liabilities,
      hijriDate: map['hijriDate'] is String ? map['hijriDate'] as String : null,
      totalAssets: map['totalAssets'] is num
          ? (map['totalAssets'] as num).toDouble()
          : null,
      totalDebts: map['totalDebts'] is num
          ? (map['totalDebts'] as num).toDouble()
          : null,
      netZakatableAmount: map['netZakatableAmount'] is num
          ? (map['netZakatableAmount'] as num).toDouble()
          : null,
      nisabThreshold: map['nisabThreshold'] is num
          ? (map['nisabThreshold'] as num).toDouble()
          : null,
      paymentMethod: map['paymentMethod'] is String
          ? map['paymentMethod'] as String
          : null,
      periodKey: map['periodKey'] is String ? map['periodKey'] as String : null,
    );
  }

  static Map<String, dynamic> _decodeSettings(dynamic rawSettings) {
    if (rawSettings == null) return {};
    if (rawSettings is! Map) {
      throw const FormatException('"settings" must be a JSON object.');
    }

    final result = <String, dynamic>{};

    final month = rawSettings['zakat_hijri_month'];
    if (month is int && month >= 1 && month <= 12) {
      result['zakat_hijri_month'] = month;
    }

    final day = rawSettings['zakat_hijri_day'];
    if (day is int && day >= 1 && day <= 30) {
      result['zakat_hijri_day'] = day;
    }

    final notif = rawSettings['notifications_enabled'];
    if (notif is bool) {
      result['notifications_enabled'] = notif;
    }

    final format = rawSettings['currency_format'];
    if (format is String && (format == 'auto' || format == 'tr' || format == 'us')) {
      result['currency_format'] = format;
    }

    return result;
  }

  static T _parseEnum<T extends Enum>(
    List<T> values,
    dynamic raw,
    String fieldName,
  ) {
    if (raw is! String) {
      throw FormatException('Invalid or missing enum string for "$fieldName".');
    }
    for (final value in values) {
      if (value.name == raw) {
        return value;
      }
    }
    throw FormatException('Unknown value "$raw" for "$fieldName".');
  }

  static Map<String, dynamic> _stringifyMap(Map<dynamic, dynamic> raw) {
    final result = <String, dynamic>{};
    raw.forEach((key, value) {
      result[key.toString()] = _jsonSafeValue(value);
    });
    return result;
  }

  static dynamic _jsonSafeValue(dynamic value) {
    if (value is Map) {
      return _stringifyMap(value);
    }
    if (value is List) {
      return value.map(_jsonSafeValue).toList();
    }
    return value;
  }
}
