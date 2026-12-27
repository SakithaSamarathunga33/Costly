import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Rows straight on the page with a hairline between them, no card: how every
/// page shows a list.
class OpenList extends StatelessWidget {
  const OpenList({super.key, required this.children, this.indent = 0});

  final List<Widget> children;

  /// Where the hairlines start, usually under the text rather than the icon.
  final double indent;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, row) in children.indexed) ...[
            if (i > 0)
              Divider(
                  height: 1,
                  thickness: 1,
                  indent: indent,
                  color: context.colors.border),
            row,
          ],
        ],
      );
}
