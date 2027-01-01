import 'package:flutter/material.dart';

import '../../core/format/formatters.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/coin_icon.dart';
import '../../core/widgets/coin_tone.dart';
import '../../core/widgets/profit_badge.dart';
import '../../core/widgets/sort_label.dart';
import 'portfolio_summary.dart';

const double _gap = 10;

/// 아주 좁은 폰에서는 아이콘보다 이름이 보이는 게 낫다.
bool _isTiny(BuildContext context) => MediaQuery.sizeOf(context).width < 340;

double _rateWidth(BuildContext context) => _isTiny(context) ? 76 : 80;

/// 보유 코인 목록. 평가금액이나 수익률을 누르면 그 값으로 줄을 세운다.
class HoldingList extends StatefulWidget {
  const HoldingList({
    super.key,
    required this.holdings,
    required this.baseCurrency,
    required this.tones,
    required this.onTap,
  });

  final List<HoldingView> holdings;
  final String baseCurrency;

  /// 도넛 차트에서 쓴 색. 여기에 없는 코인은 제 색으로 그린다.
  final Map<String, CoinTone> tones;
  final ValueChanged<HoldingView> onTap;

  @override
  State<HoldingList> createState() => _HoldingListState();
}

class _HoldingListState extends State<HoldingList> {
  HoldingSortKey _sortKey = HoldingSortKey.evalAmount;
  bool _descending = true;

  void _sortBy(HoldingSortKey key) => setState(() {
    // 같은 칸을 다시 누르면 방향을 뒤집고, 다른 칸이면 내림차순부터 시작한다.
    _descending = key == _sortKey ? !_descending : true;
    _sortKey = key;
  });

  @override
  Widget build(BuildContext context) {
    final holdings = sortHoldings(
      widget.holdings,
      _sortKey,
      descending: _descending,
    );
    Widget sortLabel(HoldingSortKey key) => SortLabel(
      label: key.label,
      isActive: key == _sortKey,
      descending: _descending,
      onTap: () => _sortBy(key),
      fontSize: 12.5,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(1, 9, 1, 8),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: SizedBox(
                height: 36,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '보유 코인',
                        maxLines: 1,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    sortLabel(HoldingSortKey.evalAmount),
                    const SizedBox(width: _gap),
                    SizedBox(
                      width: _rateWidth(context),
                      child: sortLabel(HoldingSortKey.profitRate),
                    ),
                  ],
                ),
              ),
            ),
            for (final (i, holding) in holdings.indexed) ...[
              if (i > 0) const Divider(height: 1, indent: 14, endIndent: 14),
              _HoldingRow(
                holding: holding,
                baseCurrency: widget.baseCurrency,
                tone: widget.tones[holding.symbol],
                onTap: () => widget.onTap(holding),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HoldingRow extends StatelessWidget {
  const _HoldingRow({
    required this.holding,
    required this.baseCurrency,
    required this.tone,
    required this.onTap,
  });

  final HoldingView holding;
  final String baseCurrency;
  final CoinTone? tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final textTheme = Theme.of(context).textTheme;
    final profitLoss = holding.profitLoss.toDouble();
    final strong = textTheme.labelLarge?.copyWith(
      fontSize: 15,
      height: 1.3,
      fontWeight: FontWeight.w700,
    );

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              if (!_isTiny(context)) ...[
                CoinIcon(symbol: holding.symbol, size: 36, tone: tone),
                const SizedBox(width: _gap),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      holding.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: strong,
                    ),
                    Text(
                      formatQuantity(holding.quantity),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelMedium?.copyWith(
                        fontSize: 12.5,
                        color: colors.subtleForeground,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: _gap),
              // 금액이 아주 길면 이름이 사라지지 않게 글자를 줄인다.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.42,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatCurrencyCompact(
                          holding.evalAmount.toDouble(),
                          baseCurrency,
                        ),
                        style: strong,
                      ),
                      Text(
                        formatProfitCompact(profitLoss, baseCurrency),
                        style: TryptoText.numeric(
                          size: 12.5,
                          color: context.profitColor(
                            roundToDisplay(profitLoss, baseCurrency),
                          ),
                        ).copyWith(height: 1.3),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: _gap),
              SizedBox(
                width: _rateWidth(context),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: ProfitBadge(
                    value: holding.profitRate,
                    text: formatChangeRate(holding.profitRate),
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
