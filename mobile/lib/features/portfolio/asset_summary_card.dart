import 'package:flutter/material.dart';

import '../../core/format/formatters.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/profit_badge.dart';
import 'portfolio_summary.dart';

class AssetSummaryCard extends StatelessWidget {
  const AssetSummaryCard({super.key, required this.summary});

  final PortfolioSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final textTheme = Theme.of(context).textTheme;
    final base = summary.baseCurrency;
    final profitLoss = summary.profitLoss.toDouble();

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(19, 19, 19, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '총 보유자산',
              style: textTheme.labelLarge?.copyWith(
                fontSize: 14.5,
                color: colors.mutedForeground,
              ),
            ),
            const SizedBox(height: 2),
            // 금액이 길면 줄을 바꾸지 않고 글자를 줄인다.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  text: formatCurrencyCompact(
                    summary.totalAsset.toDouble(),
                    base,
                  ),
                  children: [
                    if (base == 'KRW')
                      const TextSpan(
                        text: ' 원',
                        style: TextStyle(fontSize: 18, letterSpacing: -1),
                      ),
                  ],
                ),
                style: textTheme.displaySmall?.copyWith(
                  fontSize: 36,
                  letterSpacing: -0.72,
                ),
              ),
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  formatProfit(profitLoss, base),
                  style: TryptoText.numeric(
                    size: 15.5,
                    weight: FontWeight.w700,
                    color: context.profitColor(
                      roundToDisplay(profitLoss, base),
                    ),
                  ),
                ),
                ProfitBadge(
                  value: summary.profitRate,
                  text: formatChangeRate(summary.profitRate),
                  fontSize: 13.5,
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 13),
            for (final (i, (label, value)) in [
              ('총평가', summary.totalEval),
              ('총매수', summary.totalBuy),
              ('보유 $base', summary.cash),
            ].indexed) ...[
              if (i > 0) const SizedBox(height: 7),
              Row(
                children: [
                  Text(
                    label,
                    style: textTheme.bodyMedium?.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: colors.mutedForeground,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      formatCurrency(value.toDouble(), base),
                      textAlign: TextAlign.right,
                      style: textTheme.labelLarge?.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
