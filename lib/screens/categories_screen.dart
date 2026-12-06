import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../providers/profile_provider.dart';
import '../providers/category_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/category_dependents.dart';
import '../utils/constants.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_fab.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/inputs/category_editor_sheet.dart';
import '../widgets/inputs/segmented_toggle.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/aurora_page_header.dart';
import '../widgets/money/category_icon.dart';

/// Every category, built-in and custom. Built-ins take a new colour and icon
/// (their name is fixed: transactions store it); custom ones can also be
/// renamed or deleted. Colours flow to Analytics and every tile through
/// `getCategoryColor`, which reads the user's docs first.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  String _type = 'expense';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final uid = context.read<ProfileProvider>().userId;
      if (uid.isEmpty) return;
      final cats = context.read<CategoryProvider>();
      cats.fetchCustomCategories(uid).then((_) {
        if (mounted && cats.error != null) {
          showTopToast(context, cats.error!, isError: true);
        }
      });
    });
  }

  Future<void> _add() async {
    final cats = context.read<CategoryProvider>();
    final r = await showCategoryEditorSheet(context,
        nameTaken: (n) => cats.nameTaken(n, _type));
    if (r == null || !mounted) return;
    final ok = await cats.addCustomCategory(
        userId: context.read<ProfileProvider>().userId,
        name: r.name,
        icon: r.iconKey,
        color: r.colorValue,
        type: _type);
    if (mounted && !ok) {
      showTopToast(context, cats.error ?? 'Failed to add category',
          isError: true);
    }
  }

  Future<void> _edit(Map<String, dynamic> c) async {
    final custom = c['id'] != null;
    final name = c['name'] as String;
    final cats = context.read<CategoryProvider>();
    final r = await showCategoryEditorSheet(
      context,
      nameTaken: (n) => cats.nameTaken(n, _type, exceptId: c['id'] as String?),
      title: 'Edit $name',
      submitLabel: 'Save category',
      initialName: name,
      initialIconKey: c['icon'] as String,
      initialColorValue: c['color'] as int,
      nameEditable: custom,
    );
    if (r == null || !mounted) return;
    final uid = context.read<ProfileProvider>().userId;
    final tx = context.read<TransactionProvider>();
    // An old duplicate name: its rows belong to the other category too, so a
    // rename takes only the category itself.
    final shared =
        custom && cats.nameTaken(name, _type, exceptId: c['id'] as String?);
    final ok = custom
        ? await cats.updateCustomCategory(
            userId: uid,
            categoryId: c['id'] as String,
            name: r.name,
            icon: r.iconKey,
            color: r.colorValue,
            type: _type,
            keepRelated: shared)
        : await cats.saveBuiltInStyle(
            userId: uid,
            name: name,
            icon: r.iconKey,
            color: r.colorValue,
            type: _type);
    if (ok && custom && !shared && r.name != name) {
      await tx.renameCategoryInTransactions(
          userId: uid, oldCategory: name, newCategory: r.name, type: _type);
      if (mounted) await reloadCategoryDependents(context);
    }
    if (!mounted) return;
    showTopToast(context,
        ok ? 'Category updated' : cats.error ?? 'Failed to update category',
        isError: !ok);
  }

  Future<void> _delete(Map<String, dynamic> c) async {
    final name = c['name'] as String;
    final tx = context.read<TransactionProvider>();
    final cats = context.read<CategoryProvider>();
    final uid = context.read<ProfileProvider>().userId;
    // Saved before names had to be unique: rows with this name belong to the
    // other category too, so only the duplicate goes.
    final shared = cats.nameTaken(name, _type, exceptId: c['id'] as String?);
    final n = tx.allTransactions
        .where((t) => t.type == _type && t.category == name)
        .length;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete category?',
      message: shared
          ? 'Delete this duplicate "$name"? Its transactions, budget limit, '
              'recurring templates and plans stay with the other "$name".'
          : 'Delete "$name": ${switch (n) {
              0 => 'no transactions use it',
              1 => '1 transaction will be deleted with it',
              _ => '$n transactions will be deleted with it',
            }}. Its budget limit is removed, and recurring templates and pay-later '
              'plans that use it move to Other. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final ok =
        (shared || await tx.deleteTransactionsByCategory(uid, name, _type)) &&
            await cats.deleteCustomCategory(
                userId: uid,
                categoryId: c['id'] as String,
                keepRelated: shared);
    if (ok && mounted) await reloadCategoryDependents(context);
    if (!mounted) return;
    showTopToast(
        context,
        ok
            ? '"$name" category deleted'
            : (tx.error ?? cats.error ?? 'Failed to delete category'),
        isError: !ok);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final cats = context.watch<CategoryProvider>();
    final list = _type == 'expense'
        ? cats.allExpenseCategories
        : cats.allIncomeCategories;

    return AppScaffold(
      aurora: const AuroraPageHeader(
        title: 'Categories',
        subtitle: 'Edit names, colours and icons',
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          ListView(
            padding: const EdgeInsets.only(top: 4, bottom: kGlassNavClearance),
            children: [
              SegmentedToggle<String>(
                filled: true,
                options: const [
                  SegmentOption('expense', 'Expenses'),
                  SegmentOption('income', 'Income'),
                ],
                value: _type,
                onChanged: (t) => setState(() => _type = t),
              ),
              const SizedBox(height: 18),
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
                    for (var i = 0; i < list.length; i++) ...[
                      if (i > 0)
                        Divider(
                            height: 1,
                            thickness: 1,
                            indent: 72,
                            endIndent: 14,
                            color: colors.border),
                      _row(colors, list[i]),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Built-in categories keep their name; colours update Analytics too.',
                textAlign: TextAlign.center,
                style: AppTypography.bodySmall
                    .copyWith(color: colors.textSecondary),
              ),
            ],
          ),
          Positioned(
            right: 0,
            bottom: 28,
            child: AppFab(label: 'Add category', onPressed: _add),
          ),
        ],
      ),
    );
  }

  Widget _row(AppColors colors, Map<String, dynamic> c) {
    final name = c['name'] as String;
    final custom = c['id'] != null;
    return InkWell(
      onTap: () => _edit(c),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Row(
            children: [
              CategoryIcon(
                  icon: getCategoryIcon(c['icon'] as String),
                  color: Color(c['color'] as int)),
              const SizedBox(width: 14),
              Expanded(
                child: Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelLarge.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary)),
              ),
              if (custom)
                Tappable(
                  label: 'Delete $name',
                  radius: AppRadius.full,
                  onTap: () => _delete(c),
                  child: Icon(Symbols.delete_rounded,
                      size: 20, color: colors.textSecondary),
                ),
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
