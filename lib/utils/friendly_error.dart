import 'dart:async';
import 'dart:io' show SocketException;

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;

/// Turns a caught error into text a person can act on, instead of a raw
/// `e.toString()` with plugin names and stack-ish detail in it. Messages we
/// threw ourselves (`Exception('Title is required')`) pass through.
String friendlyError(Object e,
    [String fallback = 'Something went wrong. Please try again']) {
  if (e is TimeoutException) return 'That took too long. Check your connection';
  if (e is SocketException) return 'No connection. Check your internet';
  if (e is FirebaseException) {
    final c = e.code;
    if (c == 'permission-denied') return "You don't have permission to do that";
    if (c == 'unavailable' || c.contains('network')) {
      return 'No connection. Check your internet';
    }
    return fallback;
  }
  final s = e.toString();
  return s.startsWith('Exception: ') ? s.substring(11) : fallback;
}
