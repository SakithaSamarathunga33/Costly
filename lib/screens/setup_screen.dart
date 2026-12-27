import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../providers/profile_provider.dart';
import '../providers/sms_inbox_provider.dart' show smsReadingSupported;
import '../providers/transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../services/app_lock_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/countries.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/inputs/app_switch.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/inputs/country_list.dart';
import '../widgets/inputs/currency_list.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/layout/app_scaffold.dart' show kContentMaxWidth;
import '../widgets/layout/app_card.dart';
import '../widgets/layout/app_top_bar.dart' show CircleIconButton;
import '../widgets/layout/aurora_backdrop.dart';
import '../widgets/layout/moonrise.dart';
import 'data_actions.dart';

const _kStepCount = 4;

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
  String? _country;

  /// Follows the country until the user picks one.
  String _currency = 'USD';
  bool _currencyPicked = false;
  String? _nameError;
  bool _busy = false;

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _goTo(int step) => setState(() => _step = step);

  void _pickCountry(String code) => setState(() {
        _country = code;
        if (!_currencyPicked) _currency = currencyForCountry(code) ?? 'USD';
      });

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
    final saved = await profile.completeSetup(
        name: name, currency: _currency, country: _country);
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
            setState(() {
              _currency = code;
              _currencyPicked = true;
            });
          },
        ),
      ),
    );
  }

  Widget _content() => switch (_step) {
        0 => const _IntroStep(key: ValueKey(0)),
        1 => _CountryStep(
            key: const ValueKey(1),
            selected: _country,
            onPick: _pickCountry,
          ),
        2 => const _BackupStep(key: ValueKey(2)),
        _ => _DetailsStep(
            key: const ValueKey(3),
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
            AppButton(label: 'Get started', onPressed: () => _goTo(1)),
            const SizedBox(height: 8),
            AppButton(
              label: 'Restore from a backup',
              variant: AppButtonVariant.text,
              loading: _busy,
              onPressed: _busy ? null : _restore,
            ),
          ],
        1 => [
            AppButton(
                label: 'Continue',
                onPressed: _country == null ? null : () => _goTo(2)),
          ],
        2 => [AppButton(label: 'I understand', onPressed: () => _goTo(3))],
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
            // The sky fills the top and melts into the page.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: AspectRatio(
                aspectRatio: 4 / 5,
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        // The later steps have text over the clouds.
                        colors.background
                            .withValues(alpha: _step == 0 ? 0 : 0.55),
                        colors.background,
                      ],
                      stops: const [0.45, 0.98],
                    ),
                  ),
                  child: const AuroraBackdrop(),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TopBar(
                          onBack: _step == 0 ? null : () => _goTo(_step - 1)),
                      Expanded(
                        child: SingleChildScrollView(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                          child: AnimatedSwitcher(
                            duration: AppMotion.of(context, AppMotion.normal),
                            switchInCurve: AppMotion.entrance,
                            switchOutCurve: AppMotion.standard,
                            layoutBuilder: (current, previous) => Stack(
                              alignment: Alignment.topCenter,
                              // The first step's moon runs edge to edge.
                              clipBehavior: Clip.none,
                              children: [
                                // The outgoing step fades out silently.
                                for (final old in previous)
                                  ExcludeSemantics(child: old),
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
                      _StepDots(step: _step),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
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

/// Frosted back button on the aurora; empty on the first step, at the same
/// height so the content does not jump.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: SizedBox(
          height: 48,
          child: Align(
            alignment: Alignment.centerLeft,
            child: onBack == null
                ? null
                : CircleIconButton(
                    icon: Symbols.arrow_back_rounded,
                    label: 'Back',
                    glass: true,
                    onTap: onBack,
                  ),
          ),
        ),
      );
}

/// The step dots above the button; the current one is a lavender pill.
class _StepDots extends StatelessWidget {
  const _StepDots({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      label: 'Step ${step + 1} of $_kStepCount',
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < _kStepCount; i++)
            AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.normal),
              curve: AppMotion.standard,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: i == step ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == step
                    ? colors.lavender
                    : colors.textPrimary.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
            ),
        ],
      ),
    );
  }
}

