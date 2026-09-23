import 'dart:convert';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_file/open_file.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/format_bytes.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/download_progress_dialog.dart';
import 'apk_downloader.dart';
import 'app_update_storage.dart';

/// Checks GitHub Releases for a newer APK and offers download + install (Android).
class AppUpdateService {
  AppUpdateService._();

  static String get _releasesPageUrl {
    final o = kGitHubRepoOwner.trim();
    final r = kGitHubRepoName.trim();
    if (o.isEmpty || r.isEmpty) return 'https://github.com';
    return 'https://github.com/$o/$r/releases';
  }

  // Whole list, not /releases/latest: "latest" is the newest *created* release, which is not
  // always the highest version (re-tags, workflow re-runs), and it hides releases we can install.
  static String get _apiLatestUrl {
    final o = kGitHubRepoOwner.trim();
    final r = kGitHubRepoName.trim();
    return 'https://api.github.com/repos/$o/$r/releases?per_page=30';
  }

  static bool get _repoConfigured =>
      kGitHubRepoOwner.trim().isNotEmpty && kGitHubRepoName.trim().isNotEmpty;

  @visibleForTesting

  /// Lenient version parse: "v2.7", "2.7.0", "v2.7.1-beta+5" -> Version. Missing parts are 0
  /// (CI builds tag v2.7 as 2.7.0), so a two-part tag must not be treated as "unparseable".
  static Version? parseVersion(String raw) {
    var t = raw.trim();
    if (t.startsWith('v') || t.startsWith('V')) t = t.substring(1);
    final cut = t.indexOf(RegExp(r'[+\-]'));
    if (cut >= 0) t = t.substring(0, cut);
    final parts = t.split('.').map(int.tryParse).toList();
    if (parts.isEmpty || parts.any((p) => p == null)) return null;
    int at(int i) => i < parts.length ? parts[i]! : 0;
    return Version(at(0), at(1), at(2));
  }

  /// True if the GitHub release tag is newer than the installed app (from [PackageInfo]).
  static bool _isNewerVersion(PackageInfo installed, String tagName) {
    final release = parseVersion(tagName);
    final current = parseVersion(installed.version);
    if (release == null || current == null) return false;
    return release > current;
  }

  /// Android: user must allow installing APKs for this app (Install unknown apps).
  static Future<bool> _ensureInstallPackagesPermission(
    BuildContext context,
  ) async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;

    Future<PermissionStatus> check() async {
      final s = await Permission.requestInstallPackages.status;
      if (s.isGranted) return s;
      return Permission.requestInstallPackages.request();
    }

    var status = await check();
    if (status.isGranted) return true;

