import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/download_progress_dialog.dart';

Widget _host(ValueNotifier<DownloadProgressState> n, {VoidCallback? onCancel}) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: DownloadProgressDialog(progress: n, onCancel: onCancel ?? () {})),
    );

void main() {
  const mb = 1024 * 1024;
  const mbps = 1048576.0; // bytes per second, as a double

  testWidgets('shows bytes, total, percent, speed and time left, and a determinate bar', (tester) async {
    final n = ValueNotifier(const DownloadProgressState(10 * mb, 40 * mb, 2 * mbps));
    await tester.pumpWidget(_host(n));
    expect(find.text('10.0 MB of 40.0 MB'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    expect(find.text('2.0 MB/s · 15 s left'), findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, 0.25);
  });

  testWidgets('updates live when the notifier changes', (tester) async {
    final n = ValueNotifier(const DownloadProgressState(0, 40 * mb));
    await tester.pumpWidget(_host(n));
    expect(find.text('0%'), findsOneWidget);
    expect(find.text('Starting…'), findsOneWidget);
    n.value = const DownloadProgressState(30 * mb, 40 * mb, 3 * mbps);
    await tester.pump();
    expect(find.text('75%'), findsOneWidget);
    expect(find.text('30.0 MB of 40.0 MB'), findsOneWidget);
  });

  testWidgets('unknown total shows an indeterminate bar and no percent', (tester) async {
    final n = ValueNotifier(const DownloadProgressState(5 * mb, 0, mbps));
    await tester.pumpWidget(_host(n));
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, isNull);
    expect(find.textContaining('%'), findsNothing);
    expect(find.text('5.0 MB'), findsOneWidget);
  });

  testWidgets('Cancel calls back', (tester) async {
    var cancelled = false;
    await tester.pumpWidget(_host(ValueNotifier(const DownloadProgressState(1, 10)), onCancel: () => cancelled = true));
    await tester.tap(find.text('Cancel'));
    expect(cancelled, isTrue);
  });
}
