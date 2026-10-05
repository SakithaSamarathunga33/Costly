import 'dart:math';
import '../widgets/feedback/tappable.dart';
import '../utils/image_url.dart';
import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:open_file/open_file.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/auth_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/category_provider.dart';
import '../providers/debt_provider.dart';
import '../providers/recurring_transaction_provider.dart';
import '../providers/savings_goal_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../services/app_lock_service.dart';
import '../services/cloudinary_service.dart';
import '../services/notification_service.dart';
import '../services/session_cleanup.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/statement_pdf.dart';
import '../utils/top_toast.dart';
import '../widgets/app_animations.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/inputs/search_field.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import 'main_shell.dart';

/// Everything an ended session leaves on the phone: every provider's data,
/// exported statements, scheduled reminders (installment texts name debts) and
/// Firestore's on-device cache (wiped on the next start). Reads the providers
/// before the first await, so it is safe to call and then navigate.
Future<void> wipeLocalSession(BuildContext context,
    {bool keepDailyReminder = true}) async {
  for (final clear in <VoidCallback>[
    context.read<TransactionProvider>().clear,
    context.read<CategoryProvider>().clear,
    context.read<BudgetProvider>().clear,
    context.read<DebtProvider>().clear,
    context.read<SavingsGoalProvider>().clear,
    context.read<RecurringTransactionProvider>().clear,
    context.read<WalletProvider>().clear,
  ]) {
    clear();
  }
  await deleteStatements();
  try {
    final notifications = NotificationService();
    await notifications.cancelAll();
    // The daily "log your expenses" nudge is not account data.
    if (keepDailyReminder) await notifications.restoreDailyReminder();
  } catch (e) {
    debugPrint('Reminder cleanup: $e');
  }
  await markFirestoreCacheForClearing();
}

class _Item {
  const _Item(this.icon, this.title, this.onTap,
      {this.subtitle = '',
      this.tone,
      this.value = '',
      this.destructive = false});
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  /// Muted line under the title.
  final String subtitle;

  /// Icon tile tint; lavender when null.
  final Color? tone;

  /// Trailing value shown before the chevron.
  final String value;
  final bool destructive;
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  // ── Photo ──────────────────────────────────────────────────────────────

