import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../providers/sms_inbox_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../layout/app_card.dart';
import 'bank_logo.dart';

/// Home's one-line nudge when bank SMS are waiting to be reviewed. Nothing when SMS
/// reading is off or the inbox is empty.
class SmsInboxCard extends StatelessWidget {
  const SmsInboxCard({super.key});

  @override
  Widget build(BuildContext context) {
    final inbox = context.watch<SmsInboxProvider>();
    final pending = inbox.pending;
    if (!inbox.enabled || pending.isEmpty) return const SizedBox.shrink();
    final colors = context.colors;
    final banks = {for (final i in pending) i.bank}.take(3).toList();
    final n = pending.length;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        radius: AppRadius.md,
        onTap: () => Navigator.pushNamed(context, '/sms_inbox'),
        child: Semantics(
          button: true,
          label: '$n bank ${n == 1 ? 'transaction' : 'transactions'} '
              'from SMS to review',
          excludeSemantics: true,
          child: Row(
            children: [
              SizedBox(
                width: 30 + (banks.length - 1) * 14,
                height: 30,
                child: Stack(children: [
                  for (var i = 0; i < banks.length; i++)
                    Positioned(
                        left: i * 14.0,
                        child: BankLogo(bank: banks[i], size: 30)),
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text('$n from bank SMS to review',
                    style: AppTypography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w500,
                        color: colors.textPrimary)),
              ),
              Icon(Symbols.chevron_right_rounded,
                  size: 18, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