/// Centred title and subtitle on the aurora: primary ink and 75% ink, never
/// textSecondary, so both hold AA on the artwork.
class _Heading extends StatelessWidget {
  const _Heading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      children: [
        const SizedBox(height: 12),
        // A live region, so a screen reader announces each new step's title.
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(title,
              textAlign: TextAlign.center,
              style: AppTypography.displayLarge
                  .copyWith(fontSize: 32, color: colors.textPrimary)),
        ),
        const SizedBox(height: 10),
        Text(subtitle,
            textAlign: TextAlign.center,
            style: AppTypography.bodyLarge.copyWith(
                fontWeight: FontWeight.w400,
                color: colors.textPrimary.withValues(alpha: 0.75))),
      ],
    );
  }
}

/// The step's emblem: a large lavender glyph on a frosted disc, standing in
/// for the board's 3D illustration.
class _Emblem extends StatelessWidget {
  const _Emblem(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: Container(
          width: 104,
          height: 104,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.surface.withValues(alpha: colors.isDark ? 0.32 : 0.6),
            border: Border.all(
                color: colors.isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : colors.border),
          ),
          child: Icon(icon, size: 48, color: colors.lavender, fill: 1),
        ),
      ),
    );
  }
}

/// Related rows in one card with hairline dividers between them.
class _Group extends StatelessWidget {
  const _Group(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: colors.border),
            children[i],
          ],
        ],
      ),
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
      padding: const EdgeInsets.all(16),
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
    final width = MediaQuery.sizeOf(context).width.clamp(0.0, kContentMaxWidth);
    // Shorter screens show less of the moon rather than push the text away.
    final scene = math.min(width, MediaQuery.sizeOf(context).height * 0.52);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: scene * 0.06),
        SizedBox(
          height: Moonrise.heightFor(scene),
          child: OverflowBox(maxWidth: width, child: Moonrise(width: scene)),
        ),
        const _Heading(
          title: 'Welcome to Costly',
          subtitle: 'Your money stays on this phone. No account, no servers.',
        ),
      ],
    );
  }
}

class _CountryStep extends StatelessWidget {
  const _CountryStep({super.key, required this.selected, required this.onPick});

  final String? selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(
          title: 'Where do you live?',
          subtitle: smsReadingSupported
              ? 'Sets your currency. In Sri Lanka, Costly can also read your '
                  'bank SMS if you turn it on.'
              : 'Sets your currency. You can change both later.',
        ),
        const SizedBox(height: 20),
        AppCard(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
          child: CountryList(
            selected: selected,
            suggested: deviceCountry(),
            height: math.max(220, MediaQuery.sizeOf(context).height * 0.38),
            onPick: onPick,
          ),
        ),
      ],
    );
  }
}

class _BackupStep extends StatelessWidget {
  const _BackupStep({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(
          title: 'Keep a backup',
          subtitle:
              'If this phone is lost or reset, or Costly is uninstalled, your records are gone and nobody can get them back.',
        ),
        // A box, not a padlock: the backup file is not encrypted.
        _Emblem(Symbols.inventory_2_rounded),
        _Group([
          _Point(Symbols.cloud_download_rounded, 'Save a backup file',
              'Profile, then Back up data, makes one file with everything in it.'),
          _Point(Symbols.folder_managed_rounded, 'Keep it somewhere safe',
              'Google Drive, a computer, wherever you choose. That copy is yours to look after.'),
          _Point(Symbols.settings_backup_restore_rounded, 'Restore it any time',
              'On a new phone, open Costly and choose Restore from a backup.'),
        ]),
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
        _Group([
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: AppTextField(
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
          ),
          Tappable(
            label: 'Currency, ${option['name']}',
            radius: 0,
            onTap: onPickCurrency,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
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
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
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
                    AppSwitch(value: locked, onChanged: (_) => onToggleLock()),
                  ],
                ),
              ),
            ),
          ),
        ]),
      ],
    );
  }
}
