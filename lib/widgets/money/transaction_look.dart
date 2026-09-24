import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../models/transaction_model.dart';
import '../../theme/app_colors.dart';
import '../../utils/constants.dart';
import 'money_text.dart';

/// How a row is drawn, shared by Home's recent list and Activity so a
/// transfer looks the same in both: neutral money, a swap glyph, lavender.
MoneyType moneyTypeOf(TransactionModel t) => t.isTransfer
    ? MoneyType.transfer
    : t.type == 'income'
        ? MoneyType.income
        : MoneyType.expense;

IconData transactionIcon(
        TransactionModel t, List<Map<String, dynamic>> customCategories) =>
    t.isTransfer
        ? Symbols.swap_horiz_rounded
        : getCategoryIconByName(t.category, customCategories);

Color transactionIconColor(TransactionModel t,
        List<Map<String, dynamic>> customCategories, AppColors colors) =>
    t.isTransfer
        ? colors.lavender
        : getCategoryColor(t.category, customCategories);

/// "Main → Cash" for a transfer, using [walletName] for each side.
String transferLabel(TransactionModel t, String Function(String?) walletName) =>
    '${walletName(t.walletId)} → ${walletName(t.toWalletId)}';
