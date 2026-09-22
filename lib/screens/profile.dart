import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import '../widgets/app_menu_drawer.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/category_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/recurring_transaction_provider.dart';
import '../providers/savings_goal_provider.dart';
import '../providers/debt_provider.dart';
import '../services/app_update_service.dart';
import '../services/cloudinary_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/app_animations.dart';
import '../widgets/floating_nav_bar.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/root_back_handler.dart';
import 'package:material_symbols_icons/symbols.dart';

class _Item {
  const _Item(this.icon, this.color, this.title, this.sub, this.onTap, {this.value = '', this.destructive = false});
  final IconData icon;
  final Color color;
  final String title;
  final String sub;
  final VoidCallback onTap;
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
                      decoration: BoxDecoration(color: ctx.colors.primaryContainer, borderRadius: BorderRadius.circular(12)),
                      child: Icon(icon, color: ctx.colors.primary, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Text(label, style: AppTypography.labelLarge.copyWith(color: ctx.colors.textPrimary)),
                  ],
                ),
              ),
            );
        return Column(children: [
          row(Symbols.photo_library_rounded, 'Choose from Gallery', ImageSource.gallery),
          row(Symbols.photo_camera_rounded, 'Take a Photo', ImageSource.camera),
        ]);
      }),
    );
  }

  static void _pickAndUploadImage(BuildContext context, AuthProvider authProvider, ImageSource source) async {
    try {
      final cloudinary = CloudinaryService();
      final imageFile = await cloudinary.pickImage(source: source);
      if (imageFile == null) return;
      if (!context.mounted) return;

      showDialog(
        context: context,
        barrierDismissible: false,
        barrierColor: context.colors.scrim,
        builder: (ctx) => Center(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: ctx.colors.surface, borderRadius: BorderRadius.circular(24)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Material(
                  color: Colors.transparent,
                  child: Text('Uploading photo...', style: AppTypography.labelLarge.copyWith(color: ctx.colors.textPrimary)),
                ),
              ],
            ),
          ),
        ),
      );

      final success = await authProvider.updateProfilePicture(imageFile);
      if (!context.mounted) return;
      Navigator.pop(context);
      if (success) {
        showTopToast(context, 'Profile picture updated!');
      } else {
        showTopToast(context, authProvider.error ?? 'Failed to upload image', isError: true);
      }
    } catch (e) {
      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      showTopToast(context, 'Error: ${e.toString()}', isError: true);
    }
  }

  // ── Account ────────────────────────────────────────────────────────────

  void _showChangePasswordSheet(BuildContext context, AuthProvider authProvider) {
    showAppBottomSheet<void>(
      context,
      title: 'Change Password',
      child: _ChangePasswordForm(authProvider: authProvider, parentContext: context),
    );
  }

  /// Wipes every record but keeps the account. Providers that only the
  /// dashboard boot-fetches (recurring, goals, debts, budget) are refreshed
  /// here, otherwise their screens would keep showing erased rows.
  Future<void> _showEraseDataDialog(BuildContext context, AuthProvider authProvider) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Erase all data?',
      message:
          'Every transaction, budget, recurring entry, savings goal, debt and custom category will be permanently deleted. Your account stays, but this cannot be undone.',
      confirmLabel: 'Erase',
      destructive: true,
      icon: Symbols.mop_rounded,
    );
    if (!ok || !context.mounted) return;

    final userId = authProvider.userId;
    final erased = await authProvider.eraseAllData();
    if (!context.mounted) return;
    if (!erased) {
      showTopToast(context, authProvider.error ?? 'Failed to erase data', isError: true);
      return;
    }
    context.read<TransactionProvider>().clear();
    context.read<CategoryProvider>().clear();
    context.read<BudgetProvider>().fetchBudget(userId, DateTime.now());
    context.read<RecurringTransactionProvider>().fetchAndProcess(userId);
    context.read<SavingsGoalProvider>().fetchGoals(userId);
    context.read<DebtProvider>().fetchDebts(userId);
    showTopToast(context, 'All data erased');
  }

  Future<void> _showDeleteAccountDialog(BuildContext context, AuthProvider authProvider) async {
    final passwordCtrl = TextEditingController();
    final ok = await showConfirmDialog(
      context,
      title: 'Delete account?',
      message: 'This will permanently delete your account and all data. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
      icon: Symbols.delete_forever_rounded,
      content: AppTextField(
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
    final deleted = await authProvider.deleteAccount(password: password);
    if (!context.mounted) return;
    if (deleted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login_screen', (_) => false);
    } else {
      showTopToast(context, authProvider.error ?? 'Failed to delete account', isError: true);
    }
  }

  bool _isGoogleUser() {
    try {
      final user = FirebaseAuth.instance.currentUser;
      return user?.providerData.any((p) => p.providerId == 'google.com') ?? false;
    } catch (_) {
      return false; // Firebase not initialised (tests, preview harness)
    }
  }

  // ── Preferences ────────────────────────────────────────────────────────

  void _showThemePicker(BuildContext context, ThemeProvider themeProvider) {
    showAppBottomSheet<void>(
      context,
      title: 'Appearance',
      child: Builder(builder: (ctx) {
        final colors = ctx.colors;
        Widget option(ThemeMode mode, String label, Widget preview) {
          final on = themeProvider.mode == mode;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                themeProvider.setMode(mode);
                Navigator.pop(ctx);
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: on ? colors.primaryContainer : Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: on ? colors.primary : colors.border, width: 2),
                ),
                child: Column(
                  children: [
                    SizedBox(height: 62, width: double.infinity, child: preview),
                    const SizedBox(height: 10),
                    Text(label, style: AppTypography.labelMedium.copyWith(fontWeight: FontWeight.w700, color: colors.textPrimary)),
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
                    child: Container(height: 7, decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(3))),
                  ),
                  const SizedBox(height: 5),
                  FractionallySizedBox(
                    widthFactor: 0.5,
                    child: Container(height: 7, decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(3))),
                  ),
                ],
              ),
            );

        const lightBg = Color(0xFFF7F6FB);
        const lightLine = Color(0xFFE7E3EF);
        const darkBg = Color(0xFF0F0D14);
        const darkLine = Color(0xFF2E2A38);
        return Row(
          children: [
            option(ThemeMode.light, 'Light', mini(lightBg, lightLine, const [Color(0xFF5D3891), Color(0xFF9B6BD6)])),
            const SizedBox(width: 10),
            option(ThemeMode.dark, 'Dark', mini(darkBg, darkLine, const [Color(0xFF3B2360), Color(0xFF7B52AB)])),
            const SizedBox(width: 10),
            option(
              ThemeMode.system,
              'System',
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  decoration: BoxDecoration(border: Border.all(color: colors.border), borderRadius: BorderRadius.circular(12)),
                  child: const Row(
                    children: [
                      Expanded(child: ColoredBox(color: lightBg, child: SizedBox.expand())),
                      Expanded(child: ColoredBox(color: darkBg, child: SizedBox.expand())),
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
  Widget build(BuildContext context) {
    final colors = context.colors;
    final authProvider = Provider.of<AuthProvider>(context);
    final txProvider = Provider.of<TransactionProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final name = authProvider.userName.isNotEmpty ? authProvider.userName : 'User';
    final initials = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();

    final groups = <(String, List<_Item>)>[
      (
        'Money tools',
        [
          _Item(Symbols.donut_small_rounded, colors.categoryPalette[0], 'Budget Settings', 'Set monthly spending limits',
              () => Navigator.pushNamed(context, '/budget_settings')),
          _Item(Symbols.autorenew_rounded, colors.categoryPalette[2], 'Recurring Transactions',
              'Manage repeating income & expenses', () => Navigator.pushNamed(context, '/recurring_transactions')),
          _Item(Symbols.savings_rounded, colors.categoryPalette[3], 'Savings Goals', 'Track progress toward financial goals',
              () => Navigator.pushNamed(context, '/savings_goals')),
          _Item(Symbols.handshake_rounded, colors.categoryPalette[1], 'Debts & Loans', 'Track money you owe or are owed',
              () => Navigator.pushNamed(context, '/debts')),
        ],
      ),
      (
        'Preferences',
        [
          _Item(Symbols.notifications_rounded, colors.categoryPalette[4], 'Notifications', 'Daily reminders & budget alerts',
              () => Navigator.pushNamed(context, '/notification_settings')),
          _Item(
            Symbols.contrast_rounded,
            colors.categoryPalette[7],
            'Appearance',
            'Light, dark or system',
            () => _showThemePicker(context, themeProvider),
            value: switch (themeProvider.mode) {
              ThemeMode.dark => 'Dark',
              ThemeMode.light => 'Light',
              ThemeMode.system => 'System',
            },
          ),
          _Item(
            Symbols.payments_rounded,
            colors.income,
            'Currency',
            '${getCurrencySymbol(authProvider.userCurrency)} (${authProvider.userCurrency})',
            () => _showCurrencyPicker(context, authProvider),
            value: getCurrencySymbol(authProvider.userCurrency),
          ),
        ],
      ),
      (
        'About',
        [
          _Item(Symbols.system_update_rounded, colors.categoryPalette[8], 'Check for updates', 'GitHub releases',
              () => AppUpdateService.checkForUpdate(context)),
        ],
      ),
      (
        'Account',
        [
          if (!_isGoogleUser())
            _Item(Symbols.lock_rounded, colors.textSecondary, 'Change Password', 'Update your account password',
                () => _showChangePasswordSheet(context, authProvider)),
          _Item(Symbols.mop_rounded, colors.warningInk, 'Erase All Data', 'Delete every record but keep your account',
              () => _showEraseDataDialog(context, authProvider),
              destructive: true),
          _Item(Symbols.delete_forever_rounded, colors.danger, 'Delete Account', 'Permanently delete your account and data',
              () => _showDeleteAccountDialog(context, authProvider),
              destructive: true),
        ],
      ),
    ];

    return RootBackHandler(
      child: Scaffold(
        backgroundColor: colors.background,
        endDrawer: const AppMenuDrawer(),
        body: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 10, AppSpacing.xl, kFloatingNavBarClearance),
                children: staggered([
                  Text('Profile',
                      style: AppTypography.titleLarge.copyWith(fontSize: 26, letterSpacing: -0.6, color: colors.textPrimary)),
                  const SizedBox(height: 18),
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: SizedBox(
                      width: double.infinity,
                      child: Column(
                        children: [
                          Semantics(
                            button: true,
                            label: 'Change profile photo',
                            excludeSemantics: true,
                            child: GestureDetector(
                            onTap: () => showPhotoOptions(context),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                CircleAvatar(
                                  radius: 42,
                                  backgroundColor: colors.primaryContainer,
                                  foregroundImage: authProvider.userProfilePicUrl != null
                                      ? NetworkImage(authProvider.userProfilePicUrl!)
                                      : null,
                                  child: Text(
                                    initials.isEmpty ? 'U' : initials,
                                    style: AppTypography.titleLarge.copyWith(fontSize: 28, color: colors.primary),
                                  ),
                                ),
                                Positioned(
                                  right: -2,
                                  bottom: -2,
                                  child: Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      color: colors.primary,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: colors.surface, width: 3),
                                    ),
                                    child: Icon(Symbols.photo_camera_rounded, size: 16, color: colors.isDark ? colors.onPrimary : Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          )),
                          const SizedBox(height: 12),
                          Text(name, style: AppTypography.titleLarge.copyWith(fontSize: 18, color: colors.textPrimary)),
                          const SizedBox(height: 2),
                          Text(
                            authProvider.userEmail.isNotEmpty ? authProvider.userEmail : 'user@example.com',
                            style: AppTypography.bodyMedium.copyWith(fontSize: 13, color: colors.textSecondary),
                          ),
                          const SizedBox(height: 12),
                          PillButton(
                            label: 'Edit Profile',
                            fontSize: 13,
                            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                            onPressed: () => Navigator.pushNamed(context, '/edit_profile'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  for (final g in groups) ...[
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Text(g.$1.toUpperCase(), style: AppTypography.labelSmall.copyWith(color: colors.textSecondary)),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: colors.border),
                        boxShadow: AppShadows.card(Theme.of(context).brightness),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (var i = 0; i < g.$2.length; i++) ...[
                            if (i > 0) Divider(height: 1, thickness: 1, color: colors.border),
                            _row(context, g.$2[i], subtitleOverride: g.$2[i].title == 'Check for updates'),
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
                            final catProvider = Provider.of<CategoryProvider>(context, listen: false);
                            await authProvider.logout();
                            txProvider.clear();
                            catProvider.clear();
                            if (context.mounted) {
                              Navigator.pushNamedAndRemoveUntil(context, '/login_screen', (route) => false);
                            }
                          },
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: FutureBuilder<PackageInfo>(
                      future: PackageInfo.fromPlatform(),
                      builder: (context, snap) => Text(
                        snap.hasData ? 'Costly v${snap.data!.version}' : 'Costly',
                        style: AppTypography.bodySmall.copyWith(fontSize: 12, color: colors.textSecondary),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            const FloatingNavBar(currentIndex: 3),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, _Item item, {bool subtitleOverride = false}) {
    final colors = context.colors;
    return InkWell(
      onTap: item.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: item.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(11)),
              child: Icon(item.icon, size: 19, color: item.color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: AppTypography.labelMedium.copyWith(
                      fontSize: 14,
                      color: item.destructive ? colors.danger : colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  if (subtitleOverride)
                    FutureBuilder<PackageInfo>(
                      future: PackageInfo.fromPlatform(),
                      builder: (context, snap) => Text(
                        snap.hasData ? 'Installed v${snap.data!.version} · ${item.sub}' : item.sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall.copyWith(fontSize: 12, color: colors.textSecondary),
                      ),
                    )
                  else
                    Text(
                      item.sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(fontSize: 12, color: colors.textSecondary),
                    ),
                ],
              ),
            ),
            if (item.value.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text(item.value,
                    style: AppTypography.labelMedium.copyWith(fontSize: 12, color: colors.textSecondary)),
              ),
            Icon(Symbols.chevron_right_rounded, size: 19, color: colors.textDisabled),
          ],
        ),
      ),
    );
  }
}

class _ChangePasswordForm extends StatefulWidget {
  const _ChangePasswordForm({required this.authProvider, required this.parentContext});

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
      showTopToast(context, 'Password must be at least 8 characters', isError: true);
      return;
    }
    final parent = widget.parentContext;
    final auth = widget.authProvider;
    Navigator.pop(context);
    final ok = await auth.changePassword(currentPassword: _current.text, newPassword: _new.text);
    if (!parent.mounted) return;
    showTopToast(
      parent,
      ok ? 'Password updated successfully' : (auth.error ?? 'Failed to change password'),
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
  const _CurrencyList({required this.authProvider, required this.parentContext});

  final AuthProvider authProvider;
  final BuildContext parentContext;

  @override
  State<_CurrencyList> createState() => _CurrencyListState();
}

class _CurrencyListState extends State<_CurrencyList> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final q = _query.toLowerCase();
    final items = kCurrencyOptions
        .where((c) => q.isEmpty || (c['name'] ?? '').toLowerCase().contains(q) || (c['code'] ?? '').toLowerCase().contains(q))
        .toList();
    return Column(
      children: [
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: colors.surfaceVariant, borderRadius: BorderRadius.circular(999)),
          child: Row(
            children: [
              Icon(Symbols.search_rounded, size: 19, color: colors.textDisabled),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  style: AppTypography.bodyLarge.copyWith(fontSize: 14, color: colors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Search currency',
                    hintStyle: AppTypography.bodyLarge.copyWith(fontSize: 14, color: colors.textSecondary),
                    isCollapsed: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
            ],
          ),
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
              showTopToast(parent, ok ? 'Currency updated!' : 'Failed to update currency', isError: !ok);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.border))),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: colors.surfaceVariant, borderRadius: BorderRadius.circular(12)),
                    child: Text(c['symbol'] ?? '\$',
                        style: AppTypography.labelMedium.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: colors.textPrimary)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c['name'] ?? '', style: AppTypography.labelMedium.copyWith(fontSize: 14, color: colors.textPrimary)),
                        Text(c['code'] ?? '', style: AppTypography.bodySmall.copyWith(fontSize: 12, color: colors.textSecondary)),
                      ],
                    ),
                  ),
                  if (c['code'] == widget.authProvider.userCurrency) Icon(Symbols.check_rounded, size: 21, color: colors.primary),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
