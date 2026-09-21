/// Which budget threshold an expense just crossed, if any.
///
/// [before] and [after] are the monthly budget used (in percent) without and with
/// the new expense. Returns 100 when it crossed the limit, 80 when it crossed the
/// warning line, otherwise null, so an alert fires once per crossing instead of on
/// every expense while the budget stays high.
int? crossedBudgetThreshold(double before, double after) {
  if (before < 100 && after >= 100) return 100;
  if (before < 80 && after >= 80) return 80;
  return null;
}
