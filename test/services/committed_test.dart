import 'dart:async';

import 'package:expense_tracker/services/database_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('returns without waiting for a server ack that never comes', () async {
    // Offline, a Firestore write's Future stays pending until reconnect.
    final pending = Completer<void>().future;
    await committed(pending).timeout(const Duration(milliseconds: 100));
  });

  test('a rejected write is logged, never thrown', () async {
    final logged = <String?>[];
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) => logged.add(message);
    addTearDown(() => debugPrint = original);

    await committed(Future<void>.error(StateError('permission-denied')));
    // Let the rejection reach its handler.
    await Future<void>.delayed(Duration.zero);

    expect(logged.single, contains('permission-denied'));
  });

  test('a rejected write is published for the app root', () async {
    final seen = <WriteFailure?>[];
    void listener() => seen.add(WriteFailures.notifier.value);
    WriteFailures.notifier.addListener(listener);
    addTearDown(() => WriteFailures.notifier.removeListener(listener));
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) {};
    addTearDown(() => debugPrint = original);

    await committed(Future<void>.error(StateError('boom')));
    await Future<void>.delayed(Duration.zero);

    expect(seen, hasLength(1));
    expect(seen.single!.message, isNotEmpty);
  });
}
