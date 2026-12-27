import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../providers/profile_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';
import '../services/app_lock_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/statement_pdf.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/inputs/country_list.dart';
import '../widgets/inputs/currency_list.dart';
import '../providers/sms_inbox_provider.dart';
import '../utils/countries.dart';
import '../widgets/layout/app_bottom_sheet.dart';

// The sheets and flows the Profile screen opens. Pure moves out of
// profile.dart to keep that file under the size ceiling.

void showProfilePhotoOptions(BuildContext context) {
  final authProvider = Provider.of<ProfileProvider>(context, listen: false);
  showAppBottomSheet<void>(
    context,
    title: 'Change Profile Picture',
    child: Builder(builder: (ctx) {
      Widget row(IconData icon, String label, ImageSource source) => InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Navigator.pop(ctx);
              _pickAndSaveImage(context, authProvider, source);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: ctx.colors.surfaceVariant,
                        borderRadius: BorderRadius.circular(12)),
                    child: Icon(icon, color: ctx.colors.lavender, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Text(label,
                      style: AppTypography.labelLarge
                          .copyWith(color: ctx.colors.textPrimary)),
                ],
              ),
            ),
          );
      return Column(children: [
        row(Symbols.photo_library_rounded, 'Choose from Gallery',
            ImageSource.gallery),
        row(Symbols.photo_camera_rounded, 'Take a Photo', ImageSource.camera),
      ]);
    }),
  );
}

void _pickAndSaveImage(BuildContext context, ProfileProvider authProvider,
    ImageSource source) async {
  final XFile? imageFile;
  try {
    imageFile = await ImagePicker().pickImage(
        source: source, maxWidth: 512, maxHeight: 512, imageQuality: 75);
  } on PlatformException catch (e) {
    debugPrint('Photo picker: $e');
    if (context.mounted) {
      showTopToast(context, "Couldn't open the photo picker", isError: true);
    }
    return;
  }
  if (imageFile == null) return;
  final success = await authProvider.updateProfilePicture(imageFile);
  if (!context.mounted) return;
  showTopToast(
      context,
      success
          ? 'Profile picture updated!'
          : authProvider.error ?? "Couldn't save that photo",
      isError: !success);
}

/// Pick a period, write the statement to the app's temp folder and
/// open it; the viewer's own share button sends it on.
Future<void> exportPdf(BuildContext context, ProfileProvider auth,
    TransactionProvider txProvider) async {
  final now = DateTime.now();
  final range = await showDateRangePicker(
    context: context,
    firstDate: DateTime(2000),
    lastDate: DateTime(now.year, now.month, now.day),
    initialDateRange: DateTimeRange(
      start: DateTime(now.year, now.month, 1),
      end: DateTime(now.year, now.month, now.day),
    ),
    helpText: 'Statement period',
  );
  if (range == null || !context.mounted) return;
  try {
    final bytes = await buildStatementPdf(
      transactions: txProvider.allTransactions,
      range: range,
      name: auth.userName.isNotEmpty ? auth.userName : 'Costly user',
      currencySymbol: auth.currencySymbol,
      regular: await rootBundle.load('assets/fonts/Geist-Regular.ttf'),
      bold: await rootBundle.load('assets/fonts/Geist-Bold.ttf'),
    );
    // The temp folder, not documents: the OS may clear it, and
    // deleteStatements() sweeps it on every start.
    final dir = await getTemporaryDirectory();
    final fmt = DateFormat('yyyy-MM-dd');
    final stamp = '${fmt.format(range.start)}_${fmt.format(range.end)}';
    final file = File('${dir.path}/costly-statement-$stamp.pdf');
    await file.writeAsBytes(bytes);
    final result = await OpenFile.open(file.path);
    if (result.type != ResultType.done && context.mounted) {
      showTopToast(context, 'Saved, but no app could open the PDF',
          isError: true);
    }
  } catch (e) {
    debugPrint('PDF export: $e');
    if (context.mounted) {
      showTopToast(context, 'Could not create the statement', isError: true);
    }
  }
}

