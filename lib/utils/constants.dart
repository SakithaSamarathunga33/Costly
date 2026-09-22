import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Shown in launcher (Android/iOS) via native config; keep in sync with UI copy.
const String kAppDisplayName = 'Costly';
/// Use [PackageInfo.version] / [PackageInfo.buildNumber] in UI — do not hardcode a version string.

/// Public GitHub repo used by **Check for updates** (GitHub REST API, no token).
/// Set `kGitHubRepoOwner` to your username or org (same repo you push this app to).
/// Leave empty to hide/disable update checks.
const String kGitHubRepoOwner = 'SakithaSamarathunga33';
const String kGitHubRepoName = 'Costly';

// App color palette
const Color kPrimary = Color(0xFF5D3891);
const Color kBgDark = Color(0xFFF5F5F5);
const Color kCardDark = Color(0xFFE8E2E2);
const Color kTextMain = Color(0xFF2D2D2D);
const Color kAccentOrange = Color(0xFFF99417);

// Transaction categories with icons and colors
const List<Map<String, dynamic>> kExpenseCategories = [
  {'name': 'Food', 'icon': 'restaurant', 'color': 0xFFFF9800},
  {'name': 'Transport', 'icon': 'directions_car', 'color': 0xFF2196F3},
  {'name': 'Shopping', 'icon': 'shopping_bag', 'color': 0xFF9C27B0},
  {'name': 'Bills', 'icon': 'receipt_long', 'color': 0xFF4CAF50},
  {'name': 'Entertainment', 'icon': 'movie', 'color': 0xFFE91E63},
  {'name': 'Health', 'icon': 'local_hospital', 'color': 0xFFFF5722},
  {'name': 'Education', 'icon': 'school', 'color': 0xFF3F51B5},
  {'name': 'Travel', 'icon': 'flight', 'color': 0xFF00BCD4},
  {'name': 'Other', 'icon': 'more_horiz', 'color': 0xFF607D8B},
];

const List<Map<String, dynamic>> kIncomeCategories = [
  {'name': 'Salary', 'icon': 'payments', 'color': 0xFF4CAF50},
  {'name': 'Freelance', 'icon': 'work', 'color': 0xFF5D3891},
  {'name': 'Investment', 'icon': 'trending_up', 'color': 0xFF2196F3},
  {'name': 'Gift', 'icon': 'card_giftcard', 'color': 0xFFE91E63},
  {'name': 'Other', 'icon': 'more_horiz', 'color': 0xFF607D8B},
];

// Icon pool for custom categories — users pick from these
const Map<String, IconData> kIconPool = {
  'restaurant': Symbols.restaurant_rounded,
  'directions_car': Symbols.directions_car_rounded,
  'shopping_bag': Symbols.shopping_bag_rounded,
  'receipt_long': Symbols.receipt_long_rounded,
  'movie': Symbols.movie_rounded,
  'local_hospital': Symbols.local_hospital_rounded,
  'school': Symbols.school_rounded,
  'flight': Symbols.flight_rounded,
  'payments': Symbols.payments_rounded,
  'work': Symbols.work_rounded,
  'trending_up': Symbols.trending_up_rounded,
  'card_giftcard': Symbols.card_giftcard_rounded,
  'bolt': Symbols.bolt_rounded,
  'home': Symbols.home_rounded,
  'more_horiz': Symbols.more_horiz_rounded,
  'pets': Symbols.pets_rounded,
  'fitness_center': Symbols.fitness_center_rounded,
  'coffee': Symbols.coffee_rounded,
  'wifi': Symbols.wifi_rounded,
  'phone_android': Symbols.phone_android_rounded,
  'laptop': Symbols.laptop_rounded,
  'brush': Symbols.brush_rounded,
  'music_note': Symbols.music_note_rounded,
  'sports_esports': Symbols.sports_esports_rounded,
  'child_care': Symbols.child_care_rounded,
  'checkroom': Symbols.checkroom_rounded,
  'local_grocery_store': Symbols.local_grocery_store_rounded,
  'local_gas_station': Symbols.local_gas_station_rounded,
  'local_parking': Symbols.local_parking_rounded,
  'build': Symbols.build_rounded,
  'savings': Symbols.savings_rounded,
  'attach_money': Symbols.attach_money_rounded,
  'account_balance': Symbols.account_balance_rounded,
  'store': Symbols.store_rounded,
  'favorite': Symbols.favorite_rounded,
  'sports_soccer': Symbols.sports_soccer_rounded,
  'cake': Symbols.cake_rounded,
  'local_laundry_service': Symbols.local_laundry_service_rounded,
  'book': Symbols.book_rounded,
  'handyman': Symbols.handyman_rounded,
  'psychology': Symbols.psychology_rounded,
  'smart_toy': Symbols.smart_toy_rounded,
};

// Color pool for custom categories
const List<int> kColorPool = [
  0xFFFF9800, // Orange
  0xFF2196F3, // Blue
  0xFF9C27B0, // Purple
  0xFF4CAF50, // Green
  0xFFE91E63, // Pink
  0xFFFF5722, // Deep Orange
  0xFF3F51B5, // Indigo
  0xFF00BCD4, // Cyan
  0xFF607D8B, // Blue Grey
  0xFF795548, // Brown
  0xFF009688, // Teal
  0xFFFFC107, // Amber
];

// Currency options
const List<Map<String, String>> kCurrencyOptions = [
  {'code': 'USD', 'symbol': '\$', 'name': 'US Dollar'},
  {'code': 'LKR', 'symbol': 'Rs', 'name': 'Sri Lankan Rupee'},
  {'code': 'INR', 'symbol': '₹', 'name': 'Indian Rupee'},
  {'code': 'EUR', 'symbol': '€', 'name': 'Euro'},
  {'code': 'GBP', 'symbol': '£', 'name': 'British Pound'},
  {'code': 'JPY', 'symbol': '¥', 'name': 'Japanese Yen'},
  {'code': 'AUD', 'symbol': 'A\$', 'name': 'Australian Dollar'},
  {'code': 'CAD', 'symbol': 'C\$', 'name': 'Canadian Dollar'},
  {'code': 'SGD', 'symbol': 'S\$', 'name': 'Singapore Dollar'},
  {'code': 'MYR', 'symbol': 'RM', 'name': 'Malaysian Ringgit'},
];

String getCurrencySymbol(String code) {
  for (var currency in kCurrencyOptions) {
    if (currency['code'] == code) {
      return currency['symbol'] ?? '\$';
    }
  }
  return '\$';
}

// Helper to get icon data from string name
IconData getCategoryIcon(String iconName) {
  return kIconPool[iconName] ?? Symbols.more_horiz_rounded;
}

// Helper to get category color (checks built-in + optional custom list)
Color getCategoryColor(String category,
    [List<Map<String, dynamic>> customCategories = const []]) {
  for (var cat in [
    ...kExpenseCategories,
    ...kIncomeCategories,
    ...customCategories
  ]) {
    if (cat['name'] == category) {
      return Color(cat['color'] as int);
    }
  }
  return const Color(0xFF607D8B);
}

// Helper to get category icon by category name (checks built-in + optional custom list)
IconData getCategoryIconByName(String category,
    [List<Map<String, dynamic>> customCategories = const []]) {
  for (var cat in [
    ...kExpenseCategories,
    ...kIncomeCategories,
    ...customCategories
  ]) {
    if (cat['name'] == category) {
      return getCategoryIcon(cat['icon'] as String);
    }
  }
  return Symbols.more_horiz_rounded;
}
