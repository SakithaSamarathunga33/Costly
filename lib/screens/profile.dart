import '../widgets/feedback/tappable.dart';
import '../utils/image_url.dart';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/profile_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/savings_goal_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/sms_inbox_provider.dart';
import '../providers/transaction_provider.dart';
import '../services/app_lock_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/top_toast.dart';
import '../widgets/app_animations.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/aurora_backdrop.dart';
import '../widgets/layout/aurora_page_header.dart';
import '../widgets/layout/section_header.dart';
import 'data_actions.dart';
import 'profile_actions.dart';
import 'main_shell.dart';

class _Item {
  const _Item(this.icon, this.title, this.onTap,
      {this.subtitle = '', this.value = '', this.destructive = false});
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  /// Muted line under the title.
  final String subtitle;

  /// Trailing value shown before the chevron.
  final String value;
  final bool destructive;
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  /// Kept as a static: Edit profile opens the same sheet.
  static void showPhotoOptions(BuildContext context) =>
      showProfilePhotoOptions(context);

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        // Rebuilds the list when the App lock rows change.
        listenable: Listenable.merge([AppLock.enabled, AppLock.grace]),
        builder: (context, _) => _build(context),
      );

  Widget _build(BuildContext context) {
    final colors = context.colors;
    final authProvider = Provider.of<ProfileProvider>(context);
    final txProvider = Provider.of<TransactionProvider>(context);
    final smsInbox = context.watch<SmsInboxProvider>();
    final themeProvider = Provider.of<ThemeProvider>(context);

    final groups = <(String, List<_Item>)>[
      (
        'Money tools',
        [
          _Item(Symbols.target_rounded, 'Budgets',
              () => Navigator.pushNamed(context, '/budget_settings'),
              subtitle: 'Set limits and track your spending'),
          _Item(Symbols.repeat_rounded, 'Recurring',
              () => Navigator.pushNamed(context, '/recurring_transactions'),
              subtitle: 'Manage your recurring income & expenses'),
          _Item(Symbols.savings_rounded, 'Savings goals',
              () => Navigator.pushNamed(context, '/savings_goals'),
              subtitle: 'Plan and achieve your goals'),
          _Item(Symbols.handshake_rounded, 'Debts & loans',
              () => Navigator.pushNamed(context, '/debts'),
              subtitle: 'Track your debts and repayments'),
          _Item(
              Symbols.credit_card_rounded,
              'Pay later · Koko, Mintpay, Payzy',
              () =>
                  Navigator.pushNamed(context, '/debts', arguments: 'paylater'),
              subtitle: 'Track your buy now pay later accounts'),
          if (smsInbox.supported)
            _Item(Symbols.sms_rounded, 'Bank SMS',
                () => Navigator.pushNamed(context, '/sms_inbox'),
                subtitle: 'Find transactions in your bank alerts',
                value: smsInbox.enabled ? 'On' : 'Off'),
          _Item(Symbols.account_balance_wallet_rounded, 'Wallets',
              () => Navigator.pushNamed(context, '/wallets'),
              subtitle: 'Manage your accounts and wallets'),
          _Item(Symbols.category_rounded, 'Categories',
              () => Navigator.pushNamed(context, '/categories'),
              subtitle: 'Edit category colours and icons'),
        ],
      ),
      (
        'Preferences',
        [
          _Item(Symbols.notifications_rounded, 'Notifications',
              () => Navigator.pushNamed(context, '/notification_settings'),
              subtitle: 'Transaction alerts and updates'),
          _Item(
            Symbols.dark_mode_rounded,
            'Appearance',
            () => showThemePicker(context, themeProvider),
            subtitle: 'Light / Dark mode and theme',
            value: switch (themeProvider.mode) {
              ThemeMode.dark => 'Dark',
              ThemeMode.light => 'Light',
              ThemeMode.system => 'System',
            },
          ),
          _Item(
            Symbols.payments_rounded,
            'Currency',
            () => showCurrencyPicker(context, authProvider),
            subtitle: 'Used for every amount in the app',
            value:
                '${getCurrencySymbol(authProvider.userCurrency)} (${authProvider.userCurrency})',
          ),
          _Item(
            Symbols.lock_rounded,
            'App lock',
            () async {
              final error = await AppLock.setEnabled(!AppLock.enabled.value);
              if (!context.mounted) return;
              if (error != null) {
                showTopToast(context, error, isError: true);
                return;
              }
              showTopToast(context,
                  AppLock.enabled.value ? 'App lock on' : 'App lock off');
            },
            value: AppLock.enabled.value ? 'On' : 'Off',
            subtitle: 'Protect your data',
          ),
          if (AppLock.enabled.value)
            _Item(Symbols.timer_rounded, 'Lock after',
                () => showGracePicker(context),
                value: graceLabel(AppLock.grace.value),
                subtitle: 'Lock again after leaving the app'),
        ],
      ),
      (
        'Your data',
        [
          _Item(Symbols.cloud_download_rounded, 'Back up data',
              () => backUpData(context),
              subtitle: 'Save one file to keep somewhere safe'),
          _Item(Symbols.settings_backup_restore_rounded,
              'Restore from a backup', () => restoreData(context),
              subtitle: 'Replace this phone\'s data with a backup file'),
          _Item(Symbols.picture_as_pdf_rounded, 'Export PDF statement',
              () => exportPdf(context, authProvider, txProvider),
              subtitle: 'Download your transaction reports'),
          _Item(Symbols.mop_rounded, 'Erase all data',
              () => eraseAllData(context),
              subtitle: 'Delete every record on this phone', destructive: true),
        ],
      ),
      (
        'About',
        [
          _Item(
              Symbols.privacy_tip_rounded,
              'Privacy policy',
              () => launchUrl(Uri.parse(kPrivacyPolicyUrl),
                  mode: LaunchMode.externalApplication),
              subtitle: 'How your data is handled'),
        ],
      ),
    ];

    return Scaffold(
      backgroundColor: colors.background,
      body: ListView(
        padding: const EdgeInsets.only(bottom: kGlassNavClearance),
        children: [
          // A tab, so no back button; the hero scrolls away with the page.
          const AuroraHero(
            child: AuroraPageHeader(
              title: 'Profile',
              subtitle: 'Manage your profile and preferences',
              showBack: false,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: staggered([
                _profileCard(context, authProvider, txProvider),
                for (final g in groups) ...[
                  const SizedBox(height: 16),
                  _group(context, g.$1, g.$2),
                ],
                const SizedBox(height: 28),
                Center(
                  child: FutureBuilder<PackageInfo>(
                    future: PackageInfo.fromPlatform(),
                    builder: (context, snap) => Text(
                      snap.hasData ? 'Costly v${snap.data!.version}' : 'Costly',
                      style: AppTypography.bodySmall
                          .copyWith(fontSize: 12, color: colors.textSecondary),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  /// Avatar, name and Edit on top; the Transactions / Budgets / Goals counts
  /// in a row below, split by hairlines.
  Widget _profileCard(BuildContext context, ProfileProvider authProvider,
      TransactionProvider txProvider) {
    final colors = context.colors;
    final name =
        authProvider.userName.isNotEmpty ? authProvider.userName : 'User';
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    final budget = Provider.of<BudgetProvider>(context).budget;
    final budgetCount = budget == null
        ? 0
        : (budget.overall > 0 ? 1 : 0) +
            budget.categories.values.where((v) => v > 0).length;
    final goalCount = Provider.of<SavingsGoalProvider>(context).goals.length;
    final photo = authProvider.userProfilePicUrl;
    Widget split() => Container(width: 1, height: 36, color: colors.border);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              Tappable(
                label: 'Change profile photo',
                radius: AppRadius.full,
                onTap: () => showPhotoOptions(context),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: colors.pillGradient,
                        image: photo != null
                            ? DecorationImage(
                                image: avatarImage(photo), fit: BoxFit.cover)
                            : null,
                      ),
                      child: photo != null
                          ? null
                          : Text(
                              initials.isEmpty ? 'U' : initials,
                              style: AppTypography.titleLarge
                                  .copyWith(color: Colors.white),
                            ),
                    ),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: colors.surfaceVariant,
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.surface, width: 2),
                        ),
                        child: Icon(Symbols.photo_camera_rounded,
                            size: 14, color: colors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.titleMedium
                          .copyWith(fontSize: 18, color: colors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Saved only on this phone',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall
                          .copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Tappable(
                label: 'Edit profile',
                radius: AppRadius.full,
                onTap: () => Navigator.pushNamed(context, '/edit_profile'),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: colors.surfaceVariant,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Symbols.edit_rounded,
                        size: 16, color: colors.lavender),
                    const SizedBox(width: 6),
                    Text('Edit',
                        style: AppTypography.labelLarge
                            .copyWith(color: colors.lavender)),
                  ]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, thickness: 1, color: colors.border),
          const SizedBox(height: 10),
          Row(
            children: [
              _stat(context, '${txProvider.allTransactions.length}',
                  'Transactions',
                  highlight: true, onTap: () {
                final tabs = TabSwitcher.maybeOf(context);
                if (tabs != null) return tabs.select(1);
                Navigator.pushNamed(context, '/transactions_history');
              }),
              split(),
              _stat(context, '$budgetCount', 'Budgets',
                  onTap: () =>
                      Navigator.pushNamed(context, '/budget_settings')),
              split(),
              _stat(context, '$goalCount', 'Goals',
                  onTap: () => Navigator.pushNamed(context, '/savings_goals')),
            ],
          ),
        ],
      ),
    );
  }

  /// A label over its figure in the profile card; tapping opens that list.
  Widget _stat(BuildContext context, String value, String label,
      {bool highlight = false, required VoidCallback onTap}) {
    final colors = context.colors;
    return Expanded(
      child: Tappable(
        label: '$value $label',
        radius: AppRadius.sm,
        onTap: onTap,
        child: Column(
          children: [
            // Shrinks rather than truncates: "Transactions" in a third of
            // the card at 2x text.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  maxLines: 1,
                  style: AppTypography.bodySmall
                      .copyWith(color: colors.textSecondary)),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: AppTypography.moneyStyle(MoneySize.title).copyWith(
                      color: highlight ? colors.lavender : colors.textPrimary)),
            ),
          ],
        ),
      ),
    );
  }

  /// One card per group: the sentence-case title, then its rows split by
  /// hairlines.
  Widget _group(BuildContext context, String title, List<_Item> items) {
    final colors = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.card(colors),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
            child: SectionHeader(label: title),
          ),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Divider(
                  height: 1,
                  thickness: 1,
                  indent: 64,
                  endIndent: 14,
                  color: colors.border),
            _row(context, items[i]),
          ],
        ],
      ),
    );
  }

  /// One line normally. At large text a multi-word title wraps; a single
  /// word shrinks to fit rather than breaking mid-word or ending in "…".
  Widget _title(_Item item, Color ink, bool large) {
    final text = Text(
      item.title,
      maxLines: large && item.title.contains(' ') ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.labelLarge
          .copyWith(fontWeight: FontWeight.w600, color: ink),
    );
    if (!large || item.title.contains(' ')) return text;
    return FittedBox(
        fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: text);
  }

  Widget _row(BuildContext context, _Item item) {
    final colors = context.colors;
    final ink = item.destructive ? colors.danger : colors.textPrimary;
    // At large text the value would squeeze the title to a stub, so it drops
    // under the title instead of sitting beside it.
    final stackValue = item.value.isNotEmpty &&
        MediaQuery.textScalerOf(context).scale(16) / 16 > 1.3;
    final valueStyle =
        AppTypography.bodyMedium.copyWith(color: colors.textSecondary);
    return InkWell(
      onTap: item.onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
          child: Row(
            children: [
              // Neutral tile: purple is the accent, not the language.
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: item.destructive
                      ? colors.dangerTint
                      : colors.surfaceVariant,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(item.icon, size: 20, color: ink),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _title(item, ink, stackValue),
                    if (stackValue) ...[
                      const SizedBox(height: 2),
                      Text(item.value, maxLines: 1, style: valueStyle),
                    ],
                    if (item.subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall
                            .copyWith(color: colors.textSecondary),
                      ),
                    ],
                  ],
                ),
              ),
              if (item.value.isNotEmpty && !stackValue) ...[
                const SizedBox(width: 8),
                // The title keeps the flexible space; the value takes what
                // it needs, capped so a long one cannot crowd the title out.
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 110),
                  child: Text(item.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: valueStyle),
                ),
              ],
              const SizedBox(width: 6),
              Icon(Symbols.chevron_right_rounded,
                  size: 20, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
