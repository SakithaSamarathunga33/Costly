import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// The Costly app icon (`assets/images/app_icon.png`), which already carries
/// its own rounded tile and border.
///
/// [tile] false drops the shadow; [glow] adds the purple bloom (splash only).
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = 84,
    this.tile = true,
    this.glow = false,
  });

  static const asset = 'assets/images/app_icon.png';

  final double size;
  final bool tile;

  /// Purple bloom behind the icon, following its rounded shape.
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final image = Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      cacheWidth: (size * dpr).round(),
      semanticLabel: 'Costly',
    );
    if (!tile) return image;
    final colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.22),
        boxShadow: glow
            ? [
                BoxShadow(
                  color: colors.primary.withValues(alpha: 0.7),
                  blurRadius: 60,
                  spreadRadius: -20,
                  offset: const Offset(0, 30),
                ),
              ]
            : null,
      ),
      child: image,
    );
  }
}
