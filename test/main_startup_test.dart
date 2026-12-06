import 'package:expense_tracker/main.dart';
import 'package:expense_tracker/services/app_lock_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('guardedInit', () {
    test('runs the task and says it worked', () async {
      var ran = false;

      final ok = await guardedInit('photos', () async => ran = true);

      expect(ok, isTrue);
      expect(ran, isTrue);
    });

    test('a task that throws does not stop start-up', () async {
      final ok = await guardedInit(
          'notifications', () async => throw Exception('no channel'));

      expect(ok, isFalse);
    });

    test('a task that throws synchronously is caught too', () async {
      final ok = await guardedInit('theme', () => throw StateError('boom'));

      expect(ok, isFalse);
    });

    test('onFailure runs only when the task failed', () async {
      var failures = 0;

      await guardedInit('ok', () async {}, onFailure: () => failures++);
      await guardedInit('bad', () async => throw Exception('x'),
          onFailure: () => failures++);

      expect(failures, 1);
    });
  });

  group('app lock that cannot be read', () {
    tearDown(() {
      AppLock.deviceSupported = AppLock.defaultDeviceSupported;
      AppLock.enabled.value = false;
    });

    test('fails closed when the phone can unlock', () async {
      AppLock.deviceSupported = () async => true;
      await AppLock.failClosed();
      expect(AppLock.enabled.value, isTrue);
    });

    test('stays open when the phone has no screen lock to pass', () async {
      AppLock.deviceSupported = () async => false;
      await AppLock.failClosed();
      expect(AppLock.enabled.value, isFalse,
          reason: 'nothing could ever unlock it');
    });

    test('fails closed when even the support check throws', () async {
      AppLock.deviceSupported = () async => throw Exception('no plugin');
      await AppLock.failClosed();
      expect(AppLock.enabled.value, isTrue);
    });

    test('init is tried twice before giving up', () async {
      var calls = 0;
      final ok = await guardedInit(
          'app lock',
          () => retryOnce(() async {
                calls++;
                if (calls == 1) throw Exception('prefs busy');
              }));
      expect(ok, isTrue);
      expect(calls, 2);
    });
  });
}
