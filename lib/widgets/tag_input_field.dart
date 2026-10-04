import 'feedback/tappable.dart';
import '../theme/app_spacing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Design tag field: one bordered box holding removable #chips and an inline input.
/// Matches the tag limits in `firestore.rules`.
const kMaxTags = 20;
const kMaxTagLength = 30;

class TagInputField extends StatefulWidget {
  final List<String> tags;
  final ValueChanged<List<String>> onChanged;

  const TagInputField({super.key, required this.tags, required this.onChanged});

  @override
  State<TagInputField> createState() => _TagInputFieldState();
}

class _TagInputFieldState extends State<TagInputField> {
  final _ctrl = TextEditingController();

  void _add(String raw) {
    final tag = raw.replaceAll(',', '').trim().toLowerCase();
    _ctrl.clear();
    if (tag.isEmpty ||
        widget.tags.contains(tag) ||
        widget.tags.length >= kMaxTags) {
      return;
    }
    widget.onChanged([...widget.tags, tag]);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Wrap(
        spacing: 7,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final tag in widget.tags)
            Tappable(
              label: 'Remove tag #$tag',
              minSize: 32,
              radius: AppRadius.full,
              onTap: () =>
                  widget.onChanged(widget.tags.where((t) => t != tag).toList()),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '#$tag',
                      style: AppTypography.labelMedium.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.lavender),
                    ),
                    const SizedBox(width: 5),
                    Icon(Symbols.close_rounded,
                        size: 15, color: colors.lavender),
                  ],
                ),
              ),
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 110, maxWidth: 220),
            child: IntrinsicWidth(
              child: TextField(
                controller: _ctrl,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(kMaxTagLength),
                ],
                textInputAction: TextInputAction.done,
                style: AppTypography.bodyLarge
                    .copyWith(fontSize: 13, color: colors.textPrimary),
                onChanged: (v) {
                  if (v.endsWith(',')) _add(v);
                },
                onSubmitted: _add,
                decoration: InputDecoration(
                  hintText: 'Add a tag…',
                  hintStyle: AppTypography.bodyLarge
                      .copyWith(fontSize: 13, color: colors.textSecondary),
                  isDense: true,
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
