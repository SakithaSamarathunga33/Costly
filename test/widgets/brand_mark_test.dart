import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/brand_mark.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final entry
      in {'light': AppTheme.light, 'dark': AppTheme.dark}.entries) {
    testWidgets('BrandMark shows the app icon (${entry.key})', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: entry.value,
        home: const Center(child: BrandMark(size: 64, glow: true)),
      ));
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.width, 64);
      expect(image.height, 64);
      expect(image.semanticLabel, 'Costly');
      final provider = image.image;
      expect(provider, isA<ResizeImage>());
      expect(((provider as ResizeImage).imageProvider as AssetImage).assetName,
          'assets/images/app_icon.png');
    });
  }
}
