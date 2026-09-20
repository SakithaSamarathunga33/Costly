import 'package:flutter/material.dart';

/// App icon displayed on the splash screen and auth screens.
/// Uses the `newicon.png` asset which is a pre-composed square icon with
/// rounded corners baked in. A subtle white rim is added so it reads clearly
/// on the purple gradient backgrounds.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 84});

  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.22);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: Colors.white.withValues(alpha: 0.30), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: size * 0.18,
            offset: Offset(0, size * 0.06),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          'assets/images/newicon.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}
