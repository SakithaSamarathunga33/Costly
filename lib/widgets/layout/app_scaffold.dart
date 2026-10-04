import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../app_animations.dart';

/// Widest the page content gets before it centres (tablet, desktop, web).
const double kContentMaxWidth = 720;

class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.body,
    this.topBar,
    this.bottomNav,
    this.padHorizontal = true,
  });

  final Widget body;
  final PreferredSizeWidget? topBar;
  final Widget? bottomNav;
  final bool padHorizontal;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final side = width >= 600 ? 32.0 : 20.0;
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
