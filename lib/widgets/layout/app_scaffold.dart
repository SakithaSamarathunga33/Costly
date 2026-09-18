import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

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
      body: SafeArea(
        child: padHorizontal ? Padding(padding: EdgeInsets.symmetric(horizontal: side), child: body) : body,
      ),
      bottomNavigationBar: bottomNav,
    );
  }
}
