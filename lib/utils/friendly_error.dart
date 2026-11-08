import 'dart:async';

/// Turns a caught error into text a person can act on, instead of a raw
/// `e.toString()` with plugin names and stack-ish detail in it. Messages we
/// threw ourselves (`Exception('Title is required')`) pass through.
String friendlyError(Object e,
    [String fallback = 'Something went wrong. Please try again']) {
  if (e is TimeoutException) return 'That took too long. Please try again';
  final s = e.toString();
  return s.startsWith('Exception: ') ? s.substring(11) : fallback;
}
