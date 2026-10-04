import 'package:expense_tracker/utils/split.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('remaining is what is left to assign', () {
    expect(splitRemaining(5000, [3500]), 1500);
    expect(splitRemaining(5000, [3500, 1500]), 0);
    expect(splitRemaining(5000, [3500, 2000]), -500);
  });

  test('float noise rounds to cents', () {
    expect(splitRemaining(0.3, [0.1, 0.2]), 0);
    expect(splitRemaining(100, [33.33, 33.33, 33.34]), 0);
  });

  test(
      'valid only with two or more positive, categorised parts summing exactly',
      () {
    expect(
        splitIsValid(
            5000, const [SplitPart('Food', 3500), SplitPart('Home', 1500)]),
        isTrue);
    expect(splitIsValid(5000, const [SplitPart('Food', 5000)]), isFalse);
    expect(
        splitIsValid(
            5000, const [SplitPart('Food', 3500), SplitPart('Home', 1000)]),
        isFalse);
    expect(
        splitIsValid(
            5000, const [SplitPart('Food', 5000), SplitPart('Home', 0)]),
        isFalse);
    expect(
        splitIsValid(
            5000, const [SplitPart('', 2500), SplitPart('Home', 2500)]),
        isFalse);
  });
}
