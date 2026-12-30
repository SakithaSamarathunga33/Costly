import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../providers/profile_provider.dart';
import '../models/sms_item.dart';
import '../providers/budget_provider.dart';
import '../providers/category_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../services/local_photos.dart';
import '../services/notification_service.dart';
import '../utils/budget_alert.dart';
import '../utils/constants.dart';
import '../utils/receipt_upload.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/success_overlay.dart';
import '../widgets/money/category_icon.dart';
import '../widgets/money/money_text.dart';
import '../widgets/layout/sheet_screen.dart';
import '../widgets/transactions/transaction_form.dart';
import '../widgets/transactions/transaction_form_host.dart';

/// "Today" / "Yesterday" / "4 Oct" for the confirmation caption.
String _dayLabel(DateTime date) {
  final today = DateUtils.dateOnly(DateTime.now());
  final day = DateUtils.dateOnly(date);
  if (day == today) return 'Today';
  if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
  return DateFormat('d MMM').format(date);
}

class AddExpenseScreen extends StatelessWidget {
  const AddExpenseScreen({super.key});

  /// Saves a new transaction from either add sheet: stores the receipt,
  /// writes one row or a split bill, alerts on a crossed budget, confirms.
  static Future<bool> submitNew(
      BuildContext context, TransactionFormResult r) async {
    final auth = Provider.of<ProfileProvider>(context, listen: false);
    final txProvider = Provider.of<TransactionProvider>(context, listen: false);
    // The sheet carries an Expense/Income toggle, so honour r.type rather than
    // the route that opened it.
    final isIncome = r.type == 'income';
    final receiptUrl = await uploadReceiptOrNull(
        r.receiptFile, (f) => LocalPhotos.save(f, folder: kReceiptsFolder));
    final receiptLost = r.receiptFile != null && receiptUrl == null;
    final ok = r.split != null
        ? await txProvider.addSplitExpense(
            userId: auth.userId,
            title: r.title,
            parts: r.split!,
            date: r.date,
            notes: r.notes,
            tags: r.tags,
            receiptUrl: receiptUrl,
            walletId: r.walletId,
          )
        : isIncome
            ? await txProvider.addIncome(
                userId: auth.userId,
                title: r.title,
                amount: r.amount,
                category: r.category,
                date: r.date,
                notes: r.notes,
                tags: r.tags,
                receiptUrl: receiptUrl,
                walletId: r.walletId,
              )
            : await txProvider.addExpense(
                userId: auth.userId,
                title: r.title,
                amount: r.amount,
                category: r.category,
                date: r.date,
                notes: r.notes,
                tags: r.tags,
                receiptUrl: receiptUrl,
                walletId: r.walletId,
              );
    if (!context.mounted) return ok;
    if (ok) {
      if (receiptLost) {
        showTopToast(context, 'Saved — receipt not attached', isError: true);
      }
      if (!isIncome) _alertIfBudgetCrossed(context, auth, txProvider, r);
      final sheet = ModalRoute.of(context);
      // The sheet leaves under the card, so it never shows again behind the
      // card as it fades. The result tells a caller (the SMS inbox) that it
      // was saved and where.
      final wallets = Provider.of<WalletProvider>(context, listen: false);
      final customCats = Provider.of<CategoryProvider>(context, listen: false)
          .customCategories;
      // The wallet is named only when there is a choice, as rows do.
      final wallet = wallets.hasMany ? wallets.byId(r.walletId)?.name : null;
      await showSuccessOverlay(
        context,
        message: isIncome ? 'Income added' : 'Expense added',
        amount: r.amount,
        currencySymbol: auth.currencySymbol,
        type: isIncome ? MoneyType.income : MoneyType.expense,
        carryFrom: r.amountRect,
        caption: [
          r.split != null ? '${r.split!.length} categories' : r.category,
          _dayLabel(r.date),
          if (wallet != null) wallet,
        ].join(' · '),
        leading: r.split != null
            // A bill over several categories: the app's colour for none.
            ? CategoryIcon(
                icon: Symbols.call_split_rounded,
                color: getCategoryColor(''),
                size: 32)
            : CategoryIcon(
                icon: getCategoryIconByName(r.category, customCats),
                color: getCategoryColor(r.category, customCats),
                size: 32),
        beforeExit: () {
          if (sheet != null && sheet.isActive) {
            sheet.navigator?.removeRoute(sheet, r);
          }
        },
      );
      if (sheet == null && context.mounted) Navigator.pop(context, r);
    } else {
      showTopToast(context, txProvider.error ?? 'Failed to add transaction',
          isError: true);
    }
    return ok;
  }

  /// Notifies once when this expense takes the month's overall budget past 80% or 100%.
  static void _alertIfBudgetCrossed(BuildContext context, ProfileProvider auth,
      TransactionProvider tx, TransactionFormResult r) {
    final budgets = Provider.of<BudgetProvider>(context, listen: false);
    final month = tx.selectedMonth;
    final inSelectedMonth =
        r.date.year == month.year && r.date.month == month.month;
    if (!budgets.hasOverallBudget ||
        !tx.isViewingCurrentMonth ||
        !inSelectedMonth) {
      return;
    }
    final limit = budgets.budget!.overall;
    final spent = tx.totalExpenses; // already includes this expense
    final after = spent / limit * 100;
    final before = (spent - r.amount) / limit * 100;
    if (crossedBudgetThreshold(before, after) == null) return;
    // Fire and forget, but a failure is logged rather than lost.
    unawaited(NotificationService()
        .showBudgetAlert(
          percent: after,
          currencySymbol: auth.currencySymbol,
          spent: spent,
          limit: limit,
        )
        .catchError((Object e) => debugPrint('Budget alert: $e')));
  }

  @override
  Widget build(BuildContext context) {
    // A category name (Home's quick actions) or a draft from a bank SMS.
    final arg = ModalRoute.of(context)?.settings.arguments;
    final sms = arg is SmsDraft ? arg : null;
    final draft = sms?.transaction;
    return SheetScreen(
      title: 'Add Transaction',
      subtitle: 'Track your money, build a better tomorrow.',
      action: const ScanReceiptButton(),
      child: TransactionFormHost(
        initialType: draft?.type ?? 'expense',
        initialCategory: arg is String ? arg : null,
        draft: draft,
        foreign: sms?.foreign,
        submitLabel: 'Save expense',
        allowTypeSwitch: true,
        onSubmit: submitNew,
      ),
    );
  }
}
