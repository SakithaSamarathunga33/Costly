import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'feedback/tappable.dart';
import 'layout/app_card.dart';

/// SharedPreferences key set once the user closes the checklist.
const kFirstRunChecklistDismissedKey = 'first_run_checklist_dismissed';

/// "Get started" card: add a transaction, set a budget, pick a currency.
///
/// Stateless about the data: the host says which steps are done and what each
/// tap does. The card hides itself once every step is done or the user closes
/// it, and remembers that in SharedPreferences. Nothing shows until the stored
/// flag has loaded, so a dismissed card never flashes.
class FirstRunChecklist extends StatefulWidget {
  const FirstRunChecklist({
    super.key,
    required this.hasTransaction,
    required this.hasBudget,
    required this.hasCurrency,
    required this.onAddTransaction,
    required this.onSetBudget,
    required this.onPickCurrency,
  });

  final bool hasTransaction;
  final bool hasBudget;

  /// True once the user has chosen a currency (not just the default).
  final bool hasCurrency;
  final VoidCallback onAddTransaction;
  final VoidCallback onSetBudget;
  final VoidCallback onPickCurrency;

  @override
  State<FirstRunChecklist> createState() => _FirstRunChecklistState();
}

class _FirstRunChecklistState extends State<FirstRunChecklist> {
  bool? _dismissed;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var dismissed = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      dismissed = prefs.getBool(kFirstRunChecklistDismissedKey) ?? false;
    } catch (e) {
      // Unreadable storage: show the card; closing it still works this session.
      debugPrint('Checklist flag: $e');
    }
    if (mounted) setState(() => _dismissed = dismissed);
  }

  Future<void> _dismiss() async {
    setState(() => _dismissed = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(kFirstRunChecklistDismissedKey, true);
    } catch (e) {
      debugPrint('Checklist flag: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final steps = [
      (
        'Add your first transaction',
        widget.hasTransaction,
        widget.onAddTransaction
      ),
      ('Set a monthly budget', widget.hasBudget, widget.onSetBudget),
      ('Pick your currency', widget.hasCurrency, widget.onPickCurrency),
    ];
    final done = steps.where((s) => s.$2).length;
    if (_dismissed != false || done == steps.length) {
      return const SizedBox.shrink();
    }
    final colors = context.colors;

    return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Semantics(
          container: true,
          label: 'Get started, $done of ${steps.length} done',
          child: AppCard(
            padding: const EdgeInsets.fromLTRB(18, 8, 6, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Get started',
                              style: AppTypography.titleMedium
                                  .copyWith(color: colors.textPrimary)),
                          Text('$done of ${steps.length} done',
                              style: AppTypography.bodySmall
                                  .copyWith(color: colors.textSecondary)),
                        ],
                      ),
                    ),
                    Tappable(
                      label: 'Dismiss checklist',
                      radius: 24,
                      onTap: _dismiss,
                      child: Icon(Symbols.close_rounded,
                          size: 20, color: colors.textSecondary),
                    ),
                  ],
                ),
                for (final (label, isDone, onTap) in steps)
                  Tappable(
                    label: label,
                    checked: isDone,
                    // A finished step has nothing left to do.
                    onTap: isDone ? null : onTap,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Row(
                        children: [
                          Icon(
                            isDone
                                ? Symbols.check_circle_rounded
                                : Symbols.radio_button_unchecked_rounded,
                            fill: isDone ? 1 : 0,
                            size: 22,
                            color: isDone
                                ? colors.lavender
                                : colors.unselectedGlyph,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Text(
                              label,
                              style: AppTypography.labelLarge.copyWith(
                                fontWeight: FontWeight.w500,
                                color: isDone
                                    ? colors.textSecondary
                                    : colors.textPrimary,
                                decoration:
                                    isDone ? TextDecoration.lineThrough : null,
                              ),
                            ),
                          ),
                          if (!isDone)
                            Icon(Symbols.chevron_right_rounded,
                                size: 20, color: colors.textSecondary),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ));
  }
}
