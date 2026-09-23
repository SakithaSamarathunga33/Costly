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

// Category tones are authored at their Midnight (dark) value; light mode
// darkens them at render time via `AppColors.categoryTone`, exactly as the
// design's light screens do.
const List<Map<String, dynamic>> kExpenseCategories = [
  {'name': 'Food', 'icon': 'restaurant', 'color': 0xFFC4B5FD}, // violet-300
  {'name': 'Transport', 'icon': 'directions_car', 'color': 0xFFA5B4FC}, // indigo-300
  {'name': 'Shopping', 'icon': 'shopping_bag', 'color': 0xFFA78BFA}, // violet-400
  {'name': 'Bills', 'icon': 'receipt_long', 'color': 0xFFFBBF24}, // amber-400
  {'name': 'Entertainment', 'icon': 'movie', 'color': 0xFFF0ABFC}, // fuchsia-300
  {'name': 'Health', 'icon': 'local_hospital', 'color': 0xFFFDA4AF}, // rose-300
  {'name': 'Education', 'icon': 'school', 'color': 0xFF7DD3FC}, // sky-300
  {'name': 'Travel', 'icon': 'flight', 'color': 0xFF5EEAD4}, // teal-300
  {'name': 'Other', 'icon': 'more_horiz', 'color': 0xFF9893B3}, // neutral
];

const List<Map<String, dynamic>> kIncomeCategories = [
  {'name': 'Salary', 'icon': 'payments', 'color': 0xFF34D399}, // emerald-400
  {'name': 'Freelance', 'icon': 'work', 'color': 0xFFC4B5FD},
  {'name': 'Investment', 'icon': 'trending_up', 'color': 0xFF7DD3FC},
  {'name': 'Gift', 'icon': 'card_giftcard', 'color': 0xFFF0ABFC},
  {'name': 'Other', 'icon': 'more_horiz', 'color': 0xFF9893B3},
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

// Color pool for custom categories and goals, in the design's fixed order.
const List<int> kColorPool = [
  0xFFC4B5FD, // violet-300
  0xFFA5B4FC, // indigo-300
  0xFFA78BFA, // violet-400
  0xFFFBBF24, // amber-400
  0xFF34D399, // emerald-400
  0xFF7DD3FC, // sky-300
  0xFFFDA4AF, // rose-300
  0xFF5EEAD4, // teal-300
  0xFFF0ABFC, // fuchsia-300
  0xFF9893B3, // neutral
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
  return const Color(0xFF9893B3);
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
