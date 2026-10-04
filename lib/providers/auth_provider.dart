import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/cloudinary_service.dart';
import '../utils/constants.dart';
import '../utils/friendly_error.dart';

/// AuthProvider manages authentication state across the app
class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();

  UserModel? _user;
  bool _isLoading = false;
  String? _error;
  bool _isInitialized = false;

  UserModel? get user => _user;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isLoggedIn => _user != null;
  bool get isInitialized => _isInitialized;
  String get userId => _user?.id ?? '';
  String get userName => _user?.name ?? 'User';
  String get userEmail => _user?.email ?? '';
  String? get userProfilePicUrl => _user?.profilePicUrl;
  String get userPhone => _user?.phone ?? '';
  String get userCurrency => _user?.currency ?? 'USD';

  String get currencySymbol => getCurrencySymbol(userCurrency);

  /// True once the user has picked a currency themselves (the default does not
  /// count); drives Home's first-run checklist. Persisted on this device.
  static const currencyChosenKey = 'currency_chosen';
  bool _currencyChosen = false;
  bool get currencyChosen => _currencyChosen;

  /// Initialize: check if user is already signed in via Firebase Auth
  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    try {
      _currencyChosen =
          (await SharedPreferences.getInstance()).getBool(currencyChosenKey) ??
              false;
    } catch (_) {}
    final firebaseUser = FirebaseAuth.instance.currentUser;
    try {
      if (firebaseUser != null) {
        final user = await _authService.getUserById(firebaseUser.uid);
        if (user != null) {
          _user = user;
        }
      }
    } catch (e) {
      // The profile read failed (offline, no cached copy), but the Firebase
      // session is real: stay signed in on what Auth knows instead of
      // bouncing to the login screen. The profile loads on the next start.
      _error = friendlyError(e, "Couldn't load your profile");
      if (firebaseUser != null) {
        _user = UserModel(
          id: firebaseUser.uid,
          name: firebaseUser.displayName ?? 'User',
          email: firebaseUser.email ?? '',
        );
      }
    } finally {
      _isLoading = false;
      _isInitialized = true;
      notifyListeners();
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
    } on FirebaseAuthException catch (e) {
      _error = _firebaseAuthErrorMessage(e.code);
      return false;
    } catch (e) {
      _error = friendlyError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Register a new user
  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) =>
      _run(() async {
        _user = await _authService.register(
          name: name,
          email: email,
          password: password,
        );
      });

  /// Login with email and password
  Future<bool> login({
    required String email,
    required String password,
  }) =>
      _run(() async {
        _user = await _authService.login(email: email, password: password);
      });

  /// Sign in with Google
  Future<bool> signInWithGoogle() =>
      _run(() async => _user = await _authService.signInWithGoogle());

  /// Upload profile picture to Cloudinary and save URL to Firestore
  Future<bool> updateProfilePicture(XFile imageFile) async {
    if (_user == null) return false;
    return _run(() async {
      final url = await CloudinaryService().uploadImage(
        imageFile,
        folder: 'profile_pictures',
      );
      if (url == null) throw Exception('Failed to upload image');

      // Save URL to Firestore
      await _authService.updateProfilePicUrl(_user!.id, url);

      // Update local user model
      _user = _user!.copyWith(profilePicUrl: url);
    });
  }

  /// Update user profile (name, phone)
  Future<bool> updateProfile({String? name, String? phone}) async {
    if (_user == null) return false;
    return _run(() async {
      await _authService.updateUserProfile(_user!.id, name: name, phone: phone);
      _user = _user!.copyWith(
        name: name ?? _user!.name,
        phone: phone ?? _user!.phone,
      );
    });
  }

  /// Update user currency
  Future<bool> updateCurrency(String currency) async {
    if (_user == null) return false;
    return _run(() async {
      await _authService.updateUserProfile(_user!.id, currency: currency);
      _user = _user!.copyWith(currency: currency);
      _currencyChosen = true;
      try {
        await (await SharedPreferences.getInstance())
            .setBool(currencyChosenKey, true);
      } catch (_) {}
    });
  }

  /// Change password — returns true on success, sets _error on failure
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) =>
      _run(() => _authService.changePassword(
            currentPassword: currentPassword,
            newPassword: newPassword,
          ));

  /// Delete account — returns true on success; caller should navigate to login
  Future<bool> deleteAccount({String? password}) => _run(() async {
        await _authService.deleteAccount(password: password);
        _user = null;
      });

  /// Erase all of this user's data, keeping the account itself.
  Future<bool> eraseAllData({String? password}) =>
      _run(() => _authService.eraseUserData(password: password));

  /// Logout the current user
  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();
    try {
      await _authService.signOut();
    } finally {
      // Even if signOut fails (e.g. network), we clear local state
      _isLoading = false;
      _user = null;
      _error = null;
      notifyListeners();
    }
  }

  /// Clear any error messages
  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// Convert Firebase Auth error codes to user-friendly messages
  String _firebaseAuthErrorMessage(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'Email already registered';
      case 'invalid-email':
        return 'Invalid email address';
      case 'weak-password':
        return 'Password is too weak';
      // Same text for unknown email and wrong password: no account enumeration.
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Invalid email or password';
      case 'user-disabled':
        return 'This account has been disabled';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later';
      default:
        return 'Authentication failed. Please try again';
    }
  }
}
