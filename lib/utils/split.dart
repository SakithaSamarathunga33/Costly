/// One category's share of a split bill.
class SplitPart {
  const SplitPart(this.category, this.amount);
  final String category;
  final double amount;
}

/// Total minus the parts, rounded to cents so 0.1 + 0.2 against 0.3 is 0.
double splitRemaining(double total, Iterable<double> parts) =>
    ((total - parts.fold(0.0, (s, p) => s + p)) * 100).round() / 100;

/// A split can be saved with 2+ positive, categorised parts summing exactly.
bool splitIsValid(double total, List<SplitPart> parts) =>
    parts.length >= 2 &&
    parts.every((p) => p.amount > 0 && p.category.isNotEmpty) &&
    splitRemaining(total, parts.map((p) => p.amount)) == 0;
