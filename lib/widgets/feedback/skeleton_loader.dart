import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../floating_nav_bar.dart';

/// Skeleton block: sunken colour pulsing 0.45 → 1 opacity (design `c-skel`).
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({super.key, required this.width, required this.height, this.radius = AppRadius.sm, this.delay = Duration.zero});

  final double width;
  final double height;
  final double radius;
  final Duration delay;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _controller.repeat(reverse: true);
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
      builder: (context, _) => Opacity(
        opacity: 0.45 + 0.55 * _controller.value,
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: colors.surfaceVariant,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        ),
      ),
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
          SkeletonBox(width: 40, height: 40, radius: 12),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 120, height: 12, radius: 6),
                SizedBox(height: 6),
                SkeletonBox(width: 96, height: 9, radius: 5),
              ],
            ),
          ),
          SkeletonBox(width: 64, height: 13, radius: 6),
        ],
      ),
    );
  }
}

/// Home placeholder shown while the first fetch is in flight (design "Home skeleton").
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth - 40;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, kFloatingNavBarClearance),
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
                          SkeletonBox(width: 132, height: 17, radius: 7, delay: Duration(milliseconds: 100)),
                        ],
                      ),
                    ),
                    SkeletonBox(width: 44, height: 44, radius: 999, delay: Duration(milliseconds: 200)),
                    SizedBox(width: 10),
                    SkeletonBox(width: 44, height: 44, radius: 999, delay: Duration(milliseconds: 300)),
                  ],
                ),
                const SizedBox(height: 18),
                SkeletonBox(width: w, height: 178, radius: 24),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    for (var i = 0; i < 4; i++)
                      Column(
                        children: [
                          SkeletonBox(width: 52, height: 52, radius: 18, delay: Duration(milliseconds: 90 * i)),
                          const SizedBox(height: 7),
                          SkeletonBox(width: 40, height: 9, radius: 5, delay: Duration(milliseconds: 90 * i)),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                SkeletonBox(width: w, height: 108, radius: 24, delay: const Duration(milliseconds: 200)),
                const SizedBox(height: 18),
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
