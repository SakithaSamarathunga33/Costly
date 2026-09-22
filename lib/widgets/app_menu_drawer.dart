import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../providers/auth_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Right-side navigation drawer: gradient identity header, then the screens
/// that don't fit the four-tab nav bar, grouped by section.
///
/// Opened as `Scaffold.endDrawer`, so it slides in from the right.
class AppMenuDrawer extends StatelessWidget {
  const AppMenuDrawer({super.key});

  static const _sections = [
    (
      title: 'MONEY',
      items: [
        (
          label: 'Income',
          route: '/income_list',
          icon: Symbols.trending_up_rounded
        ),
        (
          label: 'Expenses',
          route: '/expense_list',
          icon: Symbols.trending_down_rounded
        ),
        (
          label: 'Recurring',
          route: '/recurring_transactions',
          icon: Symbols.autorenew_rounded
        ),
      ],
    ),
    (
      title: 'PLANNING',
      items: [
        (
          label: 'Budgets',
          route: '/budget_settings',
          icon: Symbols.account_balance_wallet_rounded
        ),
        (
          label: 'Savings Goals',
          route: '/savings_goals',
          icon: Symbols.savings_rounded
        ),
        (label: 'Debts', route: '/debts', icon: Symbols.handshake_rounded),
      ],
    ),
    (
      title: 'ACCOUNT',
      items: [
        (label: 'Profile', route: '/profile', icon: Symbols.person_rounded),
        (
          label: 'Notifications',
          route: '/notification_settings',
          icon: Symbols.notifications_rounded
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final auth = context.watch<AuthProvider>();

    return Drawer(
      backgroundColor: colors.background,
      width: MediaQuery.of(context).size.width * 0.82,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(AppRadius.lg),
          bottomLeft: Radius.circular(AppRadius.lg),
        ),
      ),
      child: Column(
        children: [
          _Header(auth: auth, colors: colors),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: 8),
              children: [
                for (final section in _sections) ...[
                  _SectionLabel(title: section.title, colors: colors),
                  for (final item in section.items)
                    _MenuRow(
                      label: item.label,
                      icon: item.icon,
                      colors: colors,
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.pushNamed(context, item.route);
                      },
                    ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg, top: 4),
            child: FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snap) => Text(
                snap.hasData ? 'Version ${snap.data!.version}' : 'Costly',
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

class _Header extends StatelessWidget {
  const _Header({required this.auth, required this.colors});

  final AuthProvider auth;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final initials = auth.userName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(AppSpacing.xl,
          MediaQuery.of(context).padding.top + AppSpacing.xxl, AppSpacing.xl, AppSpacing.xxl),
      decoration: BoxDecoration(
        gradient: colors.heroGradient,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(AppRadius.lg),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'COSTLY',
            style: AppTypography.labelSmall.copyWith(
              letterSpacing: 2,
              fontWeight: FontWeight.w700,
              color: colors.onPrimary.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              Navigator.pop(context);
              Navigator.pushNamed(context, '/profile');
            },
            child: CircleAvatar(
              radius: 32,
              backgroundColor: colors.onPrimary.withValues(alpha: 0.2),
              backgroundImage: auth.userProfilePicUrl != null
                  ? NetworkImage(auth.userProfilePicUrl!)
                  : null,
              child: auth.userProfilePicUrl == null
                  ? Text(initials.isEmpty ? 'U' : initials,
                      style: AppTypography.titleLarge
                          .copyWith(color: colors.onPrimary))
                  : null,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            auth.userName.isEmpty ? 'Costly user' : auth.userName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.titleLarge
                .copyWith(fontSize: 20, color: colors.onPrimary),
          ),
          const SizedBox(height: 2),
          Text(
            auth.userEmail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySmall
                .copyWith(color: colors.onPrimary.withValues(alpha: 0.75)),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, required this.colors});

  final String title;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.sm),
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
              letterSpacing: 1.2,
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
    required this.icon,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl, vertical: AppSpacing.sm),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(icon, size: 22, color: colors.primary),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Text(
                label,
                style: AppTypography.bodyLarge
                    .copyWith(color: colors.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
