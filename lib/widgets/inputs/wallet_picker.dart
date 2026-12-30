import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../money/bank_logo.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';
import '../layout/app_bottom_sheet.dart';

/// A wallet as the pickers see it: no Firestore, so forms can be tested.
class WalletOption {
  const WalletOption({
    required this.id,
    required this.name,
    this.iconKey = 'account_balance',
    this.colorValue = 0xFF9B6BD6,
    this.bank,
  });

  final String id;
  final String name;
  final String iconKey;
  final int colorValue;

  /// Linked bank (`kSmsBanks` key): its logo replaces the icon.
  final String? bank;
}

/// Scrolls itself into view as it first appears, when [when] is true: the
/// chosen wallet of a row or list longer than the screen.
class ScrolledIntoView extends StatefulWidget {
  const ScrolledIntoView({super.key, required this.when, required this.child});

  final bool when;
  final Widget child;

  @override
  State<ScrolledIntoView> createState() => _ScrolledIntoViewState();
}

class _ScrolledIntoViewState extends State<ScrolledIntoView> {
  @override
  void initState() {
    super.initState();
    if (!widget.when) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.ensureVisible(context, alignment: 0.5);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Bottom sheet listing [wallets]; resolves to the tapped id, or null.
Future<String?> showWalletPicker(
  BuildContext context, {
  required List<WalletOption> wallets,
  String? selectedId,
  String title = 'Wallet',
}) {
  return showAppBottomSheet<String>(
    context,
    title: title,
    child: Builder(builder: (ctx) {
      final colors = ctx.colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final w in wallets)
            ScrolledIntoView(
                when: w.id == selectedId,
                child: Semantics(
                    button: true,
                    selected: w.id == selectedId,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      onTap: () => Navigator.of(ctx).pop(w.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(children: [
                          if (w.bank case final bank?)
                            BankLogo(bank: bank, size: 34)
                          else
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: colors.surfaceVariant,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(
                                kIconPool[w.iconKey] ??
                                    Symbols.account_balance_wallet_rounded,
                                size: 17,
                                color: colors.categoryTone(Color(w.colorValue)),
                              ),
                            ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(w.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelLarge.copyWith(
                                    fontWeight: FontWeight.w500,
                                    color: colors.textPrimary)),
                          ),
                          if (w.id == selectedId)
                            Icon(Symbols.check_rounded,
                                size: 18, color: colors.lavender),
                        ]),
                      ),
                    ))),
          const SizedBox(height: AppSpacing.sm),
        ],
      );
    }),
  );
}
