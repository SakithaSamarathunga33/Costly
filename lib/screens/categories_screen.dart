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
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/inputs/category_editor_sheet.dart';
import '../widgets/inputs/segmented_toggle.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/aurora_page_header.dart';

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
        subtitle: 'Colours and icons for your money',
      ),
      body: ListView(
        padding: const EdgeInsets.only(top: 4, bottom: AppSpacing.xxxl),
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
          LayoutBuilder(builder: (context, box) {
            // Three across on a phone, more on a tablet.
            final columns = (box.maxWidth / 130).floor().clamp(3, 6);
            final size = (box.maxWidth - 10 * (columns - 1)) / columns;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in list) _tile(colors, c, size),
                _newTile(colors, size),
              ],
            );
          }),
          const SizedBox(height: 16),
          Text(
            'Tap a category to change it. Built-in ones keep their name; '
            'colours update Analytics too.',
            textAlign: TextAlign.center,
            style:
                AppTypography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }

  /// Its large icon on a soft wash of its own colour, the name below; a
  /// custom one also carries a delete button.
  Widget _tile(AppColors colors, Map<String, dynamic> c, double size) {
    final name = c['name'] as String;
    final icon = getCategoryIcon(c['icon'] as String);
    final tone = colors.categoryTone(Color(c['color'] as int));
    return Stack(
      children: [
        Tappable(
          label: 'Edit $name',
          radius: AppRadius.md,
          onTap: () => _edit(c),
          child: _box(
            size,
            BoxDecoration(
              color: tone.withValues(alpha: colors.isDark ? 0.18 : 0.10),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                  color: tone.withValues(alpha: colors.isDark ? 0.24 : 0.14)),
            ),
            categoryArt(context, icon, 52) ?? Icon(icon, size: 40, color: tone),
            name,
            colors.textPrimary,
          ),
        ),
        if (c['id'] != null)
          Positioned(
            right: 0,
            top: 0,
            child: Tappable(
              label: 'Delete $name',
              minSize: 44,
              radius: AppRadius.full,
              onTap: () => _delete(c),
              child: Icon(Symbols.delete_rounded,
                  size: 18, color: colors.textSecondary),
            ),
          ),
      ],
    );
  }

  Widget _newTile(AppColors colors, double size) => Tappable(
        label: 'Add category',
        radius: AppRadius.md,
        onTap: _add,
        child: CustomPaint(
          foregroundPainter: _DashedBorder(colors.borderStrong),
          child: _box(
            size,
            const BoxDecoration(),
            Icon(Symbols.add_rounded, size: 30, color: colors.lavender),
            'New',
            colors.lavender,
          ),
        ),
      );

  Widget _box(double size, BoxDecoration decoration, Widget art, String label,
          Color ink) =>
      Container(
        width: size,
        constraints: BoxConstraints(minHeight: size * 0.94),
        padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
        decoration: decoration,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(height: 56, child: Center(child: art)),
            const SizedBox(height: 6),
            // "Entertainment" shrinks to fit rather than being cut.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  maxLines: 1,
                  style: AppTypography.labelMedium
                      .copyWith(fontWeight: FontWeight.w600, color: ink)),
            ),
          ],
        ),
      );
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(0.75),
          const Radius.circular(AppRadius.md)));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = color;
    for (final m in outline.computeMetrics()) {
      for (var at = 0.0; at < m.length; at += 11) {
        canvas.drawPath(m.extractPath(at, at + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}
