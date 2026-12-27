import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// The sky behind a page's header: Home's night (dark) or early morning
/// (light) without the moon, pinned to the top. A still image on purpose. It
/// keeps its left side calm, where the text sits, so that text holds AA.
/// (Named for the Aurora artwork it replaced.)
class AuroraBackdrop extends StatelessWidget {
  const AuroraBackdrop({super.key});

  static const dark = 'assets/images/home/moon_page_dark.webp';
  static const light = 'assets/images/home/moon_page_light.webp';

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

/// The top of a page (Activity, every `AuroraPageHeader`): [AuroraBackdrop]
/// behind [child], run up under the status bar and melting into the page, with
/// no edge or sheet. [sky] is what this page puts in its sky, behind the text:
/// a moon, a ring, an orbit.
class AuroraHero extends StatelessWidget {
  const AuroraHero({super.key, required this.child, this.sky});

  final Widget child;
  final Widget? sky;

  @override
  Widget build(BuildContext context) {
    final page = context.colors.background;
    return Stack(
      children: [
        // A pixel short of the fade over it, or a fractional edge leaves a
        // hairline of sky on the page.
        const Positioned.fill(bottom: 1, child: AuroraBackdrop()),
        // Calms the clouds where the text runs over them: 75% ink holds
        // 4.5:1 across the first three quarters of the width.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    for (final a in [0.45, 0.4, 0.0]) page.withValues(alpha: a),
                  ],
                  stops: const [0, 0.76, 1],
                ),
              ),
            ),
          ),
        ),
        if (sky != null)
          Positioned.fill(
            child: ClipRect(
                child: IgnorePointer(child: ExcludeSemantics(child: sky))),
          ),
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [page.withValues(alpha: 0), page],
                  stops: const [0.5, 1],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 6, bottom: 14),
          child: child,
        ),
      ],
    );
  }
}
