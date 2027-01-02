import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/format/formatters.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/asset_summary.dart';
import 'wallet_assets.dart';

class WalletSummaryCard extends StatelessWidget {
  const WalletSummaryCard({
    super.key,
    required this.snapshot,
    required this.exchangeName,
    required this.isAmountVisible,
    required this.onToggleAmount,
  });

  final WalletSnapshot snapshot;
  final String exchangeName;
  final bool isAmountVisible;
  final VoidCallback onToggleAmount;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final base = snapshot.baseCurrency;
    String money(double value) =>
        isAmountVisible ? formatCurrency(value, base) : hiddenAmount;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(19, 7, 19, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    '$exchangeName 총 자산',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontSize: 14.5,
                      color: colors.mutedForeground,
                    ),
                  ),
                ),
                IconButton(
                  constraints: const BoxConstraints.tightFor(
                    width: 44,
                    height: 44,
                  ),
                  padding: EdgeInsets.zero,
                  color: colors.mutedForeground,
                  icon: Icon(
                    isAmountVisible ? LucideIcons.eye : LucideIcons.eyeOff,
                    size: 19,
                  ),
                  tooltip: isAmountVisible ? '금액 숨기기' : '금액 보이기',
                  onPressed: onToggleAmount,
                ),
              ],
            ),
            Transform.translate(
              offset: const Offset(0, -6),
              child: TotalAmount(
                value: isAmountVisible ? snapshot.totalValue : null,
                baseCurrency: base,
              ),
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 13),
            AmountRows(
              gap: 6,
              rows: [
                ('보유 $base', money(snapshot.cash)),
                ('사용 가능', money(snapshot.cashAvailable)),
                ('잠금', money(snapshot.cashLocked)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
