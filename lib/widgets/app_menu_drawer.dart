import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../providers/auth_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_animations.dart';

/// Right-side navigation drawer: gradient identity header, then the screens
/// that don't fit the four-tab nav bar, grouped into rounded section cards.
///
/// Opened from the nav bar's "You" tab via `Scaffold.openEndDrawer`, so it
/// slides in from the right. Every screen hosting the nav bar carries one.
class AppMenuDrawer extends StatelessWidget {
  const AppMenuDrawer({super.key});

  /// Each row gets its own accent so the list reads as a map rather than a
  /// column of identical tiles. `tone` resolves against the theme below.
  static const _sections = [
    (
      title: 'MONEY',
      items: [
        (
          label: 'Income',
          sub: 'Everything coming in',
          route: '/income_list',
          icon: Symbols.trending_up_rounded,
          tone: _Tone.income,
        ),
        (
          label: 'Expenses',
          sub: 'Where it went',
          route: '/expense_list',
          icon: Symbols.trending_down_rounded,
          tone: _Tone.expense,
        ),
        (
          label: 'Recurring',
          sub: 'Repeating income & bills',
          route: '/recurring_transactions',
          icon: Symbols.autorenew_rounded,
          tone: _Tone.info,
        ),
      ],
    ),
    (
      title: 'PLANNING',
      items: [
        (
          label: 'Budgets',
          sub: 'Monthly spending limits',
          route: '/budget_settings',
          icon: Symbols.account_balance_wallet_rounded,
          tone: _Tone.primary,
        ),
        (
          label: 'Savings Goals',
          sub: 'Put money aside',
          route: '/savings_goals',
          icon: Symbols.savings_rounded,
          tone: _Tone.success,
        ),
        (
          label: 'Debts',
          sub: 'Owed by you or to you',
          route: '/debts',
          icon: Symbols.handshake_rounded,
          tone: _Tone.accent,
        ),
      ],
    ),
    (
      title: 'ACCOUNT',
      items: [
        (
          label: 'Profile',
          sub: 'Name, photo, currency, theme',
          route: '/profile',
          icon: Symbols.person_rounded,
          tone: _Tone.primary,
        ),
        (
          label: 'Notifications',
          sub: 'Daily reminder & budget alerts',
          route: '/notification_settings',
          icon: Symbols.notifications_rounded,
          tone: _Tone.warning,
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Drawer(
      backgroundColor: colors.background,
      elevation: 0,
      width: MediaQuery.of(context).size.width * 0.84,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(AppRadius.xl),
          bottomLeft: Radius.circular(AppRadius.xl),
        ),
      ),
      child: Column(
        children: [
          const _Header(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
              children: [
                for (final section in _sections) ...[
                  _SectionLabel(title: section.title),
                  Container(
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: colors.border),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < section.items.length; i++) ...[
                          if (i > 0)
                            Divider(
                              height: 1,
                              thickness: 1,
                              indent: 68,
                              color: colors.border,
                            ),
                          _MenuRow(
                            label: section.items[i].label,
                            sub: section.items[i].sub,
                            icon: section.items[i].icon,
                            tone: section.items[i].tone,
                            first: i == 0,
                            last: i == section.items.length - 1,
                            route: section.items[i].route,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg, top: 2),
            child: FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snap) => Text(
                snap.hasData ? 'Costly · v${snap.data!.version}' : 'Costly',
                style: AppTypography.bodySmall
                    .copyWith(fontSize: 12, color: colors.textDisabled),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _Tone { primary, accent, income, expense, info, success, warning }

/// Tone → (icon colour, tile background). One place to retune the palette.
({Color ink, Color tint}) _resolve(_Tone tone, AppColors c) {
  switch (tone) {
    case _Tone.primary:
      return (ink: c.primary, tint: c.primaryContainer);
    case _Tone.accent:
      return (ink: c.accentInk, tint: c.accentContainer);
    case _Tone.income:
      return (ink: c.income, tint: c.incomeTint);
    case _Tone.expense:
      return (ink: c.expense, tint: c.expenseTint);
    case _Tone.info:
      return (ink: c.info, tint: c.info.withValues(alpha: 0.14));
    case _Tone.success:
      return (ink: c.success, tint: c.success.withValues(alpha: 0.14));
    case _Tone.warning:
      return (ink: c.warningInk, tint: c.warningTint);
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final auth = context.watch<AuthProvider>();
    final initials = auth.userName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        MediaQuery.of(context).padding.top + AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      decoration: BoxDecoration(
        gradient: colors.heroGradient,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(AppRadius.xl),
          bottomLeft: Radius.circular(AppRadius.lg),
          bottomRight: Radius.circular(AppRadius.lg),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'COSTLY',
                style: AppTypography.labelSmall.copyWith(
                  letterSpacing: 2.4,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.65),
                ),
              ),
              const Spacer(),
              // Closing from inside the sheet, for thumbs that never reach the
              // scrim on a tall phone.
              Semantics(
                button: true,
                label: 'Close menu',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.pop(context),
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Icon(Symbols.close_rounded,
                        size: 22, color: Colors.white.withValues(alpha: 0.8)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, '/profile');
                },
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.45), width: 2),
                  ),
                  child: CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors.white.withValues(alpha: 0.22),
                    backgroundImage: auth.userProfilePicUrl != null
                        ? NetworkImage(auth.userProfilePicUrl!)
                        : null,
                    child: auth.userProfilePicUrl == null
                        ? Text(initials.isEmpty ? 'U' : initials,
                            style: AppTypography.titleLarge
                                .copyWith(fontSize: 20, color: Colors.white))
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      auth.userName.isEmpty ? 'Costly user' : auth.userName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.titleLarge
                          .copyWith(fontSize: 19, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      auth.userEmail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.75)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          AnimatedTap(
            onTap: () {
              Navigator.pop(context);
              Navigator.pushNamed(context, '/profile');
            },
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(AppRadius.full),
                border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('View profile',
                      style: AppTypography.labelMedium
                          .copyWith(color: Colors.white)),
                  const SizedBox(width: 4),
                  const Icon(Symbols.arrow_forward_rounded,
                      size: 16, color: Colors.white),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, AppSpacing.lg, 4, AppSpacing.sm),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 12,
            decoration: BoxDecoration(
              color: colors.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            title,
            style: AppTypography.labelSmall.copyWith(
              fontSize: 11,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.label,
    required this.sub,
    required this.icon,
    required this.tone,
    required this.route,
    required this.first,
    required this.last,
  });

  final String label;
  final String sub;
  final IconData icon;
  final _Tone tone;
  final String route;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = _resolve(tone, colors);
    final radius = BorderRadius.vertical(
      top: Radius.circular(first ? AppRadius.md : 0),
      bottom: Radius.circular(last ? AppRadius.md : 0),
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: radius,
        onTap: () {
          Navigator.pop(context);
          Navigator.pushNamed(context, route);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: AppSpacing.md),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: palette.tint,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(icon, size: 21, color: palette.ink),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppTypography.bodyLarge.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall
                          .copyWith(fontSize: 12, color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(Symbols.chevron_right_rounded,
                  size: 20, color: colors.textDisabled),
            ],
          ),
        ),
      ),
    );
  }
}
