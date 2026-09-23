import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/format_bytes.dart';

/// Snapshot of a running download. [total] is 0 when the size is unknown.
class DownloadProgressState {
  const DownloadProgressState(this.received, this.total,
      [this.bytesPerSecond = 0]);

  final int received;
  final int total;
  final double bytesPerSecond;

  bool get determinate => total > 0;
  double get fraction => determinate ? (received / total).clamp(0.0, 1.0) : 0;
  int get percent => (fraction * 100).floor();

  /// Whole seconds left, or null while the speed is unknown.
  int? get secondsLeft {
    if (!determinate || bytesPerSecond <= 0) return null;
    return ((total - received) / bytesPerSecond).ceil();
  }
}

/// Live download dialog: determinate bar, "23.4 MB of 63.5 MB", percent, speed
/// and time left, plus Cancel. Rebuilds from [progress] only.
class DownloadProgressDialog extends StatelessWidget {
  const DownloadProgressDialog({
    super.key,
    required this.progress,
    required this.onCancel,
    this.title = 'Downloading update',
  });

  final ValueListenable<DownloadProgressState> progress;
  final VoidCallback onCancel;
  final String title;

  static String _eta(int seconds) =>
      seconds >= 60 ? '${(seconds / 60).ceil()} min left' : '$seconds s left';

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return PopScope(
      canPop: false,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          side: BorderSide(color: colors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: ValueListenableBuilder<DownloadProgressState>(
            valueListenable: progress,
            builder: (context, s, _) {
              final label = s.determinate
                  ? '${formatBytes(s.received)} of ${formatBytes(s.total)}'
                  : formatBytes(s.received);
              final eta = s.secondsLeft;
              final detail = [
                if (s.bytesPerSecond > 0)
                  '${formatBytes(s.bytesPerSecond.round())}/s',
                if (eta != null) _eta(eta),
              ].join(' · ');
              final info = Semantics(
                container: true,
                liveRegion: true,
                label: s.determinate
                    ? '$title, ${s.percent} percent, $label'
                    : '$title, $label',
                excludeSemantics: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: AppTypography.titleMedium
                            .copyWith(color: colors.textPrimary)),
                    const SizedBox(height: AppSpacing.lg),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      child: LinearProgressIndicator(
                        value: s.determinate ? s.fraction : null,
                        minHeight: 10,
                        backgroundColor: colors.surfaceVariant,
                        valueColor: AlwaysStoppedAnimation(colors.primary),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            label,
                            style: AppTypography.labelMedium.copyWith(
                              color: colors.textPrimary,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ),
                        if (s.determinate)
                          Text(
                            '${s.percent}%',
                            style: AppTypography.labelLarge.copyWith(
                              color: colors.lavender,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail.isEmpty ? 'Starting…' : detail,
                      style: AppTypography.bodySmall
                          .copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              );
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  info,
                  const SizedBox(height: AppSpacing.md),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                        onPressed: onCancel, child: const Text('Cancel')),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
