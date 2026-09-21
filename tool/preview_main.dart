// Dev-only visual harness (not shipped): renders shared widgets in light + dark
// with real fonts so the design can be reviewed without Firebase login.
//   flutter build web --target tool/preview_main.dart
import 'package:flutter/material.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/theme/app_typography.dart';
import 'package:expense_tracker/widgets/feedback/app_button.dart';
import 'package:expense_tracker/widgets/feedback/empty_state.dart';
import 'package:expense_tracker/widgets/floating_nav_bar.dart';
import 'package:expense_tracker/widgets/inputs/app_text_field.dart';
import 'package:expense_tracker/widgets/inputs/filter_chip_row.dart';
import 'package:expense_tracker/widgets/layout/app_card.dart';
import 'package:expense_tracker/widgets/layout/section_header.dart';
import 'package:expense_tracker/widgets/money/balance_hero_card.dart';
import 'package:expense_tracker/widgets/money/date_group_header.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';
import 'package:expense_tracker/widgets/money/transaction_tile.dart';
import 'package:expense_tracker/widgets/progress/progress_bar_with_label.dart';

void main() => runApp(const _Preview());

class _Preview extends StatelessWidget {
  const _Preview();

  @override
  Widget build(BuildContext context) {
    // ?ts=1.3 previews the clamped maximum system font scale.
    final ts = double.tryParse(Uri.base.queryParameters['ts'] ?? '') ?? 1.0;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(ts)),
        child: child!,
      ),
      home: Scaffold(
        backgroundColor: const Color(0xFF888888),
        body: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Frame(theme: AppTheme.light),
            const SizedBox(width: 16),
            _Frame(theme: AppTheme.dark),
          ],
        ),
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.theme});
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: theme,
      child: Builder(builder: (context) {
        final c = context.colors;
        return SizedBox(
          width: 390,
          child: Material(
            color: c.background,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
              children: [
                Text('Good evening', style: AppTypography.bodyMedium.copyWith(color: c.textSecondary)),
                Text('Sakitha', style: AppTypography.titleLarge.copyWith(color: c.textPrimary)),
                const SizedBox(height: 16),
                const BalanceHeroCard(
                  balance: 12450.75,
                  income: 18200,
                  expense: 5749.25,
                  monthLabel: 'Sep 2026',
                  footnote: 'vs last month: income +12% · expenses −4%',
                  currencySymbol: 'Rs',
                ),
                const SizedBox(height: 16),
                const SizedBox(height: 20),
                const SectionHeader(label: 'Budget', trailingText: 'Edit'),
                const AppCard(
                  child: Column(children: [
                    ProgressBarWithLabel(label: 'Food & Dining', spent: 8200, limit: 10000, currencySymbol: 'Rs'),
                    SizedBox(height: 14),
                    ProgressBarWithLabel(label: 'Transport', spent: 4200, limit: 8000, currencySymbol: 'Rs'),
                    SizedBox(height: 14),
                    ProgressBarWithLabel(label: 'Shopping', spent: 12000, limit: 10000, currencySymbol: 'Rs'),
                  ]),
                ),
                const SizedBox(height: 20),
                const SectionHeader(label: 'Recent', trailingText: 'See all'),
                DateGroupHeader(date: DateTime.now(), net: -1250, currencySymbol: 'Rs'),
                const TransactionTile(title: 'Groceries', subtitle: 'Food · Today', amount: 1850, type: MoneyType.expense, icon: Icons.shopping_basket_rounded, iconColor: Color(0xFFF99417), currencySymbol: 'Rs', tags: ['weekly']),
                const TransactionTile(title: 'Salary', subtitle: 'Income · Yesterday', amount: 18200, type: MoneyType.income, icon: Icons.payments_rounded, iconColor: Color(0xFF14B8A6), currencySymbol: 'Rs'),
                const TransactionTile(title: 'Uber to office', subtitle: 'Transport · Sep 18', amount: 640.5, type: MoneyType.expense, icon: Icons.directions_car_rounded, iconColor: Color(0xFF3B82F6), currencySymbol: 'Rs'),
                const SizedBox(height: 16),
                FilterChipRow(labels: const ['All', 'Expenses', 'Income'], selectedIndex: 0, onSelected: (_) {}),
                const SizedBox(height: 16),
                const AppTextField(label: 'Title', hint: 'e.g. Lunch'),
                const SizedBox(height: 16),
                AppButton(label: 'Save transaction', onPressed: () {}),
                const SizedBox(height: 10),
                AppButton(label: 'Cancel', variant: AppButtonVariant.outline, onPressed: () {}),
                const SizedBox(height: 16),
                const EmptyState(icon: Icons.receipt_long_rounded, title: 'No transactions yet', subtitle: 'Add your first expense to get started', actionLabel: 'Add expense'),
                const SizedBox(height: 8),
                SizedBox(height: 90, child: Stack(children: const [FloatingNavBar(currentIndex: 0)])),
              ],
            ),
          ),
        );
      }),
    );
  }
}
