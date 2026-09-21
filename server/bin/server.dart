import 'dart:convert';
import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:uuid/uuid.dart';
import 'package:expense_tracker_server/security.dart';

const String transactionsCollection = 'transactions';

late Db db;
final uuid = const Uuid();

/// Log the real error server-side; never echo it to the client.
Response serverError(String what, Object e) {
  stderr.writeln('$what failed: $e');
  return errorResponse('$what failed', statusCode: 500);
}

/// The caller's Firebase uid, set by [requireFirebaseAuth].
String uidOf(Request request) => request.context['uid'] as String;

/// Convert MongoDB document - handle ObjectId
Map<String, dynamic> cleanDoc(Map<String, dynamic> doc) {
  final map = Map<String, dynamic>.from(doc);
  if (map['_id'] is ObjectId) {
    map['_id'] = (map['_id'] as ObjectId).oid;
  }
  return map;
}

void main() async {
  // Connection string comes from the environment, never from source control.
  final mongoDbUrl = Platform.environment['MONGO_URL'];
  if (mongoDbUrl == null || mongoDbUrl.isEmpty) {
    stderr.writeln('MONGO_URL is not set');
    exit(1);
  }
  print('Connecting to MongoDB...');
  db = await Db.create(mongoDbUrl);
  await db.open();
  print('Connected to MongoDB successfully');

  final router = Router();

  // CORS preflight handler
  router.options('/<ignored|.*>', (Request request) {
    return Response.ok('', headers: corsHeaders);
  });

  // Health check
  router.get('/health', (Request request) {
    return jsonResponse({'status': 'ok'});
  });

  // ==================== TRANSACTION ROUTES ====================
  // Identity comes only from the verified Firebase ID token. A caller can only
  // read, write or delete their own transactions.

  /// GET /transactions/:userId - Get all transactions for the caller
  router.get('/transactions/<userId>', (Request request, String userId) async {
    if (userId != uidOf(request)) return errorResponse('Forbidden', statusCode: 403);
    try {
      final results = await db
          .collection(transactionsCollection)
          .find({'userId': userId})
          .toList();

      // Sort by date descending
      results.sort((a, b) {
        final dateA = a['date']?.toString() ?? '';
        final dateB = b['date']?.toString() ?? '';
        return dateB.compareTo(dateA);
      });

      return jsonResponse(results.map(cleanDoc).toList());
    } catch (e) {
      return serverError('Fetching transactions', e);
    }
  });

  /// POST /transactions - Add a transaction for the caller
  router.post('/transactions', (Request request) async {
    try {
      final body = jsonDecode(await request.readAsString());
      if (body is! Map) return errorResponse('Invalid body');
      final title = (body['title'] ?? '').toString().trim();
      final amount = body['amount'];
      final type = body['type'] ?? 'expense';

      if (title.isEmpty || title.length > 200) {
        return errorResponse('Title is required (max 200 characters)');
      }
      if (amount is! num || !amount.isFinite || amount <= 0) {
        return errorResponse('Amount must be greater than zero');
      }
      if (type != 'income' && type != 'expense') {
        return errorResponse('Type must be income or expense');
      }

      final transaction = {
        'transactionId': uuid.v4(),
        'userId': uidOf(request),
        'title': title,
        'amount': amount.toDouble(),
        'type': type,
        'category': (body['category'] ?? 'Other').toString(),
        'date': (body['date'] ?? DateTime.now().toIso8601String()).toString(),
        'notes': (body['notes'] ?? '').toString().trim(),
      };

      await db.collection(transactionsCollection).insertOne(transaction);

      return jsonResponse(transaction);
    } on FormatException {
      return errorResponse('Invalid JSON');
    } catch (e) {
      return serverError('Adding transaction', e);
    }
  });

  /// GET /analytics/summary?userId=X&month=YYYY-MM - Monthly totals by category
  router.get('/analytics/summary', (Request request) async {
    try {
      final params = request.url.queryParameters;
      final userId = params['userId'] ?? '';
      final month = params['month'] ?? ''; // e.g. '2026-04'

      if (userId.isEmpty || month.isEmpty) {
        return errorResponse('userId and month are required');
      }
      if (userId != uidOf(request)) return errorResponse('Forbidden', statusCode: 403);

      // Parse month prefix for date filtering (stored as ISO strings)
      final results = await db
          .collection(transactionsCollection)
          .find({'userId': userId})
          .toList();

      final monthResults = results.where((doc) {
        final dateStr = doc['date']?.toString() ?? '';
        return dateStr.startsWith(month);
      }).toList();

      double totalIncome = 0;
      double totalExpenses = 0;
      final Map<String, double> byCategory = {};

      for (final tx in monthResults) {
        final amount = (tx['amount'] ?? 0).toDouble();
        final type = tx['type']?.toString() ?? 'expense';
        final category = tx['category']?.toString() ?? 'Other';

        if (type == 'income') {
          totalIncome += amount;
        } else {
          totalExpenses += amount;
          byCategory[category] = (byCategory[category] ?? 0) + amount;
        }
      }

      return jsonResponse({
        'userId': userId,
        'month': month,
        'totalIncome': totalIncome,
        'totalExpenses': totalExpenses,
        'netCashFlow': totalIncome - totalExpenses,
        'byCategory': byCategory,
        'transactionCount': monthResults.length,
      });
    } catch (e) {
      return serverError('Analytics', e);
    }
  });

  /// DELETE /transactions/:transactionId - Delete one of the caller's transactions
  router.delete('/transactions/<transactionId>',
      (Request request, String transactionId) async {
    try {
      await db.collection(transactionsCollection).deleteOne({
        'transactionId': transactionId,
        'userId': uidOf(request),
      });
      return jsonResponse({'message': 'Transaction deleted'});
    } catch (e) {
      return serverError('Deleting transaction', e);
    }
  });

  final handler = const Pipeline()
      .addMiddleware(logRequests())
      .addMiddleware(requireFirebaseAuth())
      .addHandler(router.call);

  // Start the server
  final port = int.parse(Platform.environment['PORT'] ?? '8080');
  final server = await shelf_io.serve(handler, InternetAddress.anyIPv4, port);
  print('Server running on http://${server.address.host}:${server.port}');
}
