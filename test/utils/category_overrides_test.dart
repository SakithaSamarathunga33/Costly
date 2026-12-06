import 'package:expense_tracker/utils/constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const food = {
    'id': 'x1',
    'name': 'Food',
    'icon': 'coffee',
    'color': 0xFF60A5FA,
    'type': 'expense',
    'builtIn': true,
  };

  test('a saved built-in style wins over the constant colour and icon', () {
    expect(getCategoryColor('Food', [food]), const Color(0xFF60A5FA));
    expect(getCategoryIconByName('Food', [food]), getCategoryIcon('coffee'));
    expect(getCategoryColor('Food'), const Color(0xFFC084FC));
  });

  test('withOverrides restyles a built-in without making it custom', () {
    final merged = withOverrides(kExpenseCategories, [food], 'expense');
    final row = merged.firstWhere((c) => c['name'] == 'Food');
    expect(row['color'], 0xFF60A5FA);
    expect(row['icon'], 'coffee');
    // No id: the add sheet must not offer "delete" (it deletes every row).
    expect(row.containsKey('id'), isFalse);
    expect(merged.length, kExpenseCategories.length);
    // An income override never leaks into the expense list.
    expect(
        withOverrides(kIncomeCategories, [food], 'income'), kIncomeCategories);
  });

  test('lookups find income built-ins, the first user doc, and a fallback', () {
    expect(getCategoryColor('Salary'), const Color(0xFF34D399));
    expect(getCategoryIconByName('Salary'), getCategoryIcon('payments'));
    final second = {...food, 'color': 0xFF111111};
    expect(getCategoryColor('Food', [food, second]), const Color(0xFF60A5FA));
    expect(getCategoryColor('Nope'), const Color(0xFF9893B3));
    expect(getCategoryIconByName('Nope'), getCategoryIcon('missing'));
    // A custom doc that shares no built-in name resolves on its own.
    final mine = {'name': 'Pets', 'icon': 'coffee', 'color': 0xFF222222};
    expect(getCategoryColor('Pets', [mine]), const Color(0xFF222222));
  });
}
