import 'dart:convert';
import 'dart:io';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:shelf/shelf.dart';

/// Firebase project whose ID tokens this server accepts.
final String firebaseProjectId =
    Platform.environment['FIREBASE_PROJECT_ID'] ?? 'costly-fe754';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, DELETE, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization',
};

/// JSON response helper
Response jsonResponse(Object? body, {int statusCode = 200}) {
  return Response(
    statusCode,
    body: jsonEncode(body),
    headers: {'Content-Type': 'application/json', ...corsHeaders},
  );
}

/// Error response helper
Response errorResponse(String message, {int statusCode = 400}) {
  return jsonResponse({'error': message}, statusCode: statusCode);
}

const _certsUrl =
    'https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com';

var _certs = <String, String>{};
var _certsAt = DateTime.fromMillisecondsSinceEpoch(0);

/// Google's signing cert for [kid]. Refreshed hourly; an unknown kid triggers a
/// refresh at most once a minute so forged kids cannot hammer Google.
Future<String?> _certFor(String kid) async {
  final age = DateTime.now().difference(_certsAt);
  if (age > const Duration(hours: 1) ||
      (!_certs.containsKey(kid) && age > const Duration(minutes: 1))) {
    _certsAt = DateTime.now(); // also on failure: keep the old certs, retry later
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final res = await (await client.getUrl(Uri.parse(_certsUrl))).close();
      if (res.statusCode == 200) {
        final json = jsonDecode(await res.transform(utf8.decoder).join());
        _certs = (json as Map<String, dynamic>).cast<String, String>();
      }
    } catch (e) {
      stderr.writeln('Could not refresh Firebase certs: $e');
    } finally {
      client.close();
    }
  }
  return _certs[kid];
}

/// Returns the Firebase uid for a valid ID token (signature, expiry, audience,
/// issuer all checked), or null.
Future<String?> verifyIdToken(String token) async {
  try {
    final header = JWT.decode(token).header;
    final kid = header?['kid'];
    if (header?['alg'] != 'RS256' || kid is! String) return null;
    final cert = await _certFor(kid);
    if (cert == null) return null;
    final jwt = JWT.verify(
      token,
      RSAPublicKey.cert(cert),
      audience: Audience.one(firebaseProjectId),
      issuer: 'https://securetoken.google.com/$firebaseProjectId',
    );
    final payload = jwt.payload;
    final sub = jwt.subject;
    if (payload is! Map || payload['exp'] is! num) return null;
    return (sub == null || sub.isEmpty) ? null : sub;
  } catch (_) {
    return null;
  }
}

/// Rejects requests without a valid Firebase ID token (`Authorization: Bearer ...`).
/// The caller's uid is available as `request.context['uid']`. `/health` and CORS
/// preflight stay open.
Middleware requireFirebaseAuth() => (inner) => (request) async {
      if (request.method == 'OPTIONS' || request.url.path == 'health') {
        return inner(request);
      }
      final header = request.headers['authorization'] ?? '';
      final uid = header.startsWith('Bearer ')
          ? await verifyIdToken(header.substring(7).trim())
          : null;
      if (uid == null) return errorResponse('Unauthorized', statusCode: 401);
      return inner(request.change(context: {'uid': uid}));
    };
