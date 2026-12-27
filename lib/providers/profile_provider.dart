import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../services/database_service.dart';
import '../services/local_photos.dart';
import '../services/profile_service.dart';
import '../utils/constants.dart';
import '../utils/friendly_error.dart';

/// The person using this install. There are no accounts or passwords: the
/// profile is created by the setup screens and lives on the phone.
class ProfileProvider extends ChangeNotifier {
  ProfileProvider({ProfileService? service})
      : _service = service ?? ProfileService();

  final ProfileService _service;

  UserModel? _user;
  bool _isLoading = false;
  String? _error;
  bool _isInitialized = false;
  bool _loadFailed = false;

  UserModel? get user => _user;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// False until the setup screens have saved a profile.
  bool get isSetUp => _user != null;
  bool get isInitialized => _isInitialized;

  /// True when the saved profile could not be read (the database would not
  /// open). Not the same as a fresh install: [isSetUp] is false in both, but
  /// only a fresh install may run setup. Setup would overwrite the real profile.
  bool get loadFailed => _loadFailed;
  String get userId => _user?.id ?? '';
  String get userName => _user?.name ?? 'User';
  String? get userProfilePicUrl => _user?.profilePicUrl;
  String get userPhone => _user?.phone ?? '';
  String get userCurrency => _user?.currency ?? 'USD';

  /// Where the user lives, or null if they were never asked.
  String? get userCountry => _user?.country;

  /// Whether to offer what only works in Sri Lanka (its banks and their SMS).
  bool get inSriLanka => _user == null || userCountry == 'LK';

  String get currencySymbol => getCurrencySymbol(userCurrency);

  /// True once the user has picked a currency themselves (the default does not
  /// count); drives Home's first-run checklist. Persisted on this device.
  static const currencyChosenKey = 'currency_chosen';
  bool _currencyChosen = false;
  bool get currencyChosen => _currencyChosen;

  /// Loads the saved profile, if setup has been done.
  Future<void> initialize() async {
    _isLoading = true;
    _error = null;
    _loadFailed = false;
    notifyListeners();

    try {
      _currencyChosen =
          (await SharedPreferences.getInstance()).getBool(currencyChosenKey) ??
              false;
    } catch (e) {
      debugPrint('Currency flag: $e');
    }
    try {
      _user = await _withCountry(await _service.load());
    } catch (e) {
      debugPrint('Profile load: $e');
      _loadFailed = true;
      _error = friendlyError(e, "Couldn't load your profile");
    } finally {
      _isLoading = false;
      _isInitialized = true;
      notifyListeners();
    }
  }

  /// Settles the country of a profile from before it was asked, once: rupees,
  /// or ever having used bank SMS, means Sri Lanka. Anyone else is asked by
  /// Profile's "Not set". Decided here and stored, so switching the inbox or
  /// the currency later never changes where someone lives.
  Future<UserModel?> _withCountry(UserModel? user) async {
    if (user == null || user.country != null) return user;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (user.currency != 'LKR' && !prefs.containsKey('sms_enabled')) {
        return user;
      }
      final settled = user.copyWith(country: 'LK');
      await _service.save(settled);
      return settled;
    } catch (e) {
      debugPrint('Country: $e');
      return user.currency == 'LKR' ? user.copyWith(country: 'LK') : user;
    }
  }

  /// Runs [body] with the loading flag and error handling every action here
  /// shares. True when it finished; otherwise [error] says why.
  Future<bool> _run(Future<void> Function() body) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await body();
      return true;
    } catch (e) {
      _error = friendlyError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Saves the profile from the setup screens.
  Future<bool> completeSetup({
    required String name,
    required String currency,
    String? country,
  }) =>
      _run(() async {
        if (_loadFailed) {
          throw Exception(
              "Your saved profile couldn't be read. Restart Costly and try again");
        }
        if (name.trim().isEmpty) throw Exception('Enter your name');
        final user = UserModel(
            id: kLocalUserId,
            name: name.trim(),
            currency: currency,
            country: country);
        await _service.save(user);
        _user = user;
        await _markCurrencyChosen();
      });

  /// Keeps [imageFile] in the app's private folder as the profile photo.
  Future<bool> updateProfilePicture(XFile imageFile) async {
    final user = _user;
    if (user == null) return false;
    return _run(() async {
      final name = await LocalPhotos.save(imageFile, folder: kAvatarsFolder);
      final updated = user.copyWith(profilePicUrl: name);
      await _service.save(updated);
      _user = updated;
      await LocalPhotos.delete(user.profilePicUrl);
    });
  }

  /// Update user profile (name, phone)
  Future<bool> updateProfile({String? name, String? phone}) async {
    final user = _user;
    if (user == null) return false;
    return _run(() async {
      final updated = user.copyWith(name: name, phone: phone);
      await _service.save(updated);
      _user = updated;
    });
  }

  /// Update user currency
  Future<bool> updateCurrency(String currency) async {
    final user = _user;
    if (user == null) return false;
    return _run(() async {
      final updated = user.copyWith(currency: currency);
      await _service.save(updated);
      _user = updated;
      await _markCurrencyChosen();
    });
  }

  /// Changes only the country: amounts keep their currency.
  Future<bool> updateCountry(String country) async {
    final user = _user;
    if (user == null) return false;
    return _run(() async {
      final updated = user.copyWith(country: country);
      await _service.save(updated);
      _user = updated;
    });
  }

  Future<void> _markCurrencyChosen() async {
    _currencyChosen = true;
    try {
      await (await SharedPreferences.getInstance())
          .setBool(currencyChosenKey, true);
    } catch (e) {
      debugPrint('Currency flag: $e');
    }
  }

  /// Erase every record and receipt, keeping the profile.
  Future<bool> eraseAllData() => _run(_service.eraseRecords);

  /// Clear any error messages
  void clearError() {
    _error = null;
    notifyListeners();
  }
}