void showThemePicker(BuildContext context, ThemeProvider themeProvider) {
  showAppBottomSheet<void>(
    context,
    title: 'Appearance',
    child: Builder(builder: (ctx) {
      final colors = ctx.colors;
      Widget option(ThemeMode mode, String label, Widget preview) {
        final on = themeProvider.mode == mode;
        return Expanded(
          child: Tappable(
            label: label,
            selected: on,
            radius: AppRadius.md,
            onTap: () {
              themeProvider.setMode(mode);
              Navigator.pop(ctx);
            },
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: on
                    ? colors.primary
                        .withValues(alpha: colors.isDark ? 0.18 : 0.08)
                    : (colors.isDark ? colors.surfaceVariant : colors.surface),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                    color: on ? colors.lavender : colors.border,
                    width: on ? 1.5 : 1),
              ),
              child: Column(
                children: [
                  SizedBox(height: 62, width: double.infinity, child: preview),
                  const SizedBox(height: 10),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (on) ...[
                      Icon(Symbols.check_circle_rounded,
                          size: 16, fill: 1, color: colors.lavender),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelMedium.copyWith(
                              fontWeight: FontWeight.w700,
                              color:
                                  on ? colors.lavender : colors.textPrimary)),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        );
      }

      Widget mini(Color bg, Color line, List<Color> grad) => Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 14,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    gradient: LinearGradient(colors: grad),
                  ),
                ),
                const SizedBox(height: 5),
                FractionallySizedBox(
                  widthFactor: 0.7,
                  child: Container(
                      height: 7,
                      decoration: BoxDecoration(
                          color: line, borderRadius: BorderRadius.circular(3))),
                ),
                const SizedBox(height: 5),
                FractionallySizedBox(
                  widthFactor: 0.5,
                  child: Container(
                      height: 7,
                      decoration: BoxDecoration(
                          color: line, borderRadius: BorderRadius.circular(3))),
                ),
              ],
            ),
          );

      const lightBg = Color(0xFFF7F6FA);
      const lightLine = Color(0xFFE7E4EF);
      const darkBg = Color(0xFF0B0B14);
      const darkLine = Color(0xFF25253A);
      return Row(
        children: [
          option(
              ThemeMode.light,
              'Light',
              mini(lightBg, lightLine,
                  [const Color(0xFF3B2360), colors.primaryGradientEnd])),
          const SizedBox(width: 10),
          option(
              ThemeMode.dark,
              'Dark',
              mini(darkBg, darkLine,
                  [const Color(0xFF3B2360), colors.primaryGradientEnd])),
          const SizedBox(width: 10),
          option(
            ThemeMode.system,
            'System',
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                decoration: BoxDecoration(
                    border: Border.all(color: colors.border),
                    borderRadius: BorderRadius.circular(12)),
                child: const Row(
                  children: [
                    Expanded(
                        child: ColoredBox(
                            color: lightBg, child: SizedBox.expand())),
                    Expanded(
                        child: ColoredBox(
                            color: darkBg, child: SizedBox.expand())),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }),
  );
}

String graceLabel(Duration d) =>
    d == Duration.zero ? 'Immediately' : '${d.inMinutes} min';

void showGracePicker(BuildContext context) {
  showAppBottomSheet<void>(
    context,
    title: 'Lock after',
    child: Builder(builder: (ctx) {
      final colors = ctx.colors;
      return Column(
        children: [
          for (final d in AppLock.graceOptions)
            Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  button: true,
                  selected: AppLock.grace.value == d,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    onTap: () {
                      AppLock.setGrace(d);
                      Navigator.pop(ctx);
                    },
                    child: Ink(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 14),
                      decoration: BoxDecoration(
                        color: AppLock.grace.value == d
                            ? colors.primary
                                .withValues(alpha: colors.isDark ? 0.18 : 0.08)
                            : (colors.isDark
                                ? colors.surfaceVariant
                                : colors.surface),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(
                            color: AppLock.grace.value == d
                                ? colors.lavender
                                : colors.border),
                      ),
                      child: Row(
                        children: [
                          Icon(Symbols.timer_rounded,
                              size: 20, color: colors.textSecondary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                                d == Duration.zero
                                    ? 'Immediately'
                                    : 'After ${d.inMinutes} min in the background',
                                style: AppTypography.labelLarge
                                    .copyWith(color: colors.textPrimary)),
                          ),
                          if (AppLock.grace.value == d)
                            Icon(Symbols.check_circle_rounded,
                                fill: 1, color: colors.lavender),
                        ],
                      ),
                    ),
                  ),
                )),
        ],
      );
    }),
  );
}

/// The country only decides what Costly offers; amounts keep their currency.
void showCountryPicker(BuildContext context, ProfileProvider profile) {
  final sms = context.read<SmsInboxProvider>();
  showAppBottomSheet<void>(
    context,
    title: 'Country',
    child: Builder(
      builder: (sheet) => CountryList(
        selected: profile.userCountry,
        suggested: profile.userCountry ?? deviceCountry(),
        height: MediaQuery.sizeOf(sheet).height * 0.5,
        onPick: (code) async {
          Navigator.pop(sheet);
          if (code == profile.userCountry) return;
          final wasReading = sms.enabled;
          final ok = await profile.updateCountry(code);
          if (!context.mounted) return;
          showTopToast(
              context,
              !ok
                  ? 'Failed to update country'
                  : wasReading && code != kSmsCountry
                      ? 'Country updated. Bank SMS is only for Sri Lanka, so '
                          'it is off now'
                      : 'Country updated',
              isError: !ok);
        },
      ),
    ),
  );
}

void showCurrencyPicker(BuildContext context, ProfileProvider authProvider) {
  showAppBottomSheet<void>(
    context,
    title: 'Currency',
    child: Builder(
      builder: (sheet) => CurrencyList(
        selected: authProvider.userCurrency,
        onPick: (code) async {
          Navigator.pop(sheet);
          if (code == authProvider.userCurrency) return;
          final ok = await authProvider.updateCurrency(code);
          if (!context.mounted) return;
          showTopToast(
              context, ok ? 'Currency updated!' : 'Failed to update currency',
              isError: !ok);
        },
      ),
    ),
  );
}
