import 'dart:io';

import 'package:expense_tracker/models/custom_bank.dart';
import 'package:expense_tracker/models/user_model.dart';
import 'package:expense_tracker/models/wallet_model.dart';
import 'package:expense_tracker/providers/bank_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/sms_inbox_provider.dart';
import 'package:expense_tracker/services/backup_service.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:expense_tracker/services/local_photos.dart';
import 'package:expense_tracker/services/profile_service.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/services/wallet_service.dart';
import 'package:expense_tracker/utils/constants.dart';
import 'package:expense_tracker/utils/countries.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('costly_own');
    LocalPhotos.useRoot(root);
    LocalDb.useDatabase(await databaseFactoryMemory
        .openDatabase('own_${DateTime.now().microsecondsSinceEpoch}.db'));
  });
  tearDown(() => root.delete(recursive: true));

  Future<String> picture(String content) async {
    final file = File('${root.path}/picked.png');
    await file.writeAsString(content);
    return LocalPhotos.save(XFile(file.path), folder: kPicturesFolder);
  }

  Future<void> saveProfile({String? country}) =>
      ProfileService().save(UserModel(
          id: kLocalUserId, name: 'Sam', currency: 'LKR', country: country));

  group("the user's own banks", () {
    test('are saved, renamed and read back', () async {
      final banks = BankProvider();
      final logo = await picture('logo');
      final chase = await banks.save(name: ' Chase ', logo: logo);
      await banks.save(name: 'Amex');
      expect(banks.banks.map((b) => b.name), ['Amex', 'Chase']);
      await banks.save(id: chase.id, name: 'Chase UK', logo: logo);

      final again = BankProvider();
      await again.load();
      expect(again.byId(chase.id)?.name, 'Chase UK');
      expect(again.byId(chase.id)?.logo, logo);
    });

    test('deleting one unlinks its wallets and keeps them', () async {
      final banks = BankProvider();
      final mine = await banks.save(name: 'Chase');
      final service = WalletService();
      await service.add(WalletModel(
          id: 'w1',
          userId: kLocalUserId,
          name: 'Card',
          bank: mine.id,
          account: '1234',
          createdAt: DateTime(2026)));
      expect((await service.getAll(kLocalUserId)).single.bank, mine.id);

      await banks.delete(mine.id);

      final wallet = (await service.getAll(kLocalUserId)).single;
      expect((wallet.name, wallet.bank, wallet.account), ('Card', null, null));
      expect(banks.banks, isEmpty);
    });

    test('a wallet refuses a made-up bank', () {
      Map<String, dynamic> map(String bank) => {'name': 'x', 'bank': bank};
      expect(WalletModel.fromMap(map('custom_x'), 'a').bank, isNull);
      expect(WalletModel.fromMap(map('../evil'), 'a').bank, isNull);
      expect(isCustomBank('custom_${newLocalId()}'), isTrue);
    });
  });

  group('own pictures', () {
    test('stand behind an icon, and only their own', () async {
      final a = await picture('a'), b = await picture('b');
      expect(getCategoryIcon(a), getCategoryIcon(a));
      expect(getCategoryIcon(a), isNot(getCategoryIcon(b)));
      expect(isOwnPicture(a), isTrue);
      for (final bad in ['restaurant', 'pictures/../x.png', 'receipts/a.jpg']) {
        expect(isOwnPicture(bad), isFalse, reason: bad);
      }
    });

    test('the sweep removes only pictures nothing uses', () async {
      final icon = await picture('icon');
      final logo = await picture('logo');
      final unused = await picture('unused');
      await localStore('custom_categories').record('c').put(await LocalDb.db, {
        'userId': kLocalUserId,
        'name': 'Yoga',
        'icon': icon,
        'color': 1,
        'type': 'expense',
      });
      await BankProvider().save(name: 'Chase', logo: logo);

      await TransactionService().sweepOrphanPictures();

      expect(await LocalPhotos.fileOf(icon).exists(), isTrue);
      expect(await LocalPhotos.fileOf(logo).exists(), isTrue);
      expect(await LocalPhotos.fileOf(unused).exists(), isFalse);
    });

    test('a backup brings banks, pictures and the country back', () async {
      await saveProfile(country: 'DE');
      final logo = await picture('the logo');
      final bank = await BankProvider().save(name: 'N26', logo: logo);
      final service = BackupService(workDir: root);
      final zip = await service.createBackup();

      await ProfileService().eraseRecords();
      expect(await LocalPhotos.fileOf(logo).exists(), isFalse,
          reason: 'an erase takes the pictures too');
      await service.restore(zip);

      final banks = BankProvider();
      await banks.load();
      expect(banks.byId(bank.id)?.logo, logo);
      expect(await LocalPhotos.fileOf(logo).readAsString(), 'the logo');
      expect((await ProfileService().load())?.country, 'DE');
    });
  });

  group('country', () {
    test('every code has a flag and a name, and search finds it', () {
      expect(kCountries['LK'], 'Sri Lanka');
      expect(countryFlag('LK'), '\u{1F1F1}\u{1F1F0}');
      expect(searchCountries('sri').first, 'LK');
      expect(searchCountries('land').length, greaterThan(5));
      expect(searchCountries('zzz'), isEmpty);
      expect(currencyForCountry('LK'), 'LKR');
      expect(currencyForCountry('DE'), 'EUR');
      expect(currencyForCountry('BR'), isNull);
    });

    test('an old profile is settled once, and stays so', () async {
      await saveProfile();
      final profile = ProfileProvider();
      await profile.initialize();
      expect(profile.userCountry, 'LK', reason: 'it used rupees');
      expect((await ProfileService().load())?.country, 'LK');
      await profile.updateCurrency('USD');
      expect(profile.inSriLanka, isTrue, reason: 'money is not a place');
      await profile.updateCountry('AE');
      expect(profile.inSriLanka, isFalse);
      expect(profile.userCurrency, 'USD', reason: 'amounts keep theirs');
    });

    test('dollars count as Sri Lanka only for someone who used bank SMS',
        () async {
      final user = UserModel(id: kLocalUserId, name: 'Sam', currency: 'USD');
      await ProfileService().save(user);
      final stranger = ProfileProvider();
      await stranger.initialize();
      expect((stranger.userCountry, stranger.inSriLanka), (null, false));

      // Even switched off since: they were there.
      SharedPreferences.setMockInitialValues({'sms_enabled': false});
      final before = ProfileProvider();
      await before.initialize();
      expect(before.userCountry, 'LK');
    });
  });

  group('bank SMS by country', () {
    var reads = 0;
    SmsInboxProvider inbox() => SmsInboxProvider(
        supported: true,
        allowed: false,
        requestPermission: () async => true,
        reader: (_) async {
          reads++;
          return const [];
        });
    setUp(() => reads = 0);

    test('nothing is read or offered outside Sri Lanka', () async {
      SharedPreferences.setMockInitialValues({'sms_enabled': true});
      final sms = inbox();
      expect(sms.supported, isFalse);
      await sms.setRegion('GB');
      await sms.scan();
      expect((sms.supported, sms.enabled, reads), (false, false, 0));
      expect(await sms.enable(), isFalse);
    });

    test('Sri Lanka turns it on; leaving switches reading off for good',
        () async {
      SharedPreferences.setMockInitialValues({'sms_enabled': true});
      final sms = inbox();
      await sms.setRegion('LK');
      expect((sms.enabled, reads), (true, 1));

      await sms.setRegion('AE');
      expect(sms.enabled, isFalse);
      await sms.setRegion('LK');
      expect((sms.supported, sms.enabled, reads), (true, false, 1),
          reason: 'back home it waits to be turned on again');
      sms.dispose();
    });
  });
}
