import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class ReminderSettings {
  final bool isEnabled;
  final int hour;
  final int minute;

  const ReminderSettings({
    required this.isEnabled,
    required this.hour,
    required this.minute,
  });

  const ReminderSettings.defaultSettings()
      : isEnabled = false,
        hour = 20,
        minute = 0;

  String get formattedTime =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  ReminderSettings copyWith({
    bool? isEnabled,
    int? hour,
    int? minute,
  }) {
    return ReminderSettings(
      isEnabled: isEnabled ?? this.isEnabled,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'isEnabled': isEnabled,
    'hour': hour,
    'minute': minute,
  };

  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
    return ReminderSettings(
      isEnabled: json['isEnabled'] as bool? ?? false,
      hour: (json['hour'] as int? ?? 20).clamp(0, 23),
      minute: (json['minute'] as int? ?? 0).clamp(0, 59),
    );
  }
}

class ReminderNotificationService {
  ReminderNotificationService._();

  static final ReminderNotificationService instance =
  ReminderNotificationService._();

  static const int _dailyReminderNotificationId = 1001;
  static const String _channelId = 'catatuang_daily_reminder';
  static const String _channelName = 'Pengingat Pencatatan Harian';
  static const String _channelDescription =
      'Pengingat malam untuk mencatat transaksi harian agar streak tetap terjaga.';

  final FlutterLocalNotificationsPlugin _plugin =
  FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;

    tz_data.initializeTimeZones();
    _configureLocalTimezone();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    await _plugin.initialize(initSettings);
    _initialized = true;

    final saved = await loadSettings();
    if (saved.isEnabled) {
      await scheduleDailyReminder(hour: saved.hour, minute: saved.minute);
    }
  }

  void _configureLocalTimezone() {
    final offset = DateTime.now().timeZoneOffset;
    if (offset.inHours == 7) {
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    } else if (offset.inHours == 8) {
      tz.setLocalLocation(tz.getLocation('Asia/Makassar'));
    } else if (offset.inHours == 9) {
      tz.setLocalLocation(tz.getLocation('Asia/Jayapura'));
    } else {
      tz.setLocalLocation(tz.UTC);
    }
  }

  Future<File> _getSettingsFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/catatuang_reminder_settings.json');
  }

  Future<ReminderSettings> loadSettings() async {
    try {
      final file = await _getSettingsFile();
      if (!await file.exists()) {
        return const ReminderSettings.defaultSettings();
      }
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return ReminderSettings.fromJson(decoded);
    } catch (_) {
      return const ReminderSettings.defaultSettings();
    }
  }

  Future<void> saveSettings(ReminderSettings settings) async {
    final file = await _getSettingsFile();
    await file.writeAsString(jsonEncode(settings.toJson()), flush: true);
  }

  Future<bool> requestPermissionIfNeeded() async {
    if (kIsWeb) return false;
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl == null) return true;
    final granted = await androidImpl.requestNotificationsPermission();
    return granted ?? true;
  }

  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
  }) async {
    if (!_initialized) {
      await initialize();
    }

    final scheduledTime = _nextInstanceOfTime(hour, minute);

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    );

    const details = NotificationDetails(android: androidDetails);

    await _plugin.zonedSchedule(
      _dailyReminderNotificationId,
      'Waktunya Catat Transaksi Hari Ini',
      'Luangkan 10 detik untuk mencatat pemasukan atau pengeluaran hari ini agar streak tetap terjaga.',
      scheduledTime,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
      UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelDailyReminder() async {
    if (!_initialized) return;
    await _plugin.cancel(_dailyReminderNotificationId);
  }

  Future<void> showTestNotification() async {
    if (!_initialized) {
      await initialize();
    }
    await requestPermissionIfNeeded();

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
    );

    await _plugin.show(
      _dailyReminderNotificationId + 1,
      'Pengingat Malam CatatUang Aktif',
      'Notifikasi pengingat harian siap menemani pencatatan keuangan Anda.',
      const NotificationDetails(android: androidDetails),
    );
  }

  tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}