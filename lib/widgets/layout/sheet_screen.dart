import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../feedback/tappable.dart';

/// A route that presents itself as the design's modal sheet: the screen behind
/// blurs 10px and dims, and the content rises on a r32 card with a drag handle,
/// a round close button, a left-aligned title with an optional subtitle and an
/// optional trailing action.
///
/// Used by add / edit transaction, which are routes rather than sheets so the
/// keyboard, back gesture and deep links all behave normally.
/// Widest the add / edit sheet gets on tablet, desktop and web.
const double kSheetMaxWidth = 640;

class SheetScreen extends StatelessWidget {
  const SheetScreen({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.action,
    this.topInset = 62,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
  });

  final String title;
  final Widget child;

  /// Muted line under the title.
  final String? subtitle;

  /// Trailing button in the header row (e.g. delete on edit).
  final Widget? action;
  final double topInset;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.maybePop(context),
      },
      child: Focus(
        autofocus: true,
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          label: title,
          explicitChildNodes: true,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            resizeToAvoidBottomInset: true,
            body: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.maybePop(context),
                    child: BackdropFilter(
                      // Re-runs every frame while the screen behind animates; 6 reads
                      // the same under the 60% scrim at a fraction of 10's cost.
                      filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                      child: ColoredBox(
                        color: colors.background.withValues(alpha: 0.6),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  // Tall phones show more of the sky behind.
                  top: topInset +
                      math.max(
                          0, (MediaQuery.sizeOf(context).height - 780) * 0.45),
                  bottom: 0,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxWidth: kSheetMaxWidth),
                      child: Container(
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(AppRadius.sheet)),
                          border: Border(
                              top: BorderSide(color: colors.glassStroke)),
                          boxShadow: AppShadows.elevated(colors),
                        ),
                        // Material inside the decoration so ink and list fills have a
                        // nearer Material ancestor than the coloured box.
                        child: Material(
                          color: Colors.transparent,
                          child: SafeArea(
                            top: false,
                            child: Column(
                              children: [
                                const SizedBox(height: 10),
                                Container(
                                  width: 38,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: colors.border,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                      AppSpacing.gutter,
                                      14,
                                      AppSpacing.gutter,
                                      4),
                                  child: Row(
                                    children: [
                                      _CloseButton(
                                          onTap: () =>
                                              Navigator.maybePop(context)),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTypography.titleLarge
                                                  .copyWith(
                                                      fontSize: 20,
                                                      color:
                                                          colors.textPrimary),
                                            ),
                                            if (subtitle != null)
                                              Text(
                                                subtitle!,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTypography.bodySmall
                                                    .copyWith(
                                                        color: colors
                                                            .textSecondary),
                                              ),
                                          ],
                                        ),
                                      ),
                                      if (action != null) ...[
                                        const SizedBox(width: 8),
                                        action!,
                                      ],
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child:
                                      Padding(padding: padding, child: child),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tappable(
      label: 'Close',
      onTap: onTap,
      radius: 24,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.isDark ? colors.surfaceVariant : colors.surface,
          border: Border.all(color: colors.border),
          boxShadow: AppShadows.card(colors),
        ),
        child: Icon(Symbols.close_rounded, size: 20, color: colors.textPrimary),
      ),
    );
  }
}