    if (!context.mounted) return false;
    final openSettings = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Allow app updates'),
        content: const Text(
          'To install the downloaded update, Android needs permission to install '
          'apps from this source.\n\n'
          'Tap Open settings, then enable “Install unknown apps” or “Allow from this source” '
          'for Costly, and return here.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Open settings'),
          ),
        ],
      ),
    );

    if (openSettings == true) {
      await openAppSettings();
      if (!context.mounted) return false;
      final retry = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Continue update'),
          content: const Text(
            'After you enabled installs for Costly, tap Continue to open the installer.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Later'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
      if (retry != true) return false;
      status = await check();
      return status.isGranted;
    }
    return false;
  }

  /// Shows a non-dismissible dialog and returns an idempotent closer.
  static VoidCallback _openDialog(BuildContext context, WidgetBuilder builder) {
    var open = true;
    showDialog<void>(
        context: context, barrierDismissible: false, builder: builder);
    return () {
      if (open && context.mounted) {
        open = false;
        Navigator.of(context, rootNavigator: true).pop();
      }
    };
  }

  /// Streams the APK to a temp file behind a live progress dialog (bytes, percent,
  /// speed, time left, Cancel). Returns the file path, or null after showing a toast.
  static Future<String?> _downloadApk(
    BuildContext context, {
    required String url,
    required String fileName,
    int? size,
    String? sha256,
  }) async {
    final progress = ValueNotifier(DownloadProgressState(0, size ?? 0));
    final client = http.Client();
    var cancelled = false;
    final closeDialog = _openDialog(
      context,
      (_) => DownloadProgressDialog(
        progress: progress,
        onCancel: () {
          cancelled = true;
          client.close(); // aborts a stalled connection immediately
        },
      ),
    );
    final clock = Stopwatch()..start();
    var lastPushMs = -1000;
    ApkFile? file;
    try {
      final dir = await getTemporaryDirectory();
      file = await createApkFile(dir.path, fileName);
      await streamDownload(
        client: client,
        url: Uri.parse(url),
        expectedTotal: size,
        expectedSha256: sha256,
        isCancelled: () => cancelled,
        write: file.add,
        onProgress: (received, total) {
          final ms = clock.elapsedMilliseconds;
          // ~10 UI updates per second is plenty for a progress bar.
          if (received != total && ms - lastPushMs < 100) {
            return;
          }
          lastPushMs = ms;
          progress.value = DownloadProgressState(
              received, total, ms > 0 ? received * 1000 / ms : 0);
        },
      );
      await file.close();
      return file.path;
    } catch (e) {
      await file?.discard();
      if (context.mounted) {
        final stopped = cancelled || e is DownloadCancelled;
        showTopToast(
          context,
          stopped
              ? 'Download cancelled'
              : (e is DownloadFailed || e is IntegrityFailed
                  ? '$e'
                  : 'Download failed. Check your connection and try again.'),
          isError: !stopped,
        );
      }
      return null;
    } finally {
      closeDialog();
      client.close();
      progress.dispose();
    }
  }

  static Future<void> checkForUpdate(BuildContext context) async {
    if (!_repoConfigured) {
      showTopToast(
        context,
        'Set kGitHubRepoOwner in lib/utils/constants.dart to your GitHub username.',
        isError: true,
      );
      return;
    }

    if (kIsWeb) {
      final uri = Uri.parse(_releasesPageUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final uri = Uri.parse(_releasesPageUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (!context.mounted) return;
      showTopToast(
        context,
        'Open the releases page in the browser to download for iOS.',
      );
      return;
    }

    if (defaultTargetPlatform != TargetPlatform.android) {
      showTopToast(
        context,
        'In-app APK updates are only supported on Android.',
      );
      return;
    }

    if (!context.mounted) return;
    final closeChecking = _openDialog(
        context, (_) => const _BusyDialog(label: 'Checking for updates…'));

    try {
      final info = await PackageInfo.fromPlatform();
      final currentLabel =
          '${info.version}${info.buildNumber.isNotEmpty ? '+${info.buildNumber}' : ''}';

      final res = await http.get(
        Uri.parse(_apiLatestUrl),
        headers: const {'Accept': 'application/vnd.github+json'},
      );

      if (!context.mounted) return;
      closeChecking();

      if (res.statusCode == 404) {
        showTopToast(
          context,
          'No GitHub release yet. Push a tag (e.g. v1.0.0) to create one.',
          isError: true,
        );
        return;
      }
      if (res.statusCode != 200) {
        showTopToast(
          context,
          'Could not check updates (${res.statusCode}). Try again later.',
          isError: true,
        );
        return;
      }

      // Highest-version published release that ships an APK.
      Map<String, dynamic>? map;
      Version? best;
      for (final raw in jsonDecode(res.body) as List<dynamic>) {
        final r = raw as Map<String, dynamic>;
        if (r['draft'] == true || r['prerelease'] == true) continue;
        final v = parseVersion(r['tag_name'] as String? ?? '');
        if (v == null) continue;
        final hasApk = (r['assets'] as List<dynamic>? ?? []).any(
          (a) => ((a as Map<String, dynamic>)['name'] as String? ?? '')
              .toLowerCase()
              .endsWith('.apk'),
        );
        if (!hasApk) continue;
        if (best == null || v > best) {
          best = v;
          map = r;
        }
      }
      if (map == null) {
        showTopToast(
          context,
          'No GitHub release with an APK yet. Push a tag (e.g. v1.0.0) to create one.',
          isError: true,
        );
        return;
      }

      final tagName = map['tag_name'] as String? ?? '';
      final body = map['body'] as String? ?? '';
      final assets = map['assets'] as List<dynamic>? ?? [];

      if (!_isNewerVersion(info, tagName)) {
        showTopToast(
          context,
          'You’re on the latest version (v$currentLabel).',
        );
        return;
      }

      String? apkUrl;
      String? apkName;
      int? apkSize;
      String? apkDigest;
      for (final raw in assets) {
        final a = raw as Map<String, dynamic>;
        final name = a['name'] as String? ?? '';
        final url = a['browser_download_url'] as String?;
        if (url != null && name.toLowerCase().endsWith('.apk')) {
          apkUrl = url;
          apkName = name;
          apkSize = (a['size'] as num?)?.toInt();
          apkDigest = a['digest'] as String?;
          break;
        }
      }

      if (apkUrl == null || apkUrl.isEmpty) {
        showTopToast(
          context,
          'Release $tagName has no .apk file. Opening releases on GitHub.',
          isError: true,
        );
        final uri = Uri.parse(_releasesPageUrl);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
        return;
      }

      if (!context.mounted) return;
      final sizeLabel =
          apkSize != null && apkSize > 0 ? formatBytes(apkSize) : null;
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Update available'),
          content: SingleChildScrollView(
            child: Text(
              'Latest: $tagName\nInstalled: v$currentLabel\n'
              '${sizeLabel != null ? 'Download size: $sizeLabel\n' : ''}\n'
              '${body.length > 400 ? '${body.substring(0, 400)}…' : body}\n\n'
              'If Android says the package conflicts, do not uninstall and retry: '
              'the file was not signed by the same key as your installed app. '
              'Get Costly only from the official GitHub releases page.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Later'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(sizeLabel != null
                  ? 'Download ($sizeLabel)'
                  : 'Download & install'),
            ),
          ],
        ),
      );

      if (go != true || !context.mounted) return;

      final path = await _downloadApk(
        context,
        url: apkUrl,
        fileName: apkName ?? 'Costly-update.apk',
        size: apkSize,
        sha256: apkDigest,
      );
      if (path == null || !context.mounted) return;

      final allowed = await _ensureInstallPackagesPermission(context);
      if (!context.mounted) return;
      if (!allowed) {
        showTopToast(
          context,
          'Install permission is required to update. Enable it in Settings, then tap Check for updates again.',
          isError: true,
        );
        return;
      }

      final result = await OpenFile.open(path);
      if (!context.mounted) return;
      if (result.type != ResultType.done) {
        showTopToast(
          context,
          'Could not open the installer. Try Files → Downloads, or enable installs for Costly in Settings.',
          isError: true,
        );
      }
    } catch (e, st) {
      debugPrint('AppUpdateService: $e\n$st');
      closeChecking();
      if (context.mounted) {
        showTopToast(
          context,
          'Update check failed. Check your connection and try again.',
          isError: true,
        );
      }
    }
  }
}

/// Small themed "busy" dialog (spinner + label) for the update check.
class _BusyDialog extends StatelessWidget {
  const _BusyDialog({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return PopScope(
      canPop: false,
      child: Dialog(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                    strokeWidth: 3, color: colors.lavender),
              ),
              const SizedBox(width: AppSpacing.lg),
              Flexible(
                  child: Text(label,
                      style: AppTypography.labelLarge
                          .copyWith(color: colors.textPrimary))),
            ],
          ),
        ),
      ),
    );
  }
}
