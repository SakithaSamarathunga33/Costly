import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:http/http.dart' as http;
import '../utils/constants.dart';

/// Thin HTTP client for the optional Dart/Shelf backend server.
/// All calls fail silently — Firestore is always the source of truth.
class BackendService {
  static final BackendService _instance = BackendService._();
  factory BackendService() => _instance;
  BackendService._();

  final _client = http.Client();
  final String _base = kBackendBaseUrl;

  /// Request headers with the caller's Firebase ID token, or null when the call
  /// must be skipped: signed out, or a non-HTTPS backend outside debug builds
  /// (the token must never cross cleartext).
  Future<Map<String, String>?> _headers() async {
    if (!kDebugMode && !_base.startsWith('https://')) return null;
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) return null;
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  /// Returns true if the backend server is reachable.
  Future<bool> isReachable() async {
    try {
      final res = await _client
          .get(Uri.parse('$_base/health'))
          .timeout(const Duration(seconds: 3));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Fetch monthly analytics summary from the backend.
  /// Returns null if the backend is unreachable or returns an error.
  Future<Map<String, dynamic>?> getAnalyticsSummary({
    required String userId,
    required int year,
    required int month,
  }) async {
    try {
      final headers = await _headers();
      if (headers == null) return null;
      final uri = Uri.parse('$_base/analytics/summary').replace(
        queryParameters: {
          'userId': userId,
          'month': '$year-${month.toString().padLeft(2, '0')}',
        },
      );
      final res = await _client
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        return json.decode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  /// Mirror a transaction write to MongoDB (best-effort, fire-and-forget).
  Future<void> syncTransaction(Map<String, dynamic> txData) async {
    try {
      final headers = await _headers();
      if (headers == null) return;
      await _client
          .post(
            Uri.parse('$_base/transactions'),
            headers: headers,
            body: json.encode(txData),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // Intentionally swallowed — Firestore is source of truth
    }
  }
}
