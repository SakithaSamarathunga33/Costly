import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/notification_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/top_toast.dart';
import '../widgets/inputs/app_switch.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import 'package:material_symbols_icons/symbols.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  bool _dailyReminder = false;
  bool _budgetAlerts = true;
  bool _monthlyReport = true;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 20, minute: 0);
  bool _loading = true;

  static const _keyEnabled = 'notif_daily_enabled';
  static const _keyHour = 'notif_daily_hour';
  static const _keyMinute = 'notif_daily_minute';
  static const _keyAlerts = 'notif_budget_alerts';
  static const _keyReport = 'notif_monthly_report';

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _dailyReminder = prefs.getBool(_keyEnabled) ?? false;
      _budgetAlerts = prefs.getBool(_keyAlerts) ?? true;
      _monthlyReport = prefs.getBool(_keyReport) ?? true;
      _reminderTime = TimeOfDay(
        hour: prefs.getInt(_keyHour) ?? 20,
        minute: prefs.getInt(_keyMinute) ?? 0,
      );
      _loading = false;
    });
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyEnabled, _dailyReminder);
    await prefs.setBool(_keyAlerts, _budgetAlerts);
    await prefs.setBool(_keyReport, _monthlyReport);
    await prefs.setInt(_keyHour, _reminderTime.hour);
    await prefs.setInt(_keyMinute, _reminderTime.minute);
  }

  Future<void> _toggleDailyReminder(bool value) async {
    final svc = NotificationService();
    try {
      if (value) {
        final granted = await svc.requestPermission();
        if (!mounted) return;
        if (!granted) {
          showTopToast(context, 'Notification permission denied',
              isError: true);
          return;
        }
        await svc.scheduleDailyReminder(
            hour: _reminderTime.hour, minute: _reminderTime.minute);
      } else {
        await svc.cancelDailyReminder();
      }
    } catch (e) {
      debugPrint('Daily reminder: $e');
      if (mounted) {
        showTopToast(context, "Couldn't change the daily reminder",
            isError: true);
      }
      return;
    }
    if (!mounted) return;
    setState(() => _dailyReminder = value);
    await _savePrefs();
    if (mounted) {
      showTopToast(
          context,
          value
              ? 'Daily reminder set for ${_reminderTime.format(context)}'
              : 'Daily reminder disabled');
    }
  }

  Future<void> _toggleAlerts(bool value) async {
    setState(() => _budgetAlerts = value);
    await _savePrefs();
  }

  Future<void> _toggleReport(bool value) async {
    setState(() => _monthlyReport = value);
    await _savePrefs();
  }

  Future<void> _pickTime() async {
    final picked =
        await showTimePicker(context: context, initialTime: _reminderTime);
    if (picked == null || !mounted) return;
    if (_dailyReminder) {
      try {
        await NotificationService()
            .scheduleDailyReminder(hour: picked.hour, minute: picked.minute);
      } catch (e) {
        debugPrint('Daily reminder: $e');
        if (mounted) {
          showTopToast(context, "Couldn't change the reminder time",
              isError: true);
        }
        return;
      }
      if (!mounted) return;
    }
    setState(() => _reminderTime = picked);
    await _savePrefs();
    if (mounted) showTopToast(context, 'Reminder time updated');
  }

  Widget _switchRow(BuildContext context, String title, String sub, bool value,
      ValueChanged<bool> onChanged) {
    final colors = context.colors;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: AppTypography.labelLarge.copyWith(
                      fontWeight: FontWeight.w500, color: colors.textPrimary)),
              const SizedBox(height: 2),
              Text(sub,
                  style: AppTypography.bodySmall
                      .copyWith(fontSize: 12, color: colors.textSecondary)),
            ],
          ),
        ),
        AppSwitch(value: value, onChanged: onChanged),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return AppScaffold(
      topBar: const AppTopBar.standard(title: 'Notifications'),
      body: ListView(
        padding: const EdgeInsets.only(top: 10, bottom: AppSpacing.xxxl),
        children: [
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: _switchRow(
                      context,
                      'Enable daily reminder',
                      "A gentle nudge to log today's spending",
                      _dailyReminder,
                      _toggleDailyReminder),
                ),
                Divider(height: 1, color: colors.border),
                Opacity(
                  opacity: _dailyReminder ? 1 : 0.45,
                  child: InkWell(
                    onTap: _dailyReminder ? _pickTime : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                                color: colors.surfaceVariant,
                                borderRadius: BorderRadius.circular(11)),
                            child: Icon(Symbols.schedule_rounded,
                                size: 18, color: colors.lavender),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text('Reminder time',
                                style: AppTypography.labelLarge.copyWith(
                                    fontWeight: FontWeight.w500,
                                    color: colors.textPrimary)),
                          ),
                          Text(_reminderTime.format(context),
                              style: AppTypography.bodyMedium
                                  .copyWith(color: colors.textSecondary)),
                          const SizedBox(width: 6),
                          Icon(Symbols.chevron_right_rounded,
                              size: 16, color: colors.textSecondary),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: _switchRow(
                context,
                'Budget exceeded alerts',
                'Get notified when you go over a limit',
                _budgetAlerts,
                _toggleAlerts),
          ),
          const SizedBox(height: 16),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: _switchRow(
                context,
                'Monthly report',
                "Last month's spending, when a new month starts",
                _monthlyReport,
                _toggleReport),
          ),
        ],
      ),
    );
  }
}
