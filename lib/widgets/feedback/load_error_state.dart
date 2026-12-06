import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'app_button.dart';

/// What a screen shows when its data could not be read: a message and a Retry
/// button, in place of the empty state (an empty list would say "nothing
/// here" when the truth is "we could not look").
class LoadErrorState extends StatelessWidget {
  const LoadErrorState({
    super.key,
    required this.title,
    required this.onRetry,
    this.message,
  });

  final String title;
  final String? message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Symbols.error_rounded, size: 40, color: colors.danger),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            liveRegion: true,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style:
                  AppTypography.titleMedium.copyWith(color: colors.textPrimary),
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: AppTypography.bodyMedium
                  .copyWith(color: colors.textPrimary.withValues(alpha: 0.75)),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          AppButton(
            label: 'Retry',
            size: AppButtonSize.medium,
            expand: false,
            icon: Symbols.refresh_rounded,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}
