import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// Home's hero light: the aurora artwork behind the header and the balance,
/// one per theme (`assets/images/home/`; violet and indigo on Midnight, a
/// pearl lilac wash on light), pinned to the top and cropped to the hero. A
/// still image on purpose: Home is the screen left open longest, and a
/// drifting glow would repaint under the balance every frame. The artwork
/// keeps its left side and upper middle calm, where the text sits, so the
/// hero's text holds AA on it.
class AuroraBackdrop extends StatelessWidget {
  const AuroraBackdrop({super.key});

  static const dark = 'assets/images/home/aurora_dark.webp';
  static const light = 'assets/images/home/aurora_light.webp';

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // Decode at screen width, not the 1080px source; a size not known yet
    // (0 on a first frame) decodes at full size rather than asserting.
    final width = (MediaQuery.sizeOf(context).width *
            MediaQuery.devicePixelRatioOf(context))
        .round();
    return IgnorePointer(
      child: ColoredBox(
        // Shows while the image decodes, so the hero never flashes white.
        color: colors.background,
        child: Image.asset(
          colors.isDark ? dark : light,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          cacheWidth: width > 0 ? width : null,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          // Fades in once decoded instead of popping; a theme switch swaps
          // straight across (gaplessPlayback keeps the old frame meanwhile).
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
              wasSynchronouslyLoaded
                  ? child
                  : AnimatedOpacity(
                      opacity: frame == null ? 0 : 1,
                      duration: AppMotion.of(context, AppMotion.normal),
                      curve: AppMotion.standard,
                      child: child,
                    ),
        ),
      ),
    );
  }
}

/// The top of an Aurora screen (Home, Activity): [AuroraBackdrop] behind
/// [child], run up under the status bar, and the rounded top edge of the
/// page's sheet along the bottom, so whatever follows on the plain background
/// reads as the sheet rising over the foot of the glow.
class AuroraHero extends StatelessWidget {
  const AuroraHero({super.key, required this.child});

  final Widget child;

  /// Height of the sheet's rounded top (its corner radius).
  static const double sheetCap = AppRadius.xl;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const top = BorderRadius.vertical(top: Radius.circular(AppRadius.xl));
    return Stack(
      children: [
        const Positioned.fill(child: AuroraBackdrop()),
        Padding(
          padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 6, bottom: sheetCap + 2),
          child: child,
        ),
        // The outer box is the sheet's hairline edge.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.only(top: 1),
            decoration: BoxDecoration(color: colors.border, borderRadius: top),
            child: Container(
              height: sheetCap,
              decoration:
                  BoxDecoration(color: colors.background, borderRadius: top),
            ),
          ),
        ),
      ],
    );
  }
}
