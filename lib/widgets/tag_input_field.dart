import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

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
    if (tag.isEmpty || widget.tags.contains(tag)) return;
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _ctrl,
                textInputAction: TextInputAction.done,
                style: AppTypography.bodyLarge.copyWith(color: colors.textPrimary),
                onChanged: (v) {
                  if (v.endsWith(',')) _add(v);
                },
                onSubmitted: _add,
                decoration: InputDecoration(
                  hintText: 'Add tag (e.g. groceries)',
                  hintStyle: AppTypography.bodyLarge.copyWith(color: colors.textDisabled),
                  filled: true,
                  fillColor: colors.surfaceVariant,
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Add tag',
              icon: Icon(Icons.add_circle_rounded, color: colors.primary),
              onPressed: () => _add(_ctrl.text),
            ),
          ],
        ),
        if (widget.tags.isNotEmpty)
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final tag in widget.tags)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => widget.onChanged(widget.tags.where((t) => t != tag).toList()),
                  child: SizedBox(
                    height: 48,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('#$tag', style: AppTypography.labelMedium.copyWith(color: colors.primary)),
                            const SizedBox(width: AppSpacing.xs),
                            Icon(Icons.close, size: 14, color: colors.primary),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
