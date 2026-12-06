import 'dart:io';

import 'package:expense_tracker/models/user_model.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:expense_tracker/services/local_photos.dart';
import 'package:expense_tracker/services/profile_service.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory root;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    LocalDb.useDatabase(
        await databaseFactoryMemory.openDatabase(sembastInMemoryDatabasePath));
    root = await Directory.systemTemp.createTemp('costly_profile_test');
    LocalPhotos.useRoot(root);
  });

  tearDown(() => root.delete(recursive: true));

  Future<ProfileProvider> setUpProfile() async {
    final provider = ProfileProvider();
    await provider.initialize();
    await provider.completeSetup(name: 'Sam', currency: 'LKR');
    return provider;
  }

  test('a fresh install has no profile, so setup is still to do', () async {
    final provider = ProfileProvider();

    await provider.initialize();

    expect(provider.isSetUp, isFalse);
    expect(provider.isInitialized, isTrue);
  });

  test('finishing setup saves the profile for the next launch', () async {
    await setUpProfile();

    final nextLaunch = ProfileProvider();
    await nextLaunch.initialize();

    expect(nextLaunch.isSetUp, isTrue);
    expect(nextLaunch.userId, kLocalUserId);
    expect(nextLaunch.userName, 'Sam');
    expect(nextLaunch.userCurrency, 'LKR');
  });

  test('picking a currency during setup counts as choosing one', () async {
    final provider = await setUpProfile();
    expect(provider.currencyChosen, isTrue);
  });

  test('setup refuses a blank name and saves nothing', () async {
    final provider = ProfileProvider();
    await provider.initialize();

    final ok = await provider.completeSetup(name: '   ', currency: 'USD');

    expect(ok, isFalse);
    expect(provider.isSetUp, isFalse);
    expect(provider.error, isNotNull);
    expect(await ProfileService().load(), isNull);
  });

  test('profile edits are saved', () async {
    final provider = await setUpProfile();

    await provider.updateProfile(name: 'Alex', phone: '123');
    await provider.updateCurrency('USD');

    final saved = await ProfileService().load();
    expect(saved?.name, 'Alex');
    expect(saved?.phone, '123');
    expect(saved?.currency, 'USD');
  });

  test('a new photo is saved on the phone and replaces the old one', () async {
    final provider = await setUpProfile();
    Future<XFile> photo(String name) async {
      final file = File('${root.path}/$name');
      await file.writeAsBytes([1, 2]);
      return XFile(file.path);
    }

    await provider.updateProfilePicture(await photo('a.jpg'));
    final first = provider.userProfilePicUrl;
    await provider.updateProfilePicture(await photo('b.jpg'));
    final second = provider.userProfilePicUrl;

    expect(first, startsWith('avatars/'));
    expect(second, isNot(first));
    expect(await LocalPhotos.fileOf(first!).exists(), isFalse);
    expect(await LocalPhotos.fileOf(second!).exists(), isTrue);
    expect((await ProfileService().load())?.profilePicUrl, second);
  });

  test('erasing deletes records and receipts but keeps the profile', () async {
    final provider = await setUpProfile();
    final receipt = LocalPhotos.fileOf('receipts/r.jpg');
    await receipt.parent.create(recursive: true);
    await receipt.writeAsBytes([1]);
    await TransactionService().addTransaction(
      userId: kLocalUserId,
      title: 'Tea',
      amount: 1,
      type: 'expense',
      category: 'Food',
      date: DateTime(2026),
      receiptUrl: 'receipts/r.jpg',
    );

    final ok = await provider.eraseAllData();

    expect(ok, isTrue);
    expect(await TransactionService().getTransactions(kLocalUserId), isEmpty);
    expect(await receipt.exists(), isFalse);
    expect(await ProfileService().load(), isA<UserModel>());
  });

  group('a profile that will not load', () {
    test('is reported as a failure, not as "no profile yet"', () async {
      final service = _FlakyProfileService()..failing = true;
      final provider = ProfileProvider(service: service);

      await provider.initialize();

      expect(provider.loadFailed, isTrue);
      expect(provider.isSetUp, isFalse);
      expect(provider.error, isNotNull);
    });

    test('a fresh install is not a failure', () async {
      final provider = ProfileProvider();
      await provider.initialize();
      expect(provider.loadFailed, isFalse);
    });

    test('setup refuses to overwrite a profile that could not be read',
        () async {
      final service = _FlakyProfileService()..failing = true;
      final provider = ProfileProvider(service: service);
      await provider.initialize();

      final ok = await provider.completeSetup(name: 'Sam', currency: 'LKR');

      expect(ok, isFalse);
      expect(service.saved, isEmpty);
    });

    test('initialising again after the disk recovers loads the profile',
        () async {
      final service = _FlakyProfileService()..failing = true;
      final provider = ProfileProvider(service: service);
      await provider.initialize();
      service.failing = false;
      service.stored = UserModel(id: kLocalUserId, name: 'Real');

      await provider.initialize();

      expect(provider.loadFailed, isFalse);
      expect(provider.isSetUp, isTrue);
      expect(provider.userName, 'Real');
    });
  });
}

class _FlakyProfileService extends ProfileService {
  bool failing = false;
  UserModel? stored;
  final saved = <UserModel>[];

  @override
  Future<UserModel?> load() async {
    if (failing) throw Exception('disk');
    return stored;
  }

  @override
  Future<void> save(UserModel user) async => saved.add(user);
}
