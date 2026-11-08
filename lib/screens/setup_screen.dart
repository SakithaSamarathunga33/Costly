import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../providers/profile_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../services/app_lock_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/inputs/currency_list.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/layout/app_scaffold.dart' show kContentMaxWidth;
import '../widgets/layout/auth_header.dart';
import 'data_actions.dart';

const _kStepCount = 3;

/// First launch only: says where the data lives, warns that only a backup can
/// bring it back, then collects the little the app needs. The splash sends
/// the user here until a profile exists.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _nameController = TextEditingController();
  final _nameFocus = FocusNode();
  int _step = 0;
  String _currency = 'USD';
  String? _nameError;
  bool _busy = false;

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _goTo(int step) => setState(() => _step = step);

  void _openApp() => Navigator.pushNamedAndRemoveUntil(
      context, '/home_dashboard', (_) => false);

  Future<void> _restore() async {
    setState(() => _busy = true);
    final restored = await restoreData(context, confirmReplace: false);
    if (!mounted) return;
    setState(() => _busy = false);
    if (restored) _openApp();
  }

  Future<void> _finish() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Enter your name');
      _nameFocus.requestFocus();
      return;
    }
    setState(() => _busy = true);
    final profile = context.read<ProfileProvider>();
    final transactions = context.read<TransactionProvider>();
    final wallets = context.read<WalletProvider>();
    final saved = await profile.completeSetup(name: name, currency: _currency);
    if (!saved) {
      if (mounted) {
        setState(() => _busy = false);
        showTopToast(context, profile.error ?? "Couldn't save that",
            isError: true);
      }
      return;
    }
    // The splash skipped these while there was no profile.
    await Future.wait([
      transactions.fetchTransactions(profile.userId),
      wallets.fetch(profile.userId),
    ]);
    if (mounted) _openApp();
  }

  Future<void> _toggleLock() async {
    final error = await AppLock.setEnabled(!AppLock.enabled.value);
    if (error != null && mounted) showTopToast(context, error, isError: true);
  }

  void _pickCurrency() {
    showAppBottomSheet<void>(
      context,
      title: 'Currency',
      child: Builder(
        builder: (sheet) => CurrencyList(
          selected: _currency,
          onPick: (code) {
            Navigator.pop(sheet);
            setState(() => _currency = code);
          },
        ),
      ),
    );
  }

  Widget _content() => switch (_step) {
        0 => const _IntroStep(key: ValueKey(0)),
        1 => const _BackupStep(key: ValueKey(1)),
        _ => _DetailsStep(
            key: const ValueKey(2),
            nameController: _nameController,
            nameFocus: _nameFocus,
            nameError: _nameError,
            onNameChanged: () {
              if (_nameError != null) setState(() => _nameError = null);
            },
            currency: _currency,
            onPickCurrency: _pickCurrency,
            onToggleLock: _toggleLock,
          ),
      };

  List<Widget> _actions() => switch (_step) {
        0 => [
            AppButton(label: 'Continue', onPressed: () => _goTo(1)),
            const SizedBox(height: 8),
            AppButton(
              label: 'Restore from a backup',
              variant: AppButtonVariant.text,
              loading: _busy,
              onPressed: _busy ? null : _restore,
            ),
          ],
        1 => [AppButton(label: 'I understand', onPressed: () => _goTo(2))],
        _ => [
            AppButton(
              label: 'Start using Costly',
              trailingArrow: true,
              loading: _busy,
              onPressed: _busy ? null : _finish,
            ),
          ],
      };

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo(_step - 1);
      },
      child: Scaffold(
        backgroundColor: colors.background,
        body: Stack(
          children: [
            const AuthOrb(),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TopBar(
                          step: _step,
                          onBack: _step == 0 ? null : () => _goTo(_step - 1)),
                      Expanded(
                        child: SingleChildScrollView(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                          child: AnimatedSwitcher(
                            duration: AppMotion.of(context, AppMotion.normal),
                            switchInCurve: AppMotion.entrance,
                            switchOutCurve: AppMotion.standard,
                            layoutBuilder: (current, previous) => Stack(
                              alignment: Alignment.topLeft,
                              children: [
                                ...previous,
                                if (current != null) current
                              ],
                            ),
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0.04, 0),
                                  end: Offset.zero,
                                ).animate(animation),
                                child: child,
                              ),
                            ),
                            child: _content(),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _actions(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.step, required this.onBack});

  final int step;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 24, 0),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: onBack == null
                ? null
                : Tappable(
                    label: 'Back',
                    radius: AppRadius.full,
                    onTap: onBack!,
                    child: Center(
                      child: Icon(Symbols.arrow_back_rounded,
                          size: 24, color: colors.textPrimary),
                    ),
                  ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              label: 'Step ${step + 1} of $_kStepCount',
              excludeSemantics: true,
              child: Row(
                children: [
                  for (var i = 0; i < _kStepCount; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: AnimatedContainer(
                        duration: AppMotion.of(context, AppMotion.normal),
                        curve: AppMotion.standard,
                        height: 4,
                        decoration: BoxDecoration(
                          color: i <= step ? colors.lavender : colors.border,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title,
              style: AppTypography.displayLarge
                  .copyWith(fontSize: 40, color: colors.textPrimary)),
        ),
        const SizedBox(height: 12),
        Text(subtitle,
            style: AppTypography.bodyLarge.copyWith(
                fontWeight: FontWeight.w400, color: colors.textSecondary)),
      ],
    );
  }
}

