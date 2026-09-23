import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// Search field from the design: 50px r16 box on the secondary surface. Focus
/// swaps the border for the ring colour and adds the 4px purple glow, and the
/// clear button is a small filled circle rather than a bare icon.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.controller,
    this.hint = 'Search',
    this.onChanged,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final bool autofocus;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final focused = _focus.hasFocus;
    return AnimatedContainer(
      duration: AppMotion.of(context, AppMotion.normal),
      curve: AppMotion.standard,
      height: 50,
      padding: const EdgeInsets.only(left: 14, right: 8),
      decoration: BoxDecoration(
        color: focused
            ? Color.lerp(colors.surfaceVariant, colors.surface, 0.35)
            : colors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppRadius.button),
        border: Border.all(color: focused ? colors.ring : colors.border),
        boxShadow: focused
            ? [
                BoxShadow(
                  color: colors.primary.withValues(alpha: 0.26),
                  blurRadius: 0,
                  spreadRadius: 4,
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Icon(Symbols.search_rounded,
              color: focused ? colors.lavender : colors.textSecondary,
              size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              autofocus: widget.autofocus,
              onChanged: widget.onChanged,
              cursorColor: colors.lavender,
              style: AppTypography.bodyLarge
                  .copyWith(fontWeight: FontWeight.w400, color: colors.textPrimary),
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: AppTypography.bodyLarge.copyWith(
                    fontWeight: FontWeight.w400, color: colors.textSecondary),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isCollapsed: true,
              ),
            ),
          ),
          ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) => widget.controller.text.isEmpty
                ? const SizedBox(width: 8)
                : Semantics(
                    button: true,
                    label: 'Clear search',
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        widget.controller.clear();
                        widget.onChanged?.call('');
                      },
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colors.border,
                            ),
                            child: Icon(Symbols.close_rounded,
                                size: 14, color: colors.textSecondary),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
