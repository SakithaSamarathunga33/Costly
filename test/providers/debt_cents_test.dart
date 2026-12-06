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
  Future<DebtModel> add(DebtModel debt) async {
    final d = debt.copyWith(id: 'new${stored.length}');
    stored.add(d);
    return d;
  }

  @override
  Future<void> update(DebtModel debt) async {
    final i = stored.indexWhere((d) => d.id == debt.id);
    stored[i] = debt;
  }
}

class _FakeTx extends TransactionService {
  final added = <TransactionModel>[];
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
    final t = TransactionModel(
      id: 't${added.length + 1}',
      userId: userId,
      title: title,
      amount: amount,
      type: type,
      category: category,
      date: date,
    );
    added.add(t);
    return t;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Pay remaining settles a debt whose parts are not whole cents',
      () async {
    final debt = DebtModel(
      id: 'd1',
      userId: 'u1',
      name: 'Bike',
      person: 'Sam',
      totalAmount: 890.68,
      paidAmount: 218.31,
      debtType: 'owed_by_me',
      createdAt: DateTime(2026, 1, 1),
    );
    final debts = DebtProvider(service: _FakeDebts([debt]));
    await debts.fetchDebts('u1');
    final tx = TransactionProvider(service: _FakeTx());

    final ok = await debts.payDebt(debt, 672.3699999999999, 'u1', tx);

    expect(ok, isTrue);
    expect(debts.debts.single.paidAmount, 890.68);
    expect(debts.debts.single.isSettled, isTrue);
    expect(debts.active, isEmpty);
  });

  test('a payment for an unknown debt books nothing', () async {
    final known = DebtModel(
      id: 'd1',
      userId: 'u1',
      name: 'Bike',
      person: 'Sam',
      totalAmount: 500,
      debtType: 'owed_by_me',
      createdAt: DateTime(2026, 1, 1),
    );
    final debts = DebtProvider(service: _FakeDebts([known]));
    await debts.fetchDebts('u1');
    final fake = _FakeTx();
    final tx = TransactionProvider(service: fake);
    final ghost = known.copyWith(id: 'gone');

    final ok = await debts.payDebt(ghost, 100, 'u1', tx);

    expect(ok, isFalse);
    expect(fake.added, isEmpty);
    expect(debts.debts.single.paidAmount, 0);
  });

  test('addDebt keeps the total to the cent', () async {
    final debts = DebtProvider(service: _FakeDebts([]));

    final saved = await debts.addDebt(
        userId: 'u1',
        name: 'x',
        person: 'y',
        totalAmount: 10.005000000000001,
        debtType: 'owed_by_me');

    expect(saved.totalAmount, 10.01);
  });
}
