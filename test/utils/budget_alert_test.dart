import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/utils/budget_alert.dart';

void main() {
  test('crossing 80% warns once', () {
    expect(crossedBudgetThreshold(70, 85), 80);
    expect(
        crossedBudgetThreshold(85, 92), isNull); // already past 80, not yet 100
  });

  test('crossing 100% reports the limit', () {
    expect(crossedBudgetThreshold(95, 104), 100);
    expect(crossedBudgetThreshold(60, 130),
        100); // jumped straight past both: the limit wins
  });

  test('staying under 80% or already over 100% stays quiet', () {
    expect(crossedBudgetThreshold(10, 40), isNull);
    expect(crossedBudgetThreshold(101, 130), isNull);
  });

  test('landing exactly on a threshold counts as crossing it', () {
    expect(crossedBudgetThreshold(79.9, 80), 80);
    expect(crossedBudgetThreshold(99, 100), 100);
  });
}
