import 'package:expense_tracker/models/recurring_transaction_model.dart';
import 'package:expense_tracker/providers/recurring_transaction_provider.dart';
import 'package:expense_tracker/services/recurring_transaction_service.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRecurring extends RecurringTransactionService {
  _FakeRecurring(this.items);
  final List<RecurringTransactionModel> items;
  @override
  Future<List<RecurringTransactionModel>> getAll(String userId) async => items;
}

RecurringTransactionModel _template(String id, String? wallet) =>
    RecurringTransactionModel(
      id: id,
      userId: 'u1',
      title: 'Rent',
      amount: 100,
      type: 'expense',
      category: 'Housing',
      frequency: 'monthly',
      // Not due yet, so fetchAndProcess books nothing.
      nextDueDate: DateTime.now().add(const Duration(days: 30)),
      walletId: wallet,
    );

void main() {
  test('templateCountForWallet counts the templates that name a wallet',
      () async {
    final p = RecurringTransactionProvider(
      service: _FakeRecurring([
        _template('a', 'cash'),
        _template('b', 'cash'),
        _template('c', null),
      ]),
      txService: TransactionService(),
    );
    await p.fetchAndProcess('u1');
    expect(p.templateCountForWallet('cash'), 2);
    expect(p.templateCountForWallet('bank'), 0);
  });
}
