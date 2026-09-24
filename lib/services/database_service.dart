import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Firestore database service.
/// Provides access to Firestore collections.
class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get a Firestore collection reference
  CollectionReference<Map<String, dynamic>> collection(String name) {
    return _firestore.collection(name);
  }

  /// Firestore is always available once Firebase is initialized
  bool get isConnected => true;
}

/// Hands a Firestore write to the SDK without waiting for the server.
///
/// Firestore applies a write to its local cache the moment it is issued, but
/// the returned Future only completes on server acknowledgement, which
/// offline means "not until reconnect": awaiting it left the add sheet
/// spinning with no signal. The SDK retries until the write lands, so there is
/// nothing to wait for. A server rejection (security rules) is logged; the
/// row disappears on the next fetch.
Future<void> committed(Future<void> write) async {
  unawaited(write.catchError(
    (Object e) => debugPrint('Firestore write rejected: $e'),
  ));
}