  static void showPhotoOptions(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    showAppBottomSheet<void>(
      context,
      title: 'Change Profile Picture',
      child: Builder(builder: (ctx) {
        Widget row(IconData icon, String label, ImageSource source) => InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndUploadImage(context, authProvider, source);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                          color: ctx.colors.surfaceVariant,
                          borderRadius: BorderRadius.circular(12)),
                      child: Icon(icon, color: ctx.colors.lavender, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Text(label,
                        style: AppTypography.labelLarge
                            .copyWith(color: ctx.colors.textPrimary)),
                  ],
                ),
              ),
            );
        return Column(children: [
          row(Symbols.photo_library_rounded, 'Choose from Gallery',
              ImageSource.gallery),
          row(Symbols.photo_camera_rounded, 'Take a Photo', ImageSource.camera),
        ]);
      }),
    );
  }

  static void _pickAndUploadImage(BuildContext context,
      AuthProvider authProvider, ImageSource source) async {
    try {
      final cloudinary = CloudinaryService();
      final imageFile = await cloudinary.pickImage(source: source);
      if (imageFile == null) return;
      if (!context.mounted) return;

      unawaited(showDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: context.colors.scrim,
        builder: (ctx) => Center(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: ctx.colors.surface,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(color: ctx.colors.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Material(
                  color: Colors.transparent,
                  child: Text('Uploading photo...',
                      style: AppTypography.labelLarge
                          .copyWith(color: ctx.colors.textPrimary)),
                ),
              ],
            ),
          ),
        ),
      ));

      final success = await authProvider.updateProfilePicture(imageFile);
      if (!context.mounted) return;
      Navigator.pop(context);
      if (success) {
        showTopToast(context, 'Profile picture updated!');
      } else {
        showTopToast(context, authProvider.error ?? 'Failed to upload image',
            isError: true);
      }
    } catch (e) {
      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      showTopToast(context, 'Error: ${e.toString()}', isError: true);
    }
  }

  // ── Account ────────────────────────────────────────────────────────────

  void _showChangePasswordSheet(
      BuildContext context, AuthProvider authProvider) {
    showAppBottomSheet<void>(
      context,
      title: 'Change Password',
      child: _ChangePasswordForm(
          authProvider: authProvider, parentContext: context),
    );
  }

  /// Wipes every record but keeps the account. Providers that only the
  /// dashboard boot-fetches (recurring, goals, debts, budget) are refreshed
  /// here, otherwise their screens would keep showing erased rows.
  Future<void> _showEraseDataDialog(
      BuildContext context, AuthProvider authProvider) async {
    final google = _isGoogleUser();
    final passwordCtrl = TextEditingController();
    final ok = await showConfirmDialog(
      context,
      title: 'Erase all data?',
      message:
          'Every transaction, budget, recurring entry, savings goal, debt and custom category will be permanently deleted. Your account stays, but this cannot be undone.',
      confirmLabel: 'Erase',
      destructive: true,
      icon: Symbols.mop_rounded,
      // Google accounts confirm in Google's own sign-in sheet instead.
      content: google
          ? null
          : AppTextField(
              label: 'Password',
              controller: passwordCtrl,
              hint: 'Enter your password to confirm',
              obscureText: true,
              showObscureToggle: true,
            ),
    );
    final password = passwordCtrl.text;
    passwordCtrl.dispose();
    if (!ok || !context.mounted) return;

    final userId = authProvider.userId;
    final erased =
        await authProvider.eraseAllData(password: google ? null : password);
    if (!context.mounted) return;
    if (!erased) {
      showTopToast(context, authProvider.error ?? 'Failed to erase data',
          isError: true);
      return;
    }
    final budgets = context.read<BudgetProvider>();
    final recurring = context.read<RecurringTransactionProvider>();
    final goals = context.read<SavingsGoalProvider>();
    final debts = context.read<DebtProvider>();
    final wallets = context.read<WalletProvider>();
    await wipeLocalSession(context);
    // The providers catch their own fetch errors into `error`.
    unawaited(budgets.fetchBudget(userId, DateTime.now()));
    unawaited(recurring.fetchAndProcess(userId));
    unawaited(goals.fetchGoals(userId));
    unawaited(debts.fetchDebts(userId));
    // Erase-all removed the wallets; fetch recreates the default.
    unawaited(wallets.fetch(userId));
    if (context.mounted) showTopToast(context, 'All data erased');
  }

  Future<void> _showDeleteAccountDialog(
      BuildContext context, AuthProvider authProvider) async {
    final google = _isGoogleUser();
    final passwordCtrl = TextEditingController();
    final ok = await showConfirmDialog(
      context,
      title: 'Delete account?',
      message:
          'This will permanently delete your account and all data. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
      icon: Symbols.delete_forever_rounded,
      content: google
          ? null
          : AppTextField(
              label: 'Password',
              controller: passwordCtrl,
              hint: 'Enter your password to confirm',
              obscureText: true,
              showObscureToggle: true,
            ),
    );
    final password = passwordCtrl.text;
    passwordCtrl.dispose();
    if (!ok || !context.mounted) return;
    final deleted =
        await authProvider.deleteAccount(password: google ? null : password);
    if (!context.mounted) return;
    if (deleted) {
      // Navigate first; the sweep reads the providers before its first await.
      final wipe = wipeLocalSession(context, keepDailyReminder: false);
      Navigator.pushNamedAndRemoveUntil(context, '/login_screen', (_) => false);
      await wipe;
    } else {
      showTopToast(context, authProvider.error ?? 'Failed to delete account',
          isError: true);
    }
  }

  bool _isGoogleUser() {
    try {
      final user = FirebaseAuth.instance.currentUser;
      return user?.providerData.any((p) => p.providerId == 'google.com') ??
          false;
    } catch (_) {
      return false; // Firebase not initialised (tests, preview harness)
    }
  }

  // ── Preferences ────────────────────────────────────────────────────────

  /// Pick a period, write the statement to the app's temp folder and
  /// open it; the viewer's own share button sends it on.
  Future<void> _exportPdf(BuildContext context, AuthProvider auth,
      TransactionProvider txProvider) async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: DateTimeRange(
        start: DateTime(now.year, now.month, 1),
        end: DateTime(now.year, now.month, now.day),
      ),
      helpText: 'Statement period',
    );
    if (range == null || !context.mounted) return;
    try {
      final bytes = await buildStatementPdf(
        transactions: txProvider.allTransactions,
        range: range,
        name: auth.userName.isNotEmpty ? auth.userName : 'Costly user',
        currencySymbol: auth.currencySymbol,
        regular: await rootBundle.load('assets/fonts/Geist-Regular.ttf'),
        bold: await rootBundle.load('assets/fonts/Geist-Bold.ttf'),
      );
      // The temp folder, not documents: the OS may clear it, and
      // deleteStatements() sweeps it on every start and sign-out.
      final dir = await getTemporaryDirectory();
      final fmt = DateFormat('yyyy-MM-dd');
      final stamp = '${fmt.format(range.start)}_${fmt.format(range.end)}';
      final file = File('${dir.path}/costly-statement-$stamp.pdf');
      await file.writeAsBytes(bytes);
      final result = await OpenFile.open(file.path);
      if (result.type != ResultType.done && context.mounted) {
        showTopToast(context, 'Saved, but no app could open the PDF',
            isError: true);
      }
    } catch (e) {
      debugPrint('PDF export: $e');
      if (context.mounted) {
        showTopToast(context, 'Could not create the statement', isError: true);
      }
    }
  }

  void _showThemePicker(BuildContext context, ThemeProvider themeProvider) {
    showAppBottomSheet<void>(
      context,
      title: 'Appearance',
      child: Builder(builder: (ctx) {
        final colors = ctx.colors;
        Widget option(ThemeMode mode, String label, Widget preview) {
          final on = themeProvider.mode == mode;
          return Expanded(
            child: Tappable(
              label: label,
              selected: on,
              radius: AppRadius.md,
              onTap: () {
                themeProvider.setMode(mode);
                Navigator.pop(ctx);
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: on
                      ? colors.primary
                          .withValues(alpha: colors.isDark ? 0.18 : 0.08)
                      : (colors.isDark
                          ? colors.surfaceVariant
                          : colors.surface),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                      color: on ? colors.lavender : colors.border,
                      width: on ? 1.5 : 1),
                ),
                child: Column(
                  children: [
                    SizedBox(
                        height: 62, width: double.infinity, child: preview),
                    const SizedBox(height: 10),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      if (on) ...[
                        Icon(Symbols.check_circle_rounded,
                            size: 16, fill: 1, color: colors.lavender),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelMedium.copyWith(
                                fontWeight: FontWeight.w700,
                                color:
                                    on ? colors.lavender : colors.textPrimary)),
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          );
        }

        Widget mini(Color bg, Color line, List<Color> grad) => Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 14,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      gradient: LinearGradient(colors: grad),
                    ),
                  ),
                  const SizedBox(height: 5),
                  FractionallySizedBox(
                    widthFactor: 0.7,
                    child: Container(
                        height: 7,
                        decoration: BoxDecoration(
                            color: line,
                            borderRadius: BorderRadius.circular(3))),
                  ),
                  const SizedBox(height: 5),
                  FractionallySizedBox(
                    widthFactor: 0.5,
                    child: Container(
                        height: 7,
                        decoration: BoxDecoration(
                            color: line,
                            borderRadius: BorderRadius.circular(3))),
                  ),
                ],
              ),
            );

        const lightBg = Color(0xFFF7F6FA);
        const lightLine = Color(0xFFE7E4EF);
        const darkBg = Color(0xFF0B0B14);
        const darkLine = Color(0xFF25253A);
        return Row(
          children: [
            option(
                ThemeMode.light,
                'Light',
                mini(lightBg, lightLine,
                    [const Color(0xFF3B2360), colors.primaryGradientEnd])),
            const SizedBox(width: 10),
            option(
                ThemeMode.dark,
                'Dark',
                mini(darkBg, darkLine,
                    [const Color(0xFF3B2360), colors.primaryGradientEnd])),
            const SizedBox(width: 10),
            option(
              ThemeMode.system,
              'System',
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  decoration: BoxDecoration(
                      border: Border.all(color: colors.border),
                      borderRadius: BorderRadius.circular(12)),
                  child: const Row(
                    children: [
                      Expanded(
                          child: ColoredBox(
                              color: lightBg, child: SizedBox.expand())),
                      Expanded(
                          child: ColoredBox(
                              color: darkBg, child: SizedBox.expand())),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  static String _graceLabel(Duration d) =>
      d == Duration.zero ? 'Immediately' : '${d.inMinutes} min';

  void _showGracePicker(BuildContext context) {
    showAppBottomSheet<void>(
      context,
      title: 'Lock after',
      child: Builder(builder: (ctx) {
        final colors = ctx.colors;
        return Column(
          children: [
            for (final d in AppLock.graceOptions)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onTap: () {
                    AppLock.setGrace(d);
                    Navigator.pop(ctx);
                  },
                  child: Ink(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 14),
                    decoration: BoxDecoration(
                      color: AppLock.grace.value == d
                          ? colors.primary
                              .withValues(alpha: colors.isDark ? 0.18 : 0.08)
                          : (colors.isDark
                              ? colors.surfaceVariant
                              : colors.surface),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                          color: AppLock.grace.value == d
                              ? colors.lavender
                              : colors.border),
                    ),
                    child: Row(
                      children: [
                        Icon(Symbols.timer_rounded,
                            size: 20, color: colors.textSecondary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                              d == Duration.zero
                                  ? 'Immediately'
                                  : 'After ${d.inMinutes} min in the background',
                              style: AppTypography.labelLarge
                                  .copyWith(color: colors.textPrimary)),
                        ),
                        if (AppLock.grace.value == d)
                          Icon(Symbols.check_circle_rounded,
                              fill: 1, color: colors.lavender),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }

  void _showCurrencyPicker(BuildContext context, AuthProvider authProvider) {
    showAppBottomSheet<void>(
      context,
      title: 'Currency',
      child: _CurrencyList(authProvider: authProvider, parentContext: context),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        // Rebuilds the list when the App lock rows change.
        listenable: Listenable.merge([AppLock.enabled, AppLock.grace]),
        builder: (context, _) => _build(context),
      );

  Widget _build(BuildContext context) {
    final colors = context.colors;
    final authProvider = Provider.of<AuthProvider>(context);
    final txProvider = Provider.of<TransactionProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final name =
        authProvider.userName.isNotEmpty ? authProvider.userName : 'User';
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    // amber-600 on paper: 3:1 for a glyph; gold on Midnight.
    final amber = colors.isDark ? colors.gold : const Color(0xFFD97706);
    final budget = Provider.of<BudgetProvider>(context).budget;
    final budgetCount = budget == null
        ? 0
        : (budget.overall > 0 ? 1 : 0) +
            budget.categories.values.where((v) => v > 0).length;
    final goalCount = Provider.of<SavingsGoalProvider>(context).goals.length;

    // Red and green only mean money, so rows that used them as decoration
    // take category-pool tones instead.
    final rose = colors.categoryTone(const Color(0xFFFB7185));
    final teal = colors.categoryTone(const Color(0xFF2DD4BF));

    final groups = <(String, List<_Item>)>[
      (
        'Money tools',
        [
          _Item(Symbols.target_rounded, 'Budgets',
              () => Navigator.pushNamed(context, '/budget_settings'),
              subtitle: 'Set limits and track your spending'),
          _Item(Symbols.repeat_rounded, 'Recurring',
              () => Navigator.pushNamed(context, '/recurring_transactions'),
              subtitle: 'Manage your recurring income & expenses',
              tone: colors.info),
          _Item(Symbols.savings_rounded, 'Savings goals',
              () => Navigator.pushNamed(context, '/savings_goals'),
              subtitle: 'Plan and achieve your goals', tone: rose),
          _Item(Symbols.handshake_rounded, 'Debts & loans',
              () => Navigator.pushNamed(context, '/debts'),
              subtitle: 'Track your debts and repayments', tone: teal),
          _Item(
              Symbols.credit_card_rounded,
              'Pay later · Koko, Mintpay, Payzy',
              () =>
                  Navigator.pushNamed(context, '/debts', arguments: 'paylater'),
              subtitle: 'Track your buy now pay later accounts',
              tone: amber),
          _Item(Symbols.account_balance_wallet_rounded, 'Wallets',
              () => Navigator.pushNamed(context, '/wallets'),
              subtitle: 'Manage your accounts and wallets'),
          _Item(Symbols.category_rounded, 'Categories',
              () => Navigator.pushNamed(context, '/categories'),
              subtitle: 'Edit category colours and icons', tone: colors.info),
          _Item(Symbols.picture_as_pdf_rounded, 'Export PDF statement',
              () => _exportPdf(context, authProvider, txProvider),
              subtitle: 'Download your transaction reports', tone: colors.info),
        ],
      ),
      (
        'App',
        [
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
            tone: rose,
          ),
          if (AppLock.enabled.value)
            _Item(Symbols.timer_rounded, 'Lock after',
                () => _showGracePicker(context),
                value: _graceLabel(AppLock.grace.value),
                subtitle: 'Lock again after leaving the app',
                tone: rose),
          _Item(Symbols.notifications_rounded, 'Notifications',
              () => Navigator.pushNamed(context, '/notification_settings'),
              subtitle: 'Transaction alerts and updates'),
          _Item(
            Symbols.dark_mode_rounded,
            'Appearance',
            () => _showThemePicker(context, themeProvider),
            subtitle: 'Light / Dark mode and theme',
            tone: colors.info,
            value: switch (themeProvider.mode) {
              ThemeMode.dark => 'Dark',
              ThemeMode.light => 'Light',
              ThemeMode.system => 'System',
            },
          ),
          _Item(
            Symbols.payments_rounded,
            'Currency',
            () => _showCurrencyPicker(context, authProvider),
            subtitle: 'Used for every amount in the app',
            tone: teal,
            value:
                '${getCurrencySymbol(authProvider.userCurrency)} (${authProvider.userCurrency})',
          ),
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
          _Item(
              Symbols.person_remove_rounded,
              'Data deletion request page',
              () => launchUrl(Uri.parse(kDeleteAccountUrl),
                  mode: LaunchMode.externalApplication),
              subtitle: 'Ask us to delete your data'),
          // Required by Flaticon's free licence for the category art.
          _Item(
              Symbols.palette_rounded,
              'Icon credits',
              () => launchUrl(Uri.parse('https://www.flaticon.com'),
                  mode: LaunchMode.externalApplication),
              subtitle: 'Category icons by Magnific from Flaticon'),
        ],
      ),
      (
        'Account',
        [
          if (!_isGoogleUser())
            _Item(Symbols.lock_rounded, 'Change password',
                () => _showChangePasswordSheet(context, authProvider),
                subtitle: 'Update your sign-in password'),
          _Item(Symbols.mop_rounded, 'Erase all data',
              () => _showEraseDataDialog(context, authProvider),
              subtitle: 'Delete every record, keep the account',
              destructive: true),
          _Item(Symbols.delete_forever_rounded, 'Delete account',
              () => _showDeleteAccountDialog(context, authProvider),
              subtitle: 'Remove your account for good', destructive: true),
        ],
      ),
    ];

    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl, 10, AppSpacing.xl, kGlassNavClearance),
              children: staggered([
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Profile',
                          style: AppTypography.screenTitle
                              .copyWith(color: colors.textPrimary)),
                      Text('Manage your account and preferences',
                          style: AppTypography.bodyMedium
                              .copyWith(color: colors.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    // A lavender wash deepening toward the bottom right,
                    // where the waves gather.
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.alphaBlend(
                            colors.primary
                                .withValues(alpha: colors.isDark ? 0.08 : 0.03),
                            colors.surface),
                        Color.alphaBlend(
                            colors.primary
                                .withValues(alpha: colors.isDark ? 0.24 : 0.13),
                            colors.surface),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: colors.border),
                    boxShadow: AppShadows.card(colors),
                  ),
                  child: Stack(children: [
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: const _AnimatedCardWaves(
                            key: ValueKey('profile-card-waves')),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Tappable(
                            label: 'Change profile photo',
                            radius: AppRadius.full,
                            onTap: () => showPhotoOptions(context),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  width: 72,
                                  height: 72,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: colors.pillGradient,
                                    image:
                                        authProvider.userProfilePicUrl != null
                                            ? DecorationImage(
                                                image: avatarImage(authProvider
                                                    .userProfilePicUrl!),
                                                fit: BoxFit.cover,
                                              )
                                            : null,
                                  ),
                                  child: authProvider.userProfilePicUrl != null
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
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      color: colors.surface,
                                      shape: BoxShape.circle,
                                      boxShadow: AppShadows.card(colors),
                                    ),
                                    child: Icon(Symbols.photo_camera_rounded,
                                        size: 15, color: colors.textPrimary),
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
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.titleMedium
                                                .copyWith(
                                                    fontSize: 18,
                                                    color: colors.textPrimary),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            [
                                              if (authProvider
                                                  .userEmail.isNotEmpty)
                                                authProvider.userEmail,
                                              if (_isGoogleUser()) 'Google',
                                            ].join(' · '),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.bodySmall
                                                .copyWith(
                                                    color: _cardInk(colors)),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Tappable(
                                      label: 'Edit profile',
                                      radius: AppRadius.full,
                                      onTap: () => Navigator.pushNamed(
                                          context, '/edit_profile'),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: colors.isDark
                                              ? colors.surfaceVariant
                                              : colors.surface,
                                          borderRadius: BorderRadius.circular(
                                              AppRadius.full),
                                        ),
                                        child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Symbols.edit_rounded,
                                                  size: 16,
                                                  color: colors.lavender),
                                              const SizedBox(width: 6),
                                              Text('Edit',
                                                  style: AppTypography
                                                      .labelLarge
                                                      .copyWith(
                                                          color:
                                                              colors.lavender)),
                                            ]),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    _stat(
                                        context,
                                        '${txProvider.allTransactions.length}',
                                        'Transactions',
                                        highlight: true, onTap: () {
                                      final tabs = TabSwitcher.maybeOf(context);
                                      if (tabs != null) return tabs.select(1);
                                      Navigator.pushNamed(
                                          context, '/transactions_history');
                                    }),
                                    const SizedBox(width: 8),
                                    _stat(context, '$budgetCount', 'Budgets',
                                        onTap: () => Navigator.pushNamed(
                                            context, '/budget_settings')),
                                    const SizedBox(width: 8),
                                    _stat(context, '$goalCount', 'Goals',
                                        onTap: () => Navigator.pushNamed(
                                            context, '/savings_goals')),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ]),
                ),
                for (final g in groups) ...[
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.only(left: 6, bottom: 8),
                    child: Text(
                      g.$1.toUpperCase(),
                      style: AppTypography.labelSmall.copyWith(
                          letterSpacing: 1.2, color: colors.textSecondary),
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: colors.border),
                      boxShadow: AppShadows.card(colors),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (var i = 0; i < g.$2.length; i++) ...[
                          if (i > 0)
                            Divider(
                                height: 1,
                                thickness: 1,
                                indent: 72,
                                endIndent: 14,
                                color: colors.border),
                          _row(context, g.$2[i]),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                AppButton(
                  label: authProvider.isLoading ? 'Logging out...' : 'Log Out',
                  icon: Symbols.logout_rounded,
                  variant: AppButtonVariant.outline,
                  onPressed: authProvider.isLoading
                      ? null
                      : () async {
                          // Providers are read before the first await.
                          final wipe = wipeLocalSession(context);
                          await authProvider.logout();
                          await wipe;
                          if (context.mounted) {
                            Navigator.pushNamedAndRemoveUntil(
                                context, '/login_screen', (route) => false);
                          }
                        },
                ),
                const SizedBox(height: 14),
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

  /// A figure over its label in the profile card; tapping opens that list.
  Widget _stat(BuildContext context, String value, String label,
      {bool highlight = false, required VoidCallback onTap}) {
    final colors = context.colors;
    return Expanded(
      child: Tappable(
        label: '$value $label',
        radius: AppRadius.sm,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: AppTypography.moneyStyle(MoneySize.title).copyWith(
                      color: highlight ? colors.lavender : colors.textPrimary)),
            ),
            // Shrinks rather than truncates: "Transactions" in a third of
            // the space beside the avatar.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(label,
                  maxLines: 1,
                  style: AppTypography.bodySmall
                      .copyWith(color: _cardInk(colors))),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, _Item item) {
    final colors = context.colors;
    final ink = item.destructive ? colors.danger : colors.textPrimary;
    final tone =
        item.destructive ? colors.danger : (item.tone ?? colors.textPrimary);
    return InkWell(
      onTap: item.onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: colors.isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(item.icon, size: 22, color: tone),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLarge
                          .copyWith(fontWeight: FontWeight.w600, color: ink),
                    ),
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
              if (item.value.isNotEmpty) ...[
                const SizedBox(width: 8),
                // Expanded, not Flexible: a loose child leaves the spare
                // width after the chevron, so the value drifted mid-row.
                Expanded(
                  child: Text(item.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: AppTypography.bodyMedium
                          .copyWith(color: colors.textSecondary)),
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

class _ChangePasswordForm extends StatefulWidget {
  const _ChangePasswordForm(
      {required this.authProvider, required this.parentContext});

  final AuthProvider authProvider;
  final BuildContext parentContext;

  @override
  State<_ChangePasswordForm> createState() => _ChangePasswordFormState();
}

class _ChangePasswordFormState extends State<_ChangePasswordForm> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_new.text != _confirm.text) {
      showTopToast(context, 'Passwords do not match', isError: true);
      return;
    }
    if (_new.text.length < 8) {
      showTopToast(context, 'Password must be at least 8 characters',
          isError: true);
      return;
    }
    final parent = widget.parentContext;
    final auth = widget.authProvider;
    Navigator.pop(context);
    final ok = await auth.changePassword(
        currentPassword: _current.text, newPassword: _new.text);
    if (!parent.mounted) return;
    showTopToast(
      parent,
      ok
          ? 'Password updated successfully'
          : (auth.error ?? 'Failed to change password'),
      isError: !ok,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppTextField(
          label: 'Current password',
          controller: _current,
          prefixIcon: Symbols.lock_rounded,
          obscureText: true,
          showObscureToggle: true,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'New password',
          controller: _new,
          prefixIcon: Symbols.lock_rounded,
          obscureText: true,
          showObscureToggle: true,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Confirm new password',
          controller: _confirm,
          prefixIcon: Symbols.lock_rounded,
          obscureText: true,
          showObscureToggle: true,
        ),
        const SizedBox(height: AppSpacing.xxl),
        AppButton(label: 'Update Password', onPressed: _submit),
      ],
    );
  }
}

class _CurrencyList extends StatefulWidget {
  const _CurrencyList(
      {required this.authProvider, required this.parentContext});

  final AuthProvider authProvider;
  final BuildContext parentContext;

  @override
  State<_CurrencyList> createState() => _CurrencyListState();
}

class _CurrencyListState extends State<_CurrencyList> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final q = _query.toLowerCase();
    final items = kCurrencyOptions
        .where((c) =>
            q.isEmpty ||
            (c['name'] ?? '').toLowerCase().contains(q) ||
            (c['code'] ?? '').toLowerCase().contains(q))
        .toList();
    return Column(
      children: [
        SearchField(
          controller: _searchCtrl,
          hint: 'Search currency',
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 8),
        for (final c in items)
          InkWell(
            onTap: () async {
              final parent = widget.parentContext;
              final auth = widget.authProvider;
              final selected = c['code'] == auth.userCurrency;
              Navigator.pop(context);
              if (selected) return;
              final ok = await auth.updateCurrency(c['code'] ?? 'USD');
              if (!parent.mounted) return;
              showTopToast(parent,
                  ok ? 'Currency updated!' : 'Failed to update currency',
                  isError: !ok);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: colors.border))),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: colors.surfaceVariant,
                        borderRadius: BorderRadius.circular(12)),
                    child: Text(c['symbol'] ?? '\$',
                        style: AppTypography.labelMedium.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c['name'] ?? '',
                            style: AppTypography.labelMedium.copyWith(
                                fontSize: 14, color: colors.textPrimary)),
                        Text(c['code'] ?? '',
                            style: AppTypography.bodySmall.copyWith(
                                fontSize: 12, color: colors.textSecondary)),
                      ],
                    ),
                  ),
                  if (c['code'] == widget.authProvider.userCurrency)
                    Icon(Symbols.check_rounded,
                        size: 21, color: colors.lavender),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Secondary ink on the profile card. textSecondary sits at 4.6:1 on the
/// bare card and drops under AA once the aurora drifts behind it; 75%
/// foreground keeps 5.2:1 or better across the whole loop in both themes.
Color _cardInk(AppColors colors) => colors.textPrimary.withValues(alpha: 0.75);

/// Loops [_CardWaves] every 12s. The ticker obeys [TickerMode], so it stops
/// while Profile is a hidden tab; under reduced motion it holds phase 0, a
/// still frame of the same aurora.
class _AnimatedCardWaves extends StatefulWidget {
  const _AnimatedCardWaves({super.key});

  @override
  State<_AnimatedCardWaves> createState() => _AnimatedCardWavesState();
}

class _AnimatedCardWavesState extends State<_AnimatedCardWaves>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(seconds: 12));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ctrl.value = 0;
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return CustomPaint(
      painter: _CardWaves(
        isDark: colors.isDark,
        primary: colors.primary,
        lavender: colors.lavender,
        phase: _ctrl,
      ),
    );
  }
}

/// The profile card's aurora: three soft colour blobs (brand purple, indigo,
/// pink) drifting on Lissajous paths, seven flowing lines sweeping up from
/// the bottom edge with a pulse of light running along each, and a few
/// particles rising and twinkling. Every term is periodic in [phase], so the
/// loop is seamless. Text sits on top in its usual inks, so the blob alphas
/// stay low enough in light mode for the email line to keep its contrast.
class _CardWaves extends CustomPainter {
  _CardWaves({
    required this.isDark,
    required this.primary,
    required this.lavender,
    required this.phase,
  }) : super(repaint: phase);

  final bool isDark;
  final Color primary;
  final Color lavender;
  final Animation<double> phase;

  static const _indigo = Color(0xFF818CF8); // indigo-400
  static const _pink = Color(0xFFF472B6); // pink-400

  /// Seeded scatter (LCG, as the splash does) so the particles never jump
  /// between builds: x, start y, size, twinkle speed.
  static final List<(double, double, double, int)> _particles = () {
    var seed = 11;
    double next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff;
    }

    return [
      for (var i = 0; i < 12; i++)
        (
          0.3 + next() * 0.68,
          next(),
          0.8 + next() * 1.3,
          1 + (next() * 3).floor()
        )
    ];
  }();

  void _blob(Canvas canvas, Offset c, double r, Color tone, double alpha) {
    final g = tone.withValues(alpha: alpha);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(colors: [g, g.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: c, radius: r)),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final a = 2 * pi * phase.value;
    final k = isDark ? 1.0 : 0.6;

    _blob(canvas, Offset(w * (0.85 + 0.08 * sin(a)), h * (0.1 + 0.15 * cos(a))),
        h * (1.0 + 0.1 * sin(2 * a)), primary, 0.42 * k);
    _blob(
        canvas,
        Offset(w * (0.55 + 0.15 * cos(a + 1)), h * (0.95 + 0.1 * sin(2 * a))),
        h * 0.85,
        _indigo,
        0.30 * k);
    _blob(
        canvas,
        Offset(
            w * (1.0 + 0.06 * sin(2 * a + 2)), h * (0.8 + 0.15 * sin(a + 2))),
        h * (0.7 + 0.08 * cos(a)),
        _pink,
        0.24 * k);

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..isAntiAlias = true;
    // The pulse's glow is a wide faint stroke under a crisp one: a
    // MaskFilter.blur here cost a blur pass per line per frame.
    final halo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    final pulse = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final lineAlpha = isDark ? 0.34 : 0.4;
    for (var i = 0; i < 7; i++) {
      final t = i * 0.065;
      final sway = 0.06 * sin(a - i * 0.5);
      final path = Path()
        ..moveTo(w * (0.36 + t), h + 2)
        ..cubicTo(w * (0.62 + t + sway), h * 0.72, w * (0.58 + t * 0.6 - sway),
            h * 0.22, w + 2, h * (0.02 + t * 1.1));
      stroke.color = lavender.withValues(alpha: lineAlpha * (1 - i * 0.1));
      canvas.drawPath(path, stroke);

      // A short bright run of light, each line a step behind the last.
      for (final m in path.computeMetrics()) {
        final at = ((phase.value + i / 7) % 1) * m.length;
        final run = m.extractPath(at, min(at + m.length * 0.12, m.length));
        halo.color = lavender.withValues(alpha: isDark ? 0.25 : 0.2);
        pulse.color = lavender.withValues(alpha: isDark ? 0.9 : 0.75);
        canvas
          ..drawPath(run, halo)
          ..drawPath(run, pulse);
      }
    }

    final dot = Paint();
    for (final (i, (x, y0, r, speed)) in _particles.indexed) {
      // Rises one card height per loop, wrapping at the top.
      final y = (y0 - phase.value) % 1;
      final twinkle = 0.5 + 0.5 * sin(a * speed + i);
      dot.color = (isDark ? Colors.white : lavender)
          .withValues(alpha: (isDark ? 0.7 : 0.55) * twinkle);
      canvas.drawCircle(Offset(w * x, h * y), r, dot);
    }
  }

  @override
  bool shouldRepaint(_CardWaves old) =>
      old.isDark != isDark ||
      old.primary != primary ||
      old.lavender != lavender ||
      old.phase != phase;
}
