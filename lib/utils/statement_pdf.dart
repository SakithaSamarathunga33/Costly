import 'dart:typed_data';

import 'package:flutter/material.dart' show DateTimeRange;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/transaction_model.dart';

/// A printable statement for [range]: totals, spending by category, then
/// every transaction, newest first.
///
/// Fonts are passed in (Geist from the app bundle) so currency symbols such as
/// ₹ and € render; the PDF core fonts only cover Latin-1.
Future<Uint8List> buildStatementPdf({
  required List<TransactionModel> transactions,
  required DateTimeRange range,
  required String name,
  required String currencySymbol,
  required ByteData regular,
  required ByteData bold,
  bool compress = true,
}) async {
  final end = DateTime(range.end.year, range.end.month, range.end.day + 1);
  final txs = transactions
      .where((t) => !t.date.isBefore(range.start) && t.date.isBefore(end))
      .toList()
    ..sort((a, b) => b.date.compareTo(a.date));

  double total(String type) =>
      txs.where((t) => t.type == type).fold(0.0, (s, t) => s + t.amount);
  final income = total('income');
  final expenses = total('expense');

  final byCategory = <String, double>{};
  for (final t in txs.where((t) => t.type == 'expense')) {
    byCategory[t.category] = (byCategory[t.category] ?? 0) + t.amount;
  }
  final categories = byCategory.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  final number = NumberFormat('#,##0.00');
  String money(double v) => '$currencySymbol ${number.format(v)}';
  final day = DateFormat('d MMM yyyy');
  const purple = PdfColor.fromInt(0xFF6C43A8);
  const muted = PdfColor.fromInt(0xFF6B6680);

  final doc = pw.Document(
    compress: compress,
    title: 'Costly statement',
    theme: pw.ThemeData.withFont(
      base: pw.Font.ttf(regular),
      bold: pw.Font.ttf(bold),
    ),
  );

  pw.Widget stat(String label, String value) => pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label,
                style: const pw.TextStyle(fontSize: 9, color: muted)),
            pw.SizedBox(height: 2),
            pw.Text(value,
                style: const pw.TextStyle(
                    fontSize: 14, fontWeight: pw.FontWeight.bold)),
          ],
        ),
      );

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(36),
    footer: (context) => pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Text('Page ${context.pageNumber} of ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: muted)),
    ),
    build: (context) => [
      pw.Text('COSTLY',
          style: const pw.TextStyle(
              fontSize: 11, color: purple, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 4),
      pw.Text('Statement for $name',
          style:
              const pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
      pw.Text('${day.format(range.start)} – ${day.format(range.end)}',
          style: const pw.TextStyle(fontSize: 10, color: muted)),
      pw.SizedBox(height: 18),
      pw.Row(children: [
        stat('Income', money(income)),
        stat('Expenses', money(expenses)),
        stat('Net', money(income - expenses)),
      ]),
      pw.SizedBox(height: 22),
      if (txs.isEmpty)
        pw.Text('No transactions in this period.',
            style: const pw.TextStyle(fontSize: 11, color: muted))
      else ...[
        if (categories.isNotEmpty) ...[
          pw.Text('Spending by category',
              style: const pw.TextStyle(
                  fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Category', 'Amount', 'Share'],
            data: [
              for (final c in categories)
                [
                  c.key,
                  money(c.value),
                  '${(c.value / expenses * 100).toStringAsFixed(1)}%',
                ],
            ],
            headerStyle:
                const pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignments: {
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
            },
            headerDecoration:
                const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF1EFF6)),
            border: null,
          ),
          pw.SizedBox(height: 18),
        ],
        pw.Text('Transactions',
            style: const pw.TextStyle(
                fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        pw.TableHelper.fromTextArray(
          headers: ['Date', 'Title', 'Category', 'Amount'],
          data: [
            for (final t in txs)
              [
                day.format(t.date),
                t.title,
                t.category,
                // Signed like the app: "−" out, "+" in, none for a transfer.
                '${t.isTransfer ? '' : t.type == 'expense' ? '−' : '+'}${money(t.amount)}',
              ],
          ],
          headerStyle:
              const pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 9),
          cellAlignments: {3: pw.Alignment.centerRight},
          headerDecoration:
              const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF1EFF6)),
          border: null,
        ),
      ],
    ],
  ));

  return doc.save();
}
