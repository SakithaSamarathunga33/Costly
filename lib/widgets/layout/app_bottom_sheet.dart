import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

const _minHeightToPinAction = 300.0;

/// Modal sheet from the design: the page behind blurs 10px and dims, the sheet
/// rises on r32 top corners with a 38×5 handle and a hairline top edge.
///
/// The blur lives inside the route (as a tappable scrim above the page) rather
/// than in the barrier, so the sheet keeps `showModalBottomSheet`'s drag,
/// scroll control and safe-area handling.
Future<T?> showAppBottomSheet<T>(
  BuildContext context, {
  String? title,
  String? subtitle,
  required Widget child,
  Widget? action,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.transparent,
    elevation: 0,
    builder: (ctx) {
      final colors = ctx.colors;
      // Full height: the blurred scrim above the card is part of the sheet, so
      // the column takes all the space the route offers. The card is clamped to
      // that height explicitly — a non-flexible child sitting next to an
      // Expanded is laid out with an unbounded main axis, which would let a
      // long sheet grow past the screen instead of scrolling inside itself.
      return LayoutBuilder(
        builder: (ctx, constraints) {
          // Too little height left (landscape with the keyboard up) for a
          // pinned action and the content both: it scrolls with it instead.
          final pinAction =
              constraints.maxHeight - MediaQuery.viewInsetsOf(ctx).bottom >=
                  _minHeightToPinAction;
          return Column(
            mainAxisSize: MainAxisSize.max,
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(ctx).maybePop(),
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
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: constraints.maxHeight),
                child: AppSheetSurface(
                  title: title,
                  subtitle: subtitle,
                  action: pinAction ? action : null,
                  // Always a Column, so the content keeps its state when the
                  // action moves in or out.
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      child,
                      if (action != null && !pinAction) ...[
                        const SizedBox(height: AppSpacing.lg),
                        action,
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

/// The sheet card itself — reused by the confirm sheet and by screens that are
/// styled as sheets (add / edit transaction).
class AppSheetSurface extends StatelessWidget {
  const AppSheetSurface({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.action,
    this.padding =
        const EdgeInsets.fromLTRB(AppSpacing.gutter, 0, AppSpacing.gutter, 0),
    this.centerTitle = false,
  });

  final Widget child;
  final String? title;
  final String? subtitle;
  final Widget? action;
  final EdgeInsetsGeometry padding;
  final bool centerTitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        border: Border(top: BorderSide(color: colors.glassStroke)),
        boxShadow: AppShadows.elevated(colors),
      ),
      // The Material sits inside the decoration so ink and ListTile fills have
      // a nearer Material ancestor than the coloured box.
      child: Material(
        color: Colors.transparent,
        child: Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 38,
                  height: 5,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              if (title != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.gutter, 18, AppSpacing.gutter, 4),
                  child: Column(
                    crossAxisAlignment: centerTitle
                        ? CrossAxisAlignment.center
                        : CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          title!,
                          textAlign: centerTitle ? TextAlign.center : null,
                          style: AppTypography.titleLarge
                              .copyWith(color: colors.textPrimary),
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle!,
                          textAlign: centerTitle ? TextAlign.center : null,
                          style: AppTypography.bodyLarge.copyWith(
                              fontWeight: FontWeight.w400,
                              color: colors.textSecondary),
                        ),
                      ],
                    ],
                  ),
                ),
              Flexible(
                child: SingleChildScrollView(
                  padding: padding,
                  child: Padding(
                    padding: EdgeInsets.only(top: title == null ? 16 : 12),
                    child: child,
                  ),
                ),
              ),
              if (action != null)
                Padding(
                  // Clears a three-button navigation bar (48dp) too.
                  padding: EdgeInsets.fromLTRB(
                      AppSpacing.gutter,
                      AppSpacing.lg,
                      AppSpacing.gutter,
                      math.max(34, MediaQuery.paddingOf(context).bottom + 10)),
                  child: action!,
                )
              else
                const SizedBox(height: 34),
            ],
          ),
        ),
      ),
    );
  }
}
