import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../glass_bottom_nav.dart';

/// Shimmer skeleton block: a LinearGradient sweep animates left→right.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    required this.width,
    required this.height,
    this.radius = AppRadius.sm,
    this.delay = Duration.zero,
  });

  final double width;
  final double height;
  final double radius;
  final Duration delay;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced motion: keep the static block, skip the endless shimmer.
    if (_started || MediaQuery.disableAnimationsOf(context)) return;
    _started = true;
    Future.delayed(widget.delay, () {
      if (mounted) _controller.repeat();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(-1.6 + t * 3.2, 0),
              end: Alignment(-0.6 + t * 3.2, 0),
              colors: [
                colors.shimmerBase,
                colors.shimmerHighlight,
                colors.shimmerBase,
              ],
            ),
          ),
        );
      },
    );
  }
}

class SkeletonListTile extends StatelessWidget {
  const SkeletonListTile({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          SkeletonBox(width: 44, height: 44, radius: 14),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 120, height: 12, radius: 6),
                SizedBox(height: 6),
                SkeletonBox(
                    width: 96,
                    height: 9,
                    radius: 5,
                    delay: Duration(milliseconds: 80)),
              ],
            ),
          ),
          SkeletonBox(
              width: 64,
              height: 13,
              radius: 6,
              delay: Duration(milliseconds: 140)),
        ],
      ),
    );
  }
}

/// Home placeholder shown while the first fetch is in flight.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth - 40;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, kGlassNavClearance),
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonBox(width: 88, height: 11, radius: 6),
                          SizedBox(height: 7),
                          SkeletonBox(
                              width: 132,
                              height: 17,
                              radius: 7,
                              delay: Duration(milliseconds: 100)),
                        ],
                      ),
                    ),
                    SkeletonBox(
                        width: 44,
                        height: 44,
                        radius: 999,
                        delay: Duration(milliseconds: 200)),
                    SizedBox(width: 10),
                    SkeletonBox(
                        width: 44,
                        height: 44,
                        radius: 999,
                        delay: Duration(milliseconds: 300)),
                  ],
                ),
                const SizedBox(height: 18),
                SkeletonBox(width: w, height: 250, radius: AppRadius.xl),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                        child: SkeletonBox(
                            width: w,
                            height: 118,
                            radius: AppRadius.lg,
                            delay: const Duration(milliseconds: 100))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: SkeletonBox(
                            width: w,
                            height: 118,
                            radius: AppRadius.lg,
                            delay: const Duration(milliseconds: 160))),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < 4; i++)
                      SkeletonBox(
                          width: 60,
                          height: 60,
                          radius: 20,
                          delay: Duration(milliseconds: 90 * i)),
                  ],
                ),
                const SizedBox(height: 22),
                const SkeletonBox(width: 130, height: 10, radius: 5),
                const SizedBox(height: 8),
                for (var i = 0; i < 4; i++) const SkeletonListTile(),
              ],
            ),
          ),
        );
      },
    );
  }
}
