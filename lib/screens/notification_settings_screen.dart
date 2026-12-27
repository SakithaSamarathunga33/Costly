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
import '../widgets/layout/moon_disc.dart';
import '../widgets/layout/open_list.dart';
import '../widgets/layout/aurora_page_header.dart';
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

  /// Profile-style settings row: neutral icon tile, title over a muted
  /// subtitle, and [trailing] (a switch or a value) on the right.
  Widget _row(BuildContext context,
      {required IconData icon,
      required String title,
      required String sub,
      required Widget trailing}) {
    final colors = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 68),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 12, 10),
        child: Row(
          children: [
            Icon(icon, size: 24, color: colors.textPrimary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: AppTypography.labelLarge.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary)),
                  const SizedBox(height: 2),
                  Text(sub,
                      style: AppTypography.bodySmall
                          .copyWith(color: colors.textSecondary)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing,
          ],
        ),
      ),
    );
  }

  // MergeSemantics so the switch is announced with its row's title.
  Widget _switchRow(BuildContext context, IconData icon, String title,
          String sub, bool value, ValueChanged<bool> onChanged) =>
      MergeSemantics(
        child: _row(context,
            icon: icon,
            title: title,
            sub: sub,
            trailing: AppSwitch(value: value, onChanged: onChanged)),
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final rows = [
      _switchRow(
          context,
          Symbols.notifications_active_rounded,
          'Daily reminder',
          "A nudge to add today's spending",
          _dailyReminder,
          _toggleDailyReminder),
      Opacity(
        opacity: _dailyReminder ? 1 : 0.45,
        child: InkWell(
          onTap: _dailyReminder ? _pickTime : null,
          child: _row(context,
              icon: Symbols.schedule_rounded,
              title: 'Time',
              sub: 'When the reminder arrives',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_reminderTime.format(context),
                      style: AppTypography.bodyMedium
                          .copyWith(color: colors.textSecondary)),
                  const SizedBox(width: 6),
                  Icon(Symbols.chevron_right_rounded,
                      size: 20, color: colors.textSecondary),
                ],
              )),
        ),
      ),
      _switchRow(context, Symbols.target_rounded, 'Budget alerts',
          'At 80% and 100% of the month', _budgetAlerts, _toggleAlerts),
      _switchRow(context, Symbols.calendar_month_rounded, 'Monthly report',
          'When you open Costly in a new month', _monthlyReport, _toggleReport),
    ];
    return AppScaffold(
      aurora: const AuroraPageHeader(
          title: 'Notifications', subtitle: 'Only what is worth knowing'),
      body: ListView(
        padding: const EdgeInsets.only(top: 4, bottom: AppSpacing.xxxl),
        children: [
          AppCard(
            padding: EdgeInsets.zero,
            child: OpenList(indent: 56, children: rows),
          ),
          const SizedBox(height: 24),
          Text('What an alert looks like',
              style: AppTypography.bodySmall
                  .copyWith(color: colors.textSecondary)),
          const SizedBox(height: 8),
          _sample(colors),
        ],
      ),
    );
  }

  /// The words `NotificationService.showBudgetAlert` really sends.
  Widget _sample(AppColors colors) => Opacity(
        opacity: _budgetAlerts ? 1 : 0.45,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: colors.lavender.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: colors.lavender.withValues(alpha: 0.18)),
          ),
          child: Row(
            children: [
              const MoonDisc(lit: 0.2, size: 30),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Budget warning',
                        style: AppTypography.labelLarge.copyWith(
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary)),
                    const SizedBox(height: 2),
                    Text("You've used 80% of your monthly budget.",
                        style: AppTypography.bodySmall.copyWith(
                            color: colors.textPrimary.withValues(alpha: 0.75))),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
