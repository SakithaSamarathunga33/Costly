import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/constants.dart';
import 'package:expense_tracker/widgets/money/category_icon.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  testWidgets('renders the given icon', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body:
            CategoryIcon(icon: Symbols.fastfood_rounded, color: Colors.orange),
      ),
    ));
    expect(find.byIcon(Symbols.fastfood_rounded), findsOneWidget);
  });

  testWidgets('a pool icon with bundled art shows the art, not the glyph',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: CategoryIcon(icon: Symbols.coffee_rounded, color: Colors.orange),
      ),
    ));
    expect(find.byIcon(Symbols.coffee_rounded), findsNothing);
    final image = tester.widget<Image>(find.byType(Image));
    expect(
        (image.image as ResizeImage).imageProvider,
        isA<AssetImage>()
            .having((a) => a.assetName, 'asset', 'assets/icons/coffee.webp'));
  });

  test('a glyph shared by two pool keys keeps the first key\'s art', () {
    // Material Symbols draws local_grocery_store with the shopping_cart glyph.
    expect(kIconArt[Symbols.shopping_cart_rounded],
        'assets/icons/shopping_cart.webp');
  });
}
