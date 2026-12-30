// ignore_for_file: invalid_use_of_protected_member
// (extension on the form's State: setState is called from here.)

part of 'transaction_form.dart';

/// Receipt photo and category management of the form (moved out of
/// transaction_form.dart to keep that file readable; no behaviour of its own).
extension _ReceiptAndCategories on _TransactionFormState {
  bool get _hasReceipt => _receiptFile != null || _receiptUrl != null;

  /// Take, choose, view or remove the receipt photo.
  Future<void> _receiptActions() async {
    final action = await showAppBottomSheet<String>(
      context,
      title: 'Receipt',
      child: Builder(builder: (ctx) {
        final colors = ctx.colors;
        Widget row(IconData icon, String label, String value, Color ink) =>
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              onTap: () => Navigator.of(ctx).pop(value),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(children: [
                  Icon(icon, size: 20, color: ink),
                  const SizedBox(width: 14),
                  Flexible(
                    child: Text(label,
                        style: AppTypography.labelLarge
                            .copyWith(fontWeight: FontWeight.w500, color: ink)),
                  ),
                ]),
              ),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            row(Symbols.photo_camera_rounded, 'Take photo', 'camera',
                colors.textPrimary),
            row(Symbols.photo_library_rounded, 'Choose from gallery', 'gallery',
                colors.textPrimary),
            if (_hasReceipt) ...[
              row(Symbols.visibility_rounded, 'View', 'view',
                  colors.textPrimary),
              row(Symbols.delete_rounded, 'Remove', 'remove', colors.danger),
            ],
            const SizedBox(height: AppSpacing.sm),
          ],
        );
      }),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'camera' || 'gallery':
        final file = await widget.pickReceipt?.call(
            action == 'camera' ? ImageSource.camera : ImageSource.gallery);
        if (file != null && mounted) setState(() => _receiptFile = file);
      case 'view':
        await _viewReceipt();
      case 'remove':
        setState(() {
          _receiptFile = null;
          _receiptUrl = null;
        });
    }
  }

  Future<void> _viewReceipt() async {
    final file = _receiptFile;
    final image = file != null
        ? Image.memory(await file.readAsBytes())
        : Image(image: receiptImage(_receiptUrl!));
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
            backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: InteractiveViewer(maxScale: 5, child: Center(child: image)),
      ),
    ));
  }

  /// True when [name] is already a category of this type (any case), other
  /// than the custom one with [exceptId].
  bool _nameTaken(String name, {String? exceptId}) {
    final wanted = name.trim().toLowerCase();
    return widget.categoriesFor(_type).any((o) =>
        (exceptId == null || o.id != exceptId) &&
        o.name.trim().toLowerCase() == wanted);
  }

  Future<void> _addCategory() async {
    final result =
        await showCategoryEditorSheet(context, nameTaken: _nameTaken);
    if (result == null) return;
    final ok = await widget.onCreateCategory(_type, result);
    if (!mounted || !ok) return;
    setState(() {
      _category = result.name;
      _categoryTouched = true;
    });
  }

  /// The grid's New tile. Editing, a new category is the pick, as a tap on a
  /// tile is; one added from the Manage sheet stays there.
  Future<void> _addAndPick() async {
    final before = _category;
    await _addCategory();
    if (mounted && _editing && _category != before) {
      setState(() => _step = _TransactionFormState._summaryStep);
    }
  }

  /// Lists the custom categories with Edit and Delete, so managing them is
  /// visible rather than hidden behind a long press.
  Future<void> _manageCategories() async {
    await showAppBottomSheet<void>(
      context,
      title: 'Manage categories',
      child: StatefulBuilder(
        builder: (ctx, setSheet) {
          final colors = ctx.colors;
          final custom =
              widget.categoriesFor(_type).where((o) => o.isCustom).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (custom.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text('You have not added any categories yet.',
                      style: AppTypography.bodyLarge.copyWith(
                          fontWeight: FontWeight.w400,
                          color: colors.textSecondary)),
                ),
              for (final o in custom)
                Row(
                  children: [
                    CategoryIcon(icon: o.icon, color: o.color, size: 34),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(o.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelLarge.copyWith(
                              fontWeight: FontWeight.w500,
                              color: colors.textPrimary)),
                    ),
                    IconButton(
                      tooltip: 'Edit ${o.name}',
                      icon: Icon(Symbols.edit_rounded,
                          size: 20, color: colors.textSecondary),
                      onPressed: () async {
                        await _editCategory(o);
                        if (ctx.mounted) setSheet(() {});
                      },
                    ),
                    IconButton(
                      tooltip: 'Delete ${o.name}',
                      icon: Icon(Symbols.delete_rounded,
                          size: 20, color: colors.danger),
                      onPressed: () async {
                        await _deleteCategory(o);
                        if (ctx.mounted) setSheet(() {});
                      },
                    ),
                  ],
                ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'New category',
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.medium,
                icon: Symbols.add_rounded,
                onPressed: () async {
                  await _addCategory();
                  if (ctx.mounted) setSheet(() {});
                },
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          );
        },
      ),
    );
  }

  Future<void> _customCategoryActions(CategoryOption option) async {
    final action = await showAppBottomSheet<String>(
      context,
      title: option.name,
      child: Builder(
        builder: (ctx) {
          final colors = ctx.colors;
          Widget row(IconData icon, String label, String value, Color ink) =>
              InkWell(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                onTap: () => Navigator.of(ctx).pop(value),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: colors.surfaceVariant,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(icon, size: 17, color: ink),
                      ),
                      const SizedBox(width: 14),
                      Text(label,
                          style: AppTypography.labelLarge.copyWith(
                              fontWeight: FontWeight.w500, color: ink)),
                    ],
                  ),
                ),
              );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              row(Symbols.edit_rounded, 'Edit', 'edit', colors.textPrimary),
              row(Symbols.delete_rounded, 'Delete', 'delete', colors.danger),
              const SizedBox(height: AppSpacing.sm),
            ],
          );
        },
      ),
    );
    if (!mounted) return;
    if (action == 'edit') await _editCategory(option);
    if (action == 'delete') await _deleteCategory(option);
  }

  Future<void> _editCategory(CategoryOption option) async {
    final result = await showCategoryEditorSheet(
      context,
      title: 'Edit category',
      submitLabel: 'Save category',
      initialName: option.name,
      initialIconKey: option.iconKey,
      initialColorValue: option.colorValue,
      nameTaken: (n) => _nameTaken(n, exceptId: option.id),
    );
    if (result == null || !mounted) return;
    final ok = await widget.onUpdateCategory(_type, option, result);
    if (!mounted) return;
    if (!ok) {
      showTopToast(context, 'Failed to update category', isError: true);
      return;
    }
    setState(() {
      if (_category == option.name) _category = result.name;
    });
    showTopToast(context, 'Category updated');
  }

  Future<void> _deleteCategory(CategoryOption option) async {
    final n = widget.usageCount?.call(_type, option);
    final what = n == null
        ? 'all transactions in it'
        : n == 0
            ? 'no transactions use it'
            : n == 1
                ? '1 transaction will be deleted with it'
                : '$n transactions will be deleted with it';
    final shared = _nameTaken(option.name, exceptId: option.id);
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete category?',
      message: shared
          ? 'Delete this duplicate "${option.name}"? Its transactions, budget '
              'limit, recurring templates and plans stay with the other '
              '"${option.name}".'
          : 'Delete "${option.name}": $what. Its budget limit is removed, '
              'and recurring templates and pay-later plans that use it move '
              'to Other. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final ok = await widget.onDeleteCategory(_type, option);
    if (!mounted || !ok) return;
    setState(() {
      if (_category == option.name) _category = _firstCategory(_type);
    });
    showTopToast(context, '"${option.name}" category deleted');
  }
}