/// One plain statement: an icon, a bold line and the detail under it.
class _Point extends StatelessWidget {
  const _Point(this.icon, this.title, this.detail);

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 24, color: colors.lavender),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: AppTypography.titleMedium
                        .copyWith(color: colors.textPrimary)),
                const SizedBox(height: 2),
                Text(detail,
                    style: AppTypography.bodyMedium
                        .copyWith(color: colors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IntroStep extends StatelessWidget {
  const _IntroStep({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AuthHeader(
          title: 'Your money stays on this phone',
          subtitle:
              'Everything you enter is saved on this device and nowhere else.',
        ),
        SizedBox(height: 8),
        _Point(Symbols.no_accounts_rounded, 'No account, no sign-in',
            'Open the app and start. There is nothing to remember.'),
        _Point(Symbols.cloud_off_rounded, 'Nothing goes to a server',
            'Costly has no internet access, so your records stay here.'),
        _Point(Symbols.photo_library_rounded, 'Photos stay here too',
            'Receipts and your profile picture are kept with your records.'),
      ],
    );
  }
}

class _BackupStep extends StatelessWidget {
  const _BackupStep({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(
          title: 'Keep a backup',
          subtitle:
              'If this phone is lost or reset, or Costly is uninstalled, your records are gone and nobody can get them back.',
        ),
        SizedBox(height: 8),
        _Point(Symbols.cloud_download_rounded, 'Save a backup file',
            'Profile, then Back up data, makes one file with everything in it.'),
        _Point(Symbols.folder_managed_rounded, 'Keep it somewhere safe',
            'Google Drive, a computer, wherever you choose. That copy is yours to look after.'),
        _Point(Symbols.settings_backup_restore_rounded, 'Restore it any time',
            'On a new phone, open Costly and choose Restore from a backup.'),
      ],
    );
  }
}

class _DetailsStep extends StatelessWidget {
  const _DetailsStep({
    super.key,
    required this.nameController,
    required this.nameFocus,
    required this.nameError,
    required this.onNameChanged,
    required this.currency,
    required this.onPickCurrency,
    required this.onToggleLock,
  });

  final TextEditingController nameController;
  final FocusNode nameFocus;
  final String? nameError;
  final VoidCallback onNameChanged;
  final String currency;
  final VoidCallback onPickCurrency;
  final VoidCallback onToggleLock;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final rowTitle =
        AppTypography.titleMedium.copyWith(color: colors.textPrimary);
    final rowDetail =
        AppTypography.bodySmall.copyWith(color: colors.textSecondary);
    final option = kCurrencyOptions.firstWhere((c) => c['code'] == currency);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Heading(
          title: 'A few details',
          subtitle: 'These stay on this phone too. You can change them later.',
        ),
        const SizedBox(height: 28),
        AppTextField(
          label: 'Your name',
          controller: nameController,
          focusNode: nameFocus,
          errorText: nameError,
          onChanged: (_) => onNameChanged(),
          prefixIcon: Symbols.person_rounded,
          hint: 'What should we call you?',
          autofillHints: const [AutofillHints.name],
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: 12),
        Tappable(
          label: 'Currency, ${option['name']}',
          radius: AppRadius.sm,
          onTap: onPickCurrency,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Currency', style: rowTitle),
                      Text('Used for every amount in the app',
                          style: rowDetail),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text('${option['symbol']} ($currency)',
                      style: AppTypography.labelLarge
                          .copyWith(color: colors.textPrimary)),
                ),
                Icon(Symbols.chevron_right_rounded,
                    size: 22, color: colors.textSecondary),
              ],
            ),
          ),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: AppLock.enabled,
          builder: (_, locked, __) => MergeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('App lock', style: rowTitle),
                      Text('Ask for your fingerprint, face or screen lock',
                          style: rowDetail),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Switch(value: locked, onChanged: (_) => onToggleLock()),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
