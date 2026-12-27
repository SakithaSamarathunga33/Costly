import '../utils/countries.dart';

/// The profile of the one person using this install.
class UserModel {
  final String id;
  final String name;
  final String? profilePicUrl;
  final String? phone;
  final String currency;

  /// Where the user lives, a `kCountries` code; null on profiles from before
  /// it was asked.
  final String? country;

  UserModel({
    required this.id,
    required this.name,
    this.profilePicUrl,
    this.phone,
    this.currency = 'USD',
    this.country,
  });

  // Convert from a stored record
  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    return UserModel(
      id: id,
      name: (map['name'] as String?) ?? '',
      profilePicUrl: map['profilePicUrl'] as String?,
      phone: map['phone'] as String?,
      currency: (map['currency'] as String?) ?? 'USD',
      // An unknown code (a hand-made backup) reads as not chosen.
      country: switch (map['country']) {
        final String c when kCountries.containsKey(c) => c,
        _ => null,
      },
    );
  }

  // Convert to a stored record
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      if (profilePicUrl != null) 'profilePicUrl': profilePicUrl,
      if (phone != null) 'phone': phone,
      'currency': currency,
      if (country != null) 'country': country,
    };
  }

  // Create a copy with updated fields
  UserModel copyWith({
    String? id,
    String? name,
    String? profilePicUrl,
    String? phone,
    String? currency,
    String? country,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      profilePicUrl: profilePicUrl ?? this.profilePicUrl,
      phone: phone ?? this.phone,
      currency: currency ?? this.currency,
      country: country ?? this.country,
    );
  }
}
