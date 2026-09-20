import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../brand_mark.dart';

/// Gradient brand header used by the auth screens (design "Login" top block).
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key, this.height = 300});

  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      height: height,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(gradient: colors.gradient),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: -50,
            bottom: -70,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.08)),
            ),
          ),
          SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const BrandMark(size: 92),
                const SizedBox(height: 12),
                Text('Costly',
                    style: AppTypography.displayMoney.copyWith(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.8, color: Colors.white)),
                const SizedBox(height: 12),
                Text('Know where your money goes.',
                    style: AppTypography.labelMedium.copyWith(fontWeight: FontWeight.w500, color: Colors.white.withValues(alpha: 0.85))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
