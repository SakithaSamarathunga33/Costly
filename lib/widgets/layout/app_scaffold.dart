import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../app_animations.dart';
import 'aurora_backdrop.dart';

/// Widest the page content gets before it centres (tablet, desktop, web).
const double kContentMaxWidth = 720;

class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.body,
    this.topBar,
    this.bottomNav,
    this.padHorizontal = true,
    this.aurora,
    this.sky,
  });

  /// The Aurora header (usually an `AuroraPageHeader`). When set it replaces
  /// [topBar]: it sits in an `AuroraHero` that runs up under the status bar,
  /// and [body] scrolls on the sheet below it.
  final Widget? aurora;

  /// What the header's sky holds (see `AuroraHero.sky`).
  final Widget? sky;

  final Widget body;
  final PreferredSizeWidget? topBar;
  final Widget? bottomNav;
  final bool padHorizontal;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final side = width >= 600 ? 32.0 : 20.0;
    final content = ScreenEntrance(
      beginOffset: const Offset(0, 0.05),
      duration: const Duration(milliseconds: 420),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
          child: padHorizontal
              ? Padding(
                  padding: EdgeInsets.symmetric(horizontal: side), child: body)
              : body,
        ),
      ),
    );
    if (aurora case final header?) {
      // With the keyboard up the hero would leave a sliver for the fields
      // being edited, so it steps aside (system back still works).
      final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
      return Scaffold(
        backgroundColor: context.colors.background,
        body: typing
            ? SafeArea(child: content)
            : LayoutBuilder(
                builder: (context, box) => Column(
                  children: [
                    // On a short screen or at 2x text the header scrolls in its
                    // own half rather than push the page away.
                    ConstrainedBox(
                      constraints:
                          BoxConstraints(maxHeight: box.maxHeight * 0.55),
                      child: SingleChildScrollView(
                        primary: false,
                        child: AuroraHero(sky: sky, child: header),
                      ),
                    ),
                    Expanded(
                      // The hero takes the top inset; only the bottom one is
                      // left.
                      child: SafeArea(top: false, child: content),
                    ),
                  ],
                ),
              ),
        bottomNavigationBar: bottomNav,
      );
    }
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: topBar,
      // Content settles in just behind the route transition, so a pushed screen
      // reads as its own thing arriving rather than a static page swap.
      body: SafeArea(
        child: ScreenEntrance(
          beginOffset: const Offset(0, 0.05),
          duration: const Duration(milliseconds: 420),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
              child: padHorizontal
                  ? Padding(
                      padding: EdgeInsets.symmetric(horizontal: side),
                      child: body)
                  : body,
            ),
          ),
        ),
      ),
      bottomNavigationBar: bottomNav,
    );
  }
}
