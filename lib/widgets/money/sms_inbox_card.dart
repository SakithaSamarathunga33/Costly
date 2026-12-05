import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../providers/sms_inbox_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../layout/app_card.dart';
import 'bank_logo.dart';

/// Home's nudge when bank SMS are waiting to be reviewed. Nothing when SMS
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
      padding: const EdgeInsets.only(top: 18),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        onTap: () => Navigator.pushNamed(context, '/sms_inbox'),
        child: Semantics(
          button: true,
          label: '$n bank ${n == 1 ? 'transaction' : 'transactions'} '
              'from SMS to review',
          excludeSemantics: true,
          child: Row(
            children: [
              SizedBox(
                width: 44 + (banks.length - 1) * 18,
                height: 44,
                child: Stack(children: [
                  for (var i = 0; i < banks.length; i++)
                    Positioned(left: i * 18.0, child: BankLogo(bank: banks[i])),
                ]),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$n from bank SMS',
                        style: AppTypography.titleMedium
                            .copyWith(color: colors.textPrimary)),
                    const SizedBox(height: 2),
                    Text('Review and add them in one tap',
                        style: AppTypography.bodySmall
                            .copyWith(color: colors.textSecondary)),
                  ],
                ),
              ),
              Icon(Symbols.chevron_right_rounded, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
