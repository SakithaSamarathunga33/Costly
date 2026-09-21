// Run: cd server && dart run test/auth_check.dart
// Checks the auth gate rejects unauthenticated / forged requests (no Mongo needed).
import 'dart:convert';
import 'dart:io';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:expense_tracker_server/security.dart';
import 'package:shelf/shelf.dart';

var failed = false;
void check(String name, bool ok) {
  if (!ok) failed = true;
  print('${ok ? 'PASS' : 'FAIL'}  $name');
}

Future<int> status(Handler h, String method, String path,
    {Map<String, String> headers = const {}}) async {
  final res = await h(Request(method, Uri.parse('http://x/$path'), headers: headers));
  return res.statusCode;
}

Future<void> main() async {
  final handler = const Pipeline()
      .addMiddleware(requireFirebaseAuth())
      .addHandler((r) => Response.ok('${r.context['uid'] ?? 'open'}'));

  final forged = JWT({'sub': 'victim-uid'}, header: {'kid': 'nope'})
      .sign(SecretKey('anything'), algorithm: JWTAlgorithm.HS256);
  final noneAlg = '${base64Url.encode(utf8.encode('{"alg":"none","typ":"JWT","kid":"nope"}'))}'
      '.${base64Url.encode(utf8.encode('{"sub":"victim-uid"}'))}.';

  check('health stays open', await status(handler, 'GET', 'health') == 200);
  check('preflight stays open', await status(handler, 'OPTIONS', 'transactions') == 200);
  check('no token -> 401', await status(handler, 'GET', 'transactions/x') == 401);
  check('garbage token -> 401',
      await status(handler, 'GET', 'transactions/x', headers: {'authorization': 'Bearer abc'}) == 401);
  check('HS256 forged token -> 401',
      await status(handler, 'GET', 'transactions/x', headers: {'authorization': 'Bearer $forged'}) == 401);
  check('alg=none token -> 401',
      await status(handler, 'GET', 'transactions/x', headers: {'authorization': 'Bearer $noneAlg'}) == 401);
  check('non-bearer scheme -> 401',
      await status(handler, 'GET', 'transactions/x', headers: {'authorization': 'Basic abc'}) == 401);

  exit(failed ? 1 : 0);
}
