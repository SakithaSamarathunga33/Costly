import 'package:shared_preferences/shared_preferences.dart';
import '../models/debt_model.dart';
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
    const initSettings =
        InitializationSettings(android: androidSettings, iOS: iosSettings);

    await _plugin.initialize(settings: initSettings);
    _initialized = true;
  }

  /// Whether notifications can show right now, without asking. Unknown
  /// platforms (tests) count as allowed.
  Future<bool> notificationsAllowed() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return true;
    return await android.areNotificationsEnabled() ?? false;
  }

  Future<bool> requestPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      final granted = await android.requestNotificationsPermission();
      return granted ?? false;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<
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
          // Amounts stay off a locked screen.
          visibility: NotificationVisibility.private,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  // ── Daily reminder ────────────────────────────────────────────────────────
  // Reminders are inexact: Play limits exact alarms to alarm/calendar apps,
  // and a few minutes' drift does not matter for "log your expenses".

  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
    String title = 'Time to log your expenses!',
    String body = 'Stay on top of your finances — add today\'s transactions.',
  }) async {
    await _plugin.cancel(id: 1); // replace the existing daily reminder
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
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  /// Re-schedules the daily reminder from the saved settings, for after a
  /// [cancelAll] that was only meant to clear account-specific reminders.
  Future<void> restoreDailyReminder() async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('notif_daily_enabled') ?? false)) return;
    await scheduleDailyReminder(
      hour: prefs.getInt('notif_daily_hour') ?? 20,
      minute: prefs.getInt('notif_daily_minute') ?? 0,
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
    if (!await requestPermission()) return;
    await showInstant(id: 3, title: 'Your monthly report', body: body);
    // Only after it was shown: a failed show retries on the next launch.
    await prefs.setString('report_last_month', key);
  }

  // ── Pay-later installment reminders ───────────────────────────────────────

  /// What the last successful [syncInstallmentReminders] left scheduled
  /// (see [InstallmentPlan.key]); null when unknown.
  String? _lastReminderSync;

  /// Brings the pending installment reminders in line with the current plans.
  /// Idempotent, so it runs after every fetch, add, payment and delete; a
  /// call that would change nothing since the last one returns at once.
  /// Scheduling an id again replaces it, so only reminders that must no
  /// longer exist (paid, or already past) are cancelled.
  Future<void> syncInstallmentReminders(
    List<DebtModel> debts, {
    required String currencySymbol,
  }) async {
    final plan =
        planInstallmentReminders(debts, DateTime.now(), currencySymbol);
    if (plan.key == _lastReminderSync) return;
    for (final id in plan.cancel) {
      await _plugin.cancel(id: id);
    }
    if (plan.schedule.isNotEmpty && !await requestPermission()) return;
    for (final r in plan.schedule) {
      await _plugin.zonedSchedule(
        id: r.id,
        title: r.title,
        body: r.body,
        scheduledDate: r.at,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'costly_general',
            'General',
            channelDescription: 'General Costly notifications',
            importance: Importance.high,
            priority: Priority.high,
            visibility: NotificationVisibility.private,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
    _lastReminderSync = plan.key;
  }

  Future<void> cancelInstallmentReminders(DebtModel d) async {
    _lastReminderSync = null;
    for (var i = 0; i < d.installments && i < kMaxReminderInstallments; i++) {
      await _plugin.cancel(id: installmentReminderId(d.id, i));
    }
  }

  // ── Cancel all ────────────────────────────────────────────────────────────

  Future<void> cancelAll() async {
    _lastReminderSync = null;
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

/// 09:00 on the phone's clock, two days before [due].
tz.TZDateTime installmentReminderTime(DateTime due) =>
    tz.TZDateTime.from(DateTime(due.year, due.month, due.day - 2, 9), tz.UTC);

/// One installment reminder to schedule.
class InstallmentReminder {
  const InstallmentReminder(this.id, this.at, this.title, this.body);
  final int id;
  final tz.TZDateTime at;
  final String title;
  final String body;
}

/// What [NotificationService.syncInstallmentReminders] must do: [cancel]
/// reminders that should no longer exist, [schedule] the ones still ahead.
class InstallmentPlan {
  const InstallmentPlan(this.cancel, this.schedule);
  final List<int> cancel;
  final List<InstallmentReminder> schedule;

  /// Same key, same notifications: lets a repeat sync do nothing.
  String get key => '${cancel.join(',')}|'
      '${schedule.map((r) => '${r.id}@${r.at.millisecondsSinceEpoch}:${r.body}').join(';')}';
}

/// Works out the reminders for every pay-later plan in [debts]. Pure, so it
/// can be tested and compared without touching the notification plugin.
InstallmentPlan planInstallmentReminders(
  List<DebtModel> debts,
  DateTime now,
  String currencySymbol,
) {
  final cancel = <int>[];
  final schedule = <InstallmentReminder>[];
  for (final d in debts.where((d) => d.isPayLater)) {
    final paid = d.paidInstallments;
    final part = (d.installmentAmount * 100).round();
    for (var i = 0; i < d.installments && i < kMaxReminderInstallments; i++) {
      final id = installmentReminderId(d.id, i);
      final at = installmentReminderTime(d.installmentDue(i));
      if (i < paid || !at.isAfter(now)) {
        cancel.add(id);
        continue;
      }
      // Cents, so the last part's remainder carries no float sliver.
      final cents = i == d.installments - 1
          ? (d.totalAmount * 100).round() - part * i
          : part;
      schedule.add(InstallmentReminder(
        id,
        at,
        '${d.person} payment due in 2 days',
        '${d.name} · $currencySymbol ${(cents / 100).toStringAsFixed(2)} '
            '(${i + 1} of ${d.installments})',
      ));
    }
  }
  return InstallmentPlan(cancel, schedule);
}

/// Installments per plan that get a reminder. Each plan owns a block of this
/// many ids, so installment ids never run into the next plan's block.
const kMaxReminderInstallments = 64;

/// Stable per-installment notification id. IDs 1-3 are taken by the daily
/// reminder, budget alert and monthly report, so plans start at 1000. Two
/// plans can still share a block when their 20-bit hashes collide (about one
/// in a million per pair).
int installmentReminderId(String debtId, int installment) {
  var h = 0x811C9DC5; // FNV-1a: String.hashCode is not promised stable
  for (final c in debtId.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
  }
  return 1000 + (h & 0xFFFFF) * kMaxReminderInstallments + installment;
}
