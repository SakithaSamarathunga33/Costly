/// Sri Lankan shops and services the add sheet offers as one-tap titles, and
/// that bank SMS and typed titles are matched against. Pure Dart.
///
/// Nothing extra is stored: a row's shop is read from its title
/// ([shopForTitle]). Picking a shop in the add sheet sets the title to its
/// name, bank alerts carry the merchant, and typed titles match too, so old
/// rows show their shop as well. Logos are the brands' own marks
/// (`ShopLogo`), shown only in the GitHub build; Costly is not affiliated
/// with any of them.
library;

/// How the "All shops" sheet groups them, in this order.
enum ShopGroup {
  groceries('Groceries'),
  food('Food & delivery'),
  transport('Transport & fuel'),
  bills('Bills & phone'),
  subscriptions('Subscriptions'),
  shopping('Online shopping'),
  fashion('Fashion'),
  electronics('Electronics');

  const ShopGroup(this.label);
  final String label;
}

class Shop {
  const Shop({
    required this.key,
    required this.name,
    required this.group,
    required this.category,
    required this.color,
    required this.keywords,
  });

  /// Stored on the transaction; never rename one.
  final String key;
  final String name;
  final ShopGroup group;

  /// Built-in expense category picked with the shop (a name from
  /// `kExpenseCategories`).
  final String category;

  /// Brand colour (ARGB) for the name tile drawn where the logo is not.
  final int color;

  /// Words that identify the shop in a bank alert or a typed title, matched
  /// case-insensitively as whole words (spaces may be missing in alerts).
  /// Never an everyday phrase ("PICK ME", "NO LIMIT", "CPC"): a match puts
  /// the brand's mark on the row.
  final List<String> keywords;
}

