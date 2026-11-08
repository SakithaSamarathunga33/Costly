import 'package:expense_tracker/models/debt_model.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/providers/debt_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/services/debt_service.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeDebts extends DebtService {
  _FakeDebts(this.stored, {this.failUpdate = false});
  final List<DebtModel> stored;
  final bool failUpdate;
  @override
  Future<List<DebtModel>> getAll(String userId) async => List.of(stored);
  @override
  Future<void> update(DebtModel debt) async {
    if (failUpdate) throw Exception('disk full');
    final i = stored.indexWhere((d) => d.id == debt.id);
    stored[i] = debt;
  }
}

class _FakeTx extends TransactionService {
  _FakeTx({this.fail = false});
  final bool fail;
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
    if (fail) throw Exception('offline');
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

DebtModel _debt(String type) => DebtModel(
      id: 'd1',
      userId: 'u1',
      name: 'Bike',
      person: 'Sam',
      totalAmount: 500,
      debtType: type,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(DebtProvider, _FakeTx, TransactionProvider)> setUpFor(DebtModel debt,
      {bool fail = false}) async {
    final debts = DebtProvider(service: _FakeDebts([debt]));
    await debts.fetchDebts('u1');
    final tx = _FakeTx(fail: fail);
    return (debts, tx, TransactionProvider(service: tx));
  }

  test('paying a debt I owe books an expense and records the payment',
      () async {
    final debt = _debt('owed_by_me');
    final (debts, tx, provider) = await setUpFor(debt);

    final ok = await debts.payDebt(debt, 200, 'u1', provider);

    expect(ok, isTrue);
    expect(tx.added.single.type, 'expense');
    expect(tx.added.single.amount, 200);
    expect(debts.debts.single.paidAmount, 200);
  });

  test('a payment received on money owed to me books income', () async {
    final debt = _debt('owed_to_me');
    final (debts, tx, provider) = await setUpFor(debt);

    final ok = await debts.payDebt(debt, 150, 'u1', provider);

    expect(ok, isTrue);
    expect(tx.added.single.type, 'income');
    expect(tx.added.single.amount, 150);
    expect(debts.debts.single.paidAmount, 150);
  });

  test('an overpayment is capped at what remains', () async {
    final debt = _debt('owed_by_me');
    final (debts, tx, provider) = await setUpFor(debt);

    await debts.payDebt(debt, 900, 'u1', provider);

    expect(tx.added.single.amount, 500);
    expect(debts.debts.single.paidAmount, 500);
  });

  test('a failed transaction records no payment', () async {
    final debt = _debt('owed_by_me');
    final (debts, _, provider) = await setUpFor(debt, fail: true);

    final ok = await debts.payDebt(debt, 100, 'u1', provider);

    expect(ok, isFalse);
    expect(debts.debts.single.paidAmount, 0);
    expect(provider.error, isNotNull);
  });

  group('when the payment cannot be saved, no money moves', () {
    Future<(DebtProvider, _FakeTx, TransactionProvider)> failingUpdates(
        DebtModel debt) async {
      final debts = DebtProvider(service: _FakeDebts([debt], failUpdate: true));
      await debts.fetchDebts('u1');
      final tx = _FakeTx();
      return (debts, tx, TransactionProvider(service: tx));
    }

    test('for an ordinary debt, so a retry cannot book it twice', () async {
      final debt = _debt('owed_by_me');
      final (debts, tx, provider) = await failingUpdates(debt);

      await expectLater(
          debts.payDebt(debt, 100, 'u1', provider), throwsA(isA<Exception>()));

      expect(tx.added, isEmpty);
    });

    test('for a pay-later installment', () async {
      final plan = DebtModel(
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
      final (debts, tx, provider) = await failingUpdates(plan);

      await expectLater(debts.bookInstallment(plan, 'u1', provider),
          throwsA(isA<Exception>()));

      expect(tx.added, isEmpty);
    });
  });
}
