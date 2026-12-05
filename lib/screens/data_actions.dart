import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../providers/budget_provider.dart';
import '../providers/category_provider.dart';
import '../providers/debt_provider.dart';
import '../providers/profile_provider.dart';
import '../providers/recurring_transaction_provider.dart';
import '../providers/savings_goal_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../providers/sms_inbox_provider.dart';
import '../services/app_lock_service.dart';
import '../services/backup_service.dart';
import '../services/notification_service.dart';
import '../services/session_cleanup.dart';
import '../utils/friendly_error.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/inputs/app_text_field.dart';

/// The word typed to confirm an erase when App Lock is off.
const kEraseConfirmWord = 'ERASE';

/// Returns the step that drops what the providers hold, exported files and
/// reminders (installment texts name debts), then reads everything back from
/// the database. Taken before any await, so it still runs if the screen has
/// gone by the time the data has changed.
Future<void> Function() _reloaderOf(BuildContext context) {
  final profile = context.read<ProfileProvider>();
  final transactions = context.read<TransactionProvider>();
  final categories = context.read<CategoryProvider>();
  final budgets = context.read<BudgetProvider>();
  final debts = context.read<DebtProvider>();
  final goals = context.read<SavingsGoalProvider>();
  final recurring = context.read<RecurringTransactionProvider>();
  final wallets = context.read<WalletProvider>();
  final smsInbox = context.read<SmsInboxProvider>();

  return () async {
    for (final clear in <VoidCallback>[
      // First: it pauses the SMS auto-adder until the inbox is reloaded, so
      // nothing is booked while the other providers are half reloaded.
      smsInbox.clear,
      transactions.clear,
      categories.clear,
      budgets.clear,
      debts.clear,
      goals.clear,
      recurring.clear,
      wallets.clear,
    ]) {
      clear();
    }
    await deleteStatements();
    try {
      final notifications = NotificationService();
      await notifications.cancelAll();
      // The daily "log your expenses" nudge does not depend on the records.
      await notifications.restoreDailyReminder();
    } catch (e) {
      debugPrint('Reminder cleanup: $e');
    }

    await profile.initialize();
    final userId = profile.userId;
    // The providers catch their own fetch errors into `error`. Recurring goes
    // first because it books any due rows the transactions fetch should see.
    await recurring.fetchAndProcess(userId);
    await Future.wait([
      transactions.fetchTransactions(userId),
      categories.fetchCustomCategories(userId),
      budgets.fetchBudget(userId, DateTime.now()),
      debts.fetchDebts(userId, currencySymbol: profile.currencySymbol),
      goals.fetchGoals(userId),
      // After an erase this recreates the default wallet.
      wallets.fetch(userId),
      smsInbox.load(),
    ]);
  };
}

/// Owns its controller so it lives as long as the sheet, including the
/// closing animation that runs after the dialog's Future has completed.
class _EraseWordField extends StatefulWidget {
  const _EraseWordField({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  State<_EraseWordField> createState() => _EraseWordFieldState();
}

class _EraseWordFieldState extends State<_EraseWordField> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppTextField(
        label: 'Type $kEraseConfirmWord to confirm',
        controller: _controller,
        hint: kEraseConfirmWord,
        onChanged: widget.onChanged,
      );
}

/// Deletes every record and receipt after a check that the person meant it:
/// App Lock when it is on, otherwise a typed word.
Future<void> eraseAllData(BuildContext context) async {
  final profile = context.read<ProfileProvider>();
  final reload = _reloaderOf(context);
  final locked = AppLock.enabled.value;
  var typed = '';
  final ok = await showConfirmDialog(
    context,
    title: 'Erase all data?',
    message:
        'Every transaction, budget, recurring entry, savings goal, debt, custom category and receipt on this phone will be permanently deleted. Only a backup you saved earlier can bring them back.',
    confirmLabel: 'Erase',
    destructive: true,
    icon: Symbols.mop_rounded,
    content:
        locked ? null : _EraseWordField(onChanged: (value) => typed = value),
  );
  if (!ok || !context.mounted) return;

  final confirmed = locked
      ? await AppLock.authenticate(reason: 'Erase all data')
      : typed.trim().toUpperCase() == kEraseConfirmWord;
  if (!context.mounted) return;
  if (!confirmed) {
    showTopToast(context, 'Nothing was erased', isError: true);
    return;
  }

  if (!await profile.eraseAllData()) {
    if (context.mounted) {
      showTopToast(context, profile.error ?? 'Failed to erase data',
          isError: true);
    }
    return;
  }
  await reload();
  if (context.mounted) showTopToast(context, 'All data erased');
}

/// Builds the backup zip and hands it to the system share sheet, so the user
/// chooses where it goes. Nothing is sent anywhere without that choice.
Future<void> backUpData(BuildContext context) async {
  final ok = await showConfirmDialog(
    context,
    title: 'Back up your data',
    message:
        'This makes one file with all your records and photos. It is not encrypted, so keep it somewhere only you can reach.',
    confirmLabel: 'Choose where to save',
    icon: Symbols.cloud_download_rounded,
  );
  if (!ok || !context.mounted) return;
  try {
    final file = await BackupService().createBackup();
    final result = await SharePlus.instance.share(ShareParams(
      title: 'Costly backup',
      files: [XFile(file.path, mimeType: 'application/zip')],
    ));
    if (context.mounted && result.status == ShareResultStatus.success) {
      showTopToast(context, 'Backup saved');
    }
  } catch (e) {
    debugPrint('Backup: $e');
    if (context.mounted) {
      showTopToast(context, "Couldn't make the backup", isError: true);
    }
  }
}

/// Lets the user pick a backup file and replaces this install with it. True
/// when data was restored. [confirmReplace] is off during setup, when there
/// is nothing to lose.
Future<bool> restoreData(BuildContext context,
    {bool confirmReplace = true}) async {
  final profile = context.read<ProfileProvider>();
  final reload = _reloaderOf(context);
  if (confirmReplace) {
    final ok = await showConfirmDialog(
      context,
      title: 'Restore from a backup?',
      message:
          'Everything on this phone will be replaced by what is in the backup. Records added since it was made will be lost.',
      confirmLabel: 'Choose backup file',
      destructive: true,
      icon: Symbols.settings_backup_restore_rounded,
    );
    if (!ok || !context.mounted) return false;
  }
  try {
    final picked = await FilePicker.pickFiles();
    if (picked.isEmpty) return false;
    final path = picked.single.path;
    if (path == null) throw const BackupException("Couldn't open that file");
    final photosRestored = await BackupService().restore(File(path));
    await reload();
    // A restored profile already has the currency its owner picked.
    await profile.updateCurrency(profile.userCurrency);
    if (context.mounted) {
      showTopToast(
          context,
          photosRestored
              ? 'Backup restored'
              : 'Records restored, but the photos could not be',
          isError: !photosRestored);
    }
    return true;
  } on BackupException catch (e) {
    if (context.mounted) showTopToast(context, e.message, isError: true);
    return false;
  } catch (e) {
    debugPrint('Restore: $e');
    if (context.mounted) {
      showTopToast(context, friendlyError(e, "Couldn't restore that backup"),
          isError: true);
    }
    return false;
  }
}
