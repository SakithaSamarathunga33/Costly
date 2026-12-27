import '../services/local_photos.dart';

/// A bank the user added: a name and, if they like, its logo. For wallets
/// only: bank SMS reads the built-in Sri Lankan banks and never these.
class CustomBank {
  const CustomBank({required this.id, required this.name, this.logo});

  final String id;
  final String name;

  /// A photo name in `pictures/`; null draws the bank's initials.
  final String? logo;

  /// Throws [FormatException] on a record the app could not use, so a damaged
  /// or hand-made backup is refused.
  factory CustomBank.fromMap(Map<String, dynamic> map, String id) {
    final name = map['name'];
    final logo = map['logo'];
    if (!isCustomBank(id) ||
        name is! String ||
        name.trim().isEmpty ||
        name.length > kMaxBankName ||
        (logo != null && (logo is! String || !isOwnPicture(logo)))) {
      throw const FormatException('Not a bank');
    }
    return CustomBank(id: id, name: name, logo: logo as String?);
  }

  Map<String, Object?> toMap() => {
        'name': name,
        if (logo != null) 'logo': logo,
      };
}

const int kMaxBankName = 40;

final _customBankId = RegExp(r'^custom_[A-Za-z0-9]{20}$');

/// Whether a wallet's `bank` is one the user added, not a `kSmsBanks` key.
bool isCustomBank(String? key) => key != null && _customBankId.hasMatch(key);

/// Whether [name] is a stored picture of the user's own.
bool isOwnPicture(String name) =>
    name.startsWith('$kPicturesFolder/') && kPhotoNamePattern.hasMatch(name);