const List<Shop> kShops = [
  // Groceries
  Shop(
      key: 'keells',
      name: 'Keells',
      group: ShopGroup.groceries,
      category: 'Food',
      color: 0xFF00A651,
      keywords: ['KEELLS', 'KEELLS SUPER']),
  Shop(
      key: 'cargills',
      name: 'Cargills Food City',
      group: ShopGroup.groceries,
      category: 'Food',
      color: 0xFFE2231A,
      keywords: ['CARGILLS', 'FOOD CITY', 'FOODCITY']),
  Shop(
      key: 'arpico',
      name: 'Arpico',
      group: ShopGroup.groceries,
      category: 'Food',
      color: 0xFF1D4F9C,
      keywords: ['ARPICO']),
  Shop(
      key: 'glomark',
      name: 'Glomark',
      group: ShopGroup.groceries,
      category: 'Food',
      color: 0xFF0B7A3E,
      keywords: ['GLOMARK']),
  Shop(
      key: 'spar',
      name: 'SPAR',
      group: ShopGroup.groceries,
      category: 'Food',
      color: 0xFFE30613,
      keywords: ['SPAR']),
  Shop(
      key: 'laugfs',
      name: 'LAUGFS Super',
      group: ShopGroup.groceries,
      category: 'Food',
      color: 0xFF0055A5,
      keywords: ['LAUGFS SUPER', 'LAUGFS']),
  // Food & delivery
  Shop(
      key: 'uber_eats',
      name: 'Uber Eats',
      group: ShopGroup.food,
      category: 'Food',
      color: 0xFF06C167,
      keywords: ['UBER EATS', 'UBEREATS']),
  Shop(
      key: 'kfc',
      name: 'KFC',
      group: ShopGroup.food,
      category: 'Food',
      color: 0xFFE4002B,
      keywords: ['KFC']),
  Shop(
      key: 'pizza_hut',
      name: 'Pizza Hut',
      group: ShopGroup.food,
      category: 'Food',
      color: 0xFFEE3124,
      keywords: ['PIZZA HUT', 'PIZZAHUT']),
  Shop(
      key: 'dominos',
      name: "Domino's",
      group: ShopGroup.food,
      category: 'Food',
      color: 0xFF006491,
      keywords: ['DOMINOS', "DOMINO'S"]),
  Shop(
      key: 'mcdonalds',
      name: "McDonald's",
      group: ShopGroup.food,
      category: 'Food',
      color: 0xFFDA291C,
      keywords: ['MCDONALDS', "MCDONALD'S"]),
  // Transport & fuel
  Shop(
      key: 'pickme',
      name: 'PickMe',
      group: ShopGroup.transport,
      category: 'Transport',
      color: 0xFFFFC20E,
      keywords: ['PICKME']),
  Shop(
      key: 'uber',
      name: 'Uber',
      group: ShopGroup.transport,
      category: 'Transport',
      color: 0xFF000000,
      keywords: ['UBER']),
  Shop(
      key: 'ceypetco',
      name: 'Ceypetco',
      group: ShopGroup.transport,
      category: 'Transport',
      color: 0xFF00529B,
      keywords: ['CEYPETCO', 'CEYLON PETROLEUM']),
  Shop(
      key: 'lanka_ioc',
      name: 'Lanka IOC',
      group: ShopGroup.transport,
      category: 'Transport',
      color: 0xFFF37021,
      keywords: ['LANKA IOC', 'LIOC']),
  // Bills & phone
  Shop(
      key: 'dialog',
      name: 'Dialog',
      group: ShopGroup.bills,
      category: 'Bills',
      color: 0xFFE4002B,
      keywords: ['DIALOG']),
  Shop(
      key: 'slt_mobitel',
      name: 'SLT-Mobitel',
      group: ShopGroup.bills,
      category: 'Bills',
      color: 0xFF0072BC,
      keywords: ['SLT', 'MOBITEL', 'SLTMOBITEL']),
  Shop(
      key: 'hutch',
      name: 'Hutch',
      group: ShopGroup.bills,
      category: 'Bills',
      color: 0xFFF58220,
      keywords: ['HUTCH']),
  Shop(
      key: 'airtel',
      name: 'Airtel',
      group: ShopGroup.bills,
      category: 'Bills',
      color: 0xFFE40000,
      keywords: ['AIRTEL']),
  Shop(
      key: 'ceb',
      name: 'CEB',
      group: ShopGroup.bills,
      category: 'Bills',
      color: 0xFF7A1F2B,
      keywords: ['CEB', 'CEYLON ELECTRICITY']),
  Shop(
      key: 'leco',
      name: 'LECO',
      group: ShopGroup.bills,
      category: 'Bills',
      color: 0xFF00843D,
      keywords: ['LECO']),
  Shop(
      key: 'nwsdb',
      name: 'Water Board',
      group: ShopGroup.bills,
      category: 'Bills',
      color: 0xFF0077C8,
      keywords: ['NWSDB', 'WATER BOARD']),
  // Subscriptions
  Shop(
      key: 'netflix',
      name: 'Netflix',
      group: ShopGroup.subscriptions,
      category: 'Entertainment',
      color: 0xFFE50914,
      keywords: ['NETFLIX']),
  Shop(
      key: 'spotify',
      name: 'Spotify',
      group: ShopGroup.subscriptions,
      category: 'Entertainment',
      color: 0xFF1DB954,
      keywords: ['SPOTIFY']),
  Shop(
      key: 'youtube',
      name: 'YouTube Premium',
      group: ShopGroup.subscriptions,
      category: 'Entertainment',
      color: 0xFFFF0000,
      // Google bills it as "GOOGLE *YouTubePremium".
      keywords: ['YOUTUBE', 'YOUTUBE PREMIUM', 'YOUTUBE MUSIC']),
  Shop(
      key: 'google',
      name: 'Google',
      group: ShopGroup.subscriptions,
      category: 'Bills',
      color: 0xFF4285F4,
      keywords: ['GOOGLE', 'GOOGLE PLAY', 'GOOGLE ONE', 'GOOGLE CLOUD']),
  Shop(
      key: 'chatgpt',
      name: 'ChatGPT',
      group: ShopGroup.subscriptions,
      category: 'Bills',
      color: 0xFF000000,
      keywords: ['CHATGPT', 'OPEN AI']),
  Shop(
      key: 'claude',
      name: 'Claude',
      group: ShopGroup.subscriptions,
      category: 'Bills',
      color: 0xFFD97757,
      keywords: ['CLAUDE', 'ANTHROPIC']),
  // Online shopping
  Shop(
      key: 'daraz',
      name: 'Daraz',
      group: ShopGroup.shopping,
      category: 'Shopping',
      color: 0xFFF57224,
      keywords: ['DARAZ']),
  Shop(
      key: 'kapruka',
      name: 'Kapruka',
      group: ShopGroup.shopping,
      category: 'Shopping',
      color: 0xFF8A1538,
      keywords: ['KAPRUKA']),
  // Fashion
  Shop(
      key: 'cool_planet',
      name: 'Cool Planet',
      group: ShopGroup.fashion,
      category: 'Shopping',
      color: 0xFF1E88E5,
      keywords: ['COOL PLANET', 'COOLPLANET']),
  Shop(
      key: 'carnage',
      name: 'Carnage',
      group: ShopGroup.fashion,
      category: 'Shopping',
      color: 0xFF1A1A1A,
      keywords: ['CARNAGE']),
  Shop(
      key: 'odel',
      name: 'Odel',
      group: ShopGroup.fashion,
      category: 'Shopping',
      color: 0xFF231F20,
      keywords: ['ODEL']),
  Shop(
      key: 'fashion_bug',
      name: 'Fashion Bug',
      group: ShopGroup.fashion,
      category: 'Shopping',
      color: 0xFFE91E63,
      keywords: ['FASHION BUG', 'FASHIONBUG']),
  Shop(
      key: 'nolimit',
      name: 'NOLIMIT',
      group: ShopGroup.fashion,
      category: 'Shopping',
      color: 0xFF000000,
      keywords: ['NOLIMIT']),
  // Electronics
  Shop(
      key: 'abans',
      name: 'Abans',
      group: ShopGroup.electronics,
      category: 'Shopping',
      color: 0xFFED1C24,
      keywords: ['ABANS']),
  Shop(
      key: 'singer',
      name: 'Singer',
      group: ShopGroup.electronics,
      category: 'Shopping',
      color: 0xFFD71920,
      keywords: ['SINGER']),
  Shop(
      key: 'softlogic',
      name: 'Softlogic',
      group: ShopGroup.electronics,
      category: 'Shopping',
      color: 0xFF0054A6,
      keywords: ['SOFTLOGIC']),
];

