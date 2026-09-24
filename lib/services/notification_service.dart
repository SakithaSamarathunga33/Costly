import 'package:shared_preferences/shared_preferences.dart';
import '../models/transaction_model.dart';
import '../utils/monthly_report.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz;

class NotificationService {
  static final NotificationService _instance = NotificationService._();
  factory NotificationService() => _instance;
  NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    tz.initializeTimeZones();

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const initSettings = InitializationSettings(
        android: androidSettings, iOS: iosSettings);

    await _plugin.initialize(settings: initSettings);
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      final granted = await android.requestNotificationsPermission();
      return granted ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      final granted = await ios.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }
    return true;
  }

  // ── Immediate notification ────────────────────────────────────────────────

  Future<void> showInstant({
    required int id,
    required String title,
    required String body,
  }) async {
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'costly_general',
          'General',
          channelDescription: 'General Costly notifications',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  // ── Daily reminder ────────────────────────────────────────────────────────

  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
    String title = 'Time to log your expenses!',
    String body = 'Stay on top of your finances — add today\'s transactions.',
  }) async {
    await _plugin.cancelAll(); // cancel existing daily reminder
    final scheduled = nextDailyReminder(DateTime.now(), hour, minute);
    await _plugin.zonedSchedule(
      id: 1, // fixed ID for daily reminder
      title: title,
      body: body,
      scheduledDate: scheduled,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'costly_daily',
          'Daily Reminder',
          channelDescription: 'Daily expense logging reminder',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelDailyReminder() async {
    await _plugin.cancel(id: 1);
  }

  // ── Budget alert ──────────────────────────────────────────────────────────

  Future<void> showBudgetAlert({
    required double percent,
    required String currencySymbol,
    required double spent,
    required double limit,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('notif_budget_alerts') ?? true)) return;
    // Android 13+ drops notifications silently until permission is granted; asking here
    // shows the system prompt once and is a no-op when already granted.
    if (!await requestPermission()) return;
    await showInstant(
      id: 2,
      title: percent >= 100 ? 'Budget exceeded!' : 'Budget warning',
      body: percent >= 100
          ? 'You\'ve exceeded your monthly budget ($currencySymbol ${spent.toStringAsFixed(0)} / $currencySymbol ${limit.toStringAsFixed(0)})'
          : 'You\'ve used ${percent.toStringAsFixed(0)}% of your monthly budget.',
    );
  }

  // ── Monthly report ────────────────────────────────────────────────────────

  /// Sends last month's summary once, the first time the app runs in a new
  /// month. It cannot be scheduled for the 1st ahead of time: the numbers only
  /// exist once the app has loaded them.
  Future<void> showMonthlyReport({
    required List<TransactionModel> transactions,
    required String currencySymbol,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('notif_monthly_report') ?? true)) return;
    final now = DateTime.now();
    final last = DateTime(now.year, now.month - 1);
    final key = '${last.year}-${last.month}';
    if (prefs.getString('report_last_month') == key) return;
    final body = monthlyReport(transactions, last, currencySymbol);
    if (body == null) return;
    await prefs.setString('report_last_month', key);
    if (!await requestPermission()) return;
    await showInstant(id: 3, title: 'Your monthly report', body: body);
  }

  // ── Cancel all ────────────────────────────────────────────────────────────

  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }
}

/// The next [hour]:[minute] on the phone's own clock, as a UTC instant.
///
/// `tz.local` is UTC unless something sets it, so building the time in
/// `tz.local` scheduled 20:00 UTC (01:30 in Sri Lanka). Working in Dart's
/// local DateTime and handing the plugin the same instant avoids needing the
/// device's zone name.
// ponytail: daily repeats match the UTC time, so across a DST change the
// reminder shifts an hour; add flutter_timezone + setLocalLocation if needed.
tz.TZDateTime nextDailyReminder(DateTime now, int hour, int minute) {
  var next = DateTime(now.year, now.month, now.day, hour, minute);
  if (next.isBefore(now)) {
    next = DateTime(now.year, now.month, now.day + 1, hour, minute);
  }
  return tz.TZDateTime.from(next, tz.UTC);
}
