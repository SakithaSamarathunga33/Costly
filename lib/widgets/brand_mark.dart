import 'package:flutter/material.dart';

/// App logo emblem (coins + arrow) cropped from `logo2.png`, which also has the
/// wordmark baked in below it. Rounded tile with a soft light rim so it reads on the purple gradient.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 84});

  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.33);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1.5),
      ),
      child: ClipRRect(
        borderRadius: radius,
        // ponytail: crop numbers tuned to logo2.png (677x558, emblem centred at ~50%/34%); retune if the asset changes.
        child: Transform.scale(
          scale: 2.05,
          alignment: const Alignment(0, -0.32),
          child: Image.asset('assets/images/logo2.png', width: size, height: size, fit: BoxFit.cover),
        ),
      ),
    );
  }
}