final Map<String, Shop> _byKey = {for (final s in kShops) s.key: s};

/// The shop stored under [key]; null for anything else, so an unknown value
/// from an old or tampered backup reads as no shop.
Shop? shopByKey(Object? key) => key is String ? _byKey[key] : null;

/// Shops in [ShopGroup] order, each group in list order.
Map<ShopGroup, List<Shop>> shopsByGroup() => {
      for (final g in ShopGroup.values)
        g: [
          for (final s in kShops)
            if (s.group == g) s
        ],
    };

/// Each keyword as a whole-word pattern; a space in a keyword may be missing
/// in the text ("UBEREATS"). Longest keywords first, so "UBER EATS" beats
/// "UBER".
final List<(RegExp, Shop)> _patterns = () {
  final all = [
    for (final s in kShops)
      for (final k in s.keywords) (k, s)
  ]..sort((a, b) => b.$1.length.compareTo(a.$1.length));
  return [
    for (final (k, s) in all)
      (
        RegExp(
            '(?<![A-Z0-9])${k.split(' ').map(RegExp.escape).join(r'\s*')}'
            '(?![A-Z0-9])',
            caseSensitive: false),
        s,
      ),
  ];
}();

/// Input longer than this is refused before any pattern runs: titles are
/// capped at 60 and SMS bodies at 1000, so anything bigger is not ours.
const int _kMaxText = 1000;

/// The shop named in [text] (a typed title or a bank alert's merchant), or
/// null.
Shop? shopForText(String text) {
  if (text.isEmpty || text.length > _kMaxText) return null;
  for (final (re, shop) in _patterns) {
    if (re.hasMatch(text)) return shop;
  }
  return null;
}

/// Titles already looked up; a list repaints often and repeats titles.
final Map<String, Shop?> _titleCache = {};

/// [shopForText] for a row title, remembered. Bounded: past 500 titles the
/// cache starts over rather than growing with the history.
Shop? shopForTitle(String title) {
  if (_titleCache.containsKey(title)) return _titleCache[title];
  if (_titleCache.length >= 500) _titleCache.clear();
  return _titleCache[title] = shopForText(title);
}

/// The shop whose name is the whole [title] (any case), or null. Unlike
/// [shopForText], "Lunch at KFC" names no shop: the add sheet only treats a
/// title as a picked shop when it is nothing but the name.
Shop? shopNamed(String title) {
  final t = title.trim().toLowerCase();
  for (final s in kShops) {
    if (s.name.toLowerCase() == t) return s;
  }
  return null;
}

/// The "All shops" search: [query] in the name or any keyword, any case.
bool shopMatchesQuery(Shop shop, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return shop.name.toLowerCase().contains(q) ||
      shop.keywords.any((k) => k.toLowerCase().contains(q));
}
