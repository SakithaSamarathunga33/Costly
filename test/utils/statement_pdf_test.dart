import 'dart:io';
import 'dart:typed_data';

import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/utils/statement_pdf.dart';
import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_test/flutter_test.dart';

ByteData _font(String weight) => ByteData.sublistView(
    File('assets/fonts/Geist-$weight.ttf').readAsBytesSync());

int _pages(Uint8List pdf) =>
    RegExp(r'/Type\s*/Page[^s]').allMatches(String.fromCharCodes(pdf)).length;

void main() {
  final september = DateTimeRange(
    start: DateTime(2026, 9, 1),
    end: DateTime(2026, 9, 30),
  );

  Future<Uint8List> build(List<TransactionModel> txs) => buildStatementPdf(
        transactions: txs,
        range: september,
        name: 'Sam Perera',
        currencySymbol: '₹',
        regular: _font('Regular'),
        bold: _font('Bold'),
        compress: false,
      );

  TransactionModel tx(int i, {DateTime? date}) => TransactionModel(
        id: 't$i',
        userId: 'u',
        title: 'Item $i',
        amount: 100.0 + i,
        type: i.isEven ? 'expense' : 'income',
        category: i.isEven ? 'Food' : 'Salary',
        date: date ?? DateTime(2026, 9, 1 + i % 28),
      );

  test('an empty month still makes a one-page PDF', () async {
    final pdf = await build([]);
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
    expect(_pages(pdf), 1);
  });

  test('a long month flows onto more pages', () async {
    final pdf = await build([for (var i = 0; i < 200; i++) tx(i)]);
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
    expect(_pages(pdf), greaterThan(1));
  });

  test('transactions outside the range are left out', () async {
    final inside = await build([tx(1)]);
    final withOutside = await build([
      tx(1),
      for (var i = 0; i < 200; i++) tx(i, date: DateTime(2026, 8, 15)),
    ]);
    expect(_pages(withOutside), _pages(inside));
  });
}
