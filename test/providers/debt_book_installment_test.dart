import 'package:expense_tracker/models/debt_model.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/providers/debt_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/services/debt_service.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeDebts extends DebtService {
  _FakeDebts(this.stored);
  final List<DebtModel> stored;
  @override
  Future<List<DebtModel>> getAll(String userId) async => List.of(stored);
  @override
  Future<void> update(DebtModel debt) async {
    final i = stored.indexWhere((d) => d.id == debt.id);
    stored[i] = debt;
  }
}

class _FakeTx extends TransactionService {
  _FakeTx({this.fail = false});
  final bool fail;
  final added = <double>[];

  @override
  Future<TransactionModel> addTransaction({
    required String userId,
    required String title,
    required double amount,
    required String type,
    required String category,
    required DateTime date,
    String notes = '',
    List<String> tags = const [],
    String? receiptUrl,
    String? splitId,
    String? walletId,
    String? toWalletId,
  }) async {
    if (fail) throw Exception('offline');
    added.add(amount);
    return TransactionModel(
      id: 't${added.length}',
      userId: userId,
      title: title,
      amount: amount,
      type: type,
      category: category,
      date: date,
    );
  }
}

final _plan = DebtModel(
  id: 'd1',
  userId: 'u1',
  name: 'Phone',
  person: 'Koko',
  totalAmount: 300,
  debtType: 'owed_by_me',
  createdAt: DateTime(2026, 1, 1),
  installments: 3,
  purchaseDate: DateTime(2026, 1, 1),
  category: 'Shopping',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('books the expense, then records the payment', () async {
    final debts = DebtProvider(service: _FakeDebts([_plan]));
    await debts.fetchDebts('u1');
    final tx = _FakeTx();
    final txProvider = TransactionProvider(service: tx);

    final ok = await debts.bookInstallment(_plan, 'u1', txProvider);

    expect(ok, isTrue);
    expect(tx.added, [100]);
    expect(debts.debts.single.paidAmount, 100);
  });

  test('a failed expense aborts: no payment is recorded', () async {
    final debts = DebtProvider(service: _FakeDebts([_plan]));
    await debts.fetchDebts('u1');
    final txProvider = TransactionProvider(service: _FakeTx(fail: true));

    final ok = await debts.bookInstallment(_plan, 'u1', txProvider);

    expect(ok, isFalse);
    expect(debts.debts.single.paidAmount, 0);
    expect(txProvider.error, isNotNull);
  });
}
