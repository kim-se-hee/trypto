import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/format/formatters.dart';
import '../../core/format/server_time.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/asset_summary.dart';
import '../../core/widgets/coin_icon.dart';
import '../../core/widgets/exchange_segment.dart';
import '../../models/enums.dart';
import '../../models/regret.dart';
import '../round/round_rules.dart';
import 'regret_simulation.dart';

final DateFormat _monthDay = DateFormat('M/d', 'en_US');

/// 12월 21일 09:40
final DateFormat _time = DateFormat('M월 d일 HH:mm', 'en_US');

/// 지갑 고르기에서 모든 지갑을 뜻하는 값. 메뉴는 null 을 고르지 않은 것으로 친다.
const int _allExchanges = 0;

/// 위반 손실은 양수가 손해다. 손익으로 뒤집어 적는다. −34,600원 · −12.43 USDT
String formatLoss(double loss, String currency) {
  if (currency == roundCurrency) return formatProfit(-loss, currency);
  final shown = roundToDisplay(-loss, currency);
  final amount = NumberFormat('#,##0.00', 'en_US').format(shown.abs());
  return withSign(shown, '$amount $currency');
}

Color _lossColor(BuildContext context, ViolationDetail violation) =>
    context.profitColor(
      roundToDisplay(-violation.totalLossAmount, violation.currency),
    );

/// 원칙을 어긴 거래를 최근 것부터 늘어놓는 카드. 거래가 많아도 보이는 줄만 만들도록 슬리버로 둔다.
class ViolationListSliver extends StatefulWidget {
  const ViolationListSliver({super.key, required this.violations});

  final List<ViolationDetail> violations;

  @override
  State<ViolationListSliver> createState() => _ViolationListSliverState();
}

class _ViolationListSliverState extends State<ViolationListSliver> {
  ViolationFilter _filter = ViolationFilter.all;

  /// null 이면 모든 지갑이다.
  int? _exchangeId;

  @override
  Widget build(BuildContext context) {
    final card = Theme.of(context).cardTheme;
    final shown = filterViolations(
      widget.violations,
      _filter,
      exchangeId: _exchangeId,
    );

    return DecoratedSliver(
      decoration: ShapeDecoration(color: card.color, shape: card.shape!),
      sliver: SliverPadding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 9),
        sliver: SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(child: _header(context)),
            if (shown.isEmpty)
              const SliverToBoxAdapter(child: _NoMatch())
            else
              SliverList.builder(
                itemCount: shown.length,
                itemBuilder: (context, index) => _ViolationRow(shown[index]),
              ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final exchanges = violatedExchanges(widget.violations);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '규칙 위반 거래',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontSize: 22, height: 1.3),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          runSpacing: 8,
          children: [
            // 지갑이 하나뿐이면 고를 것이 없다.
            if (exchanges.length > 1)
              _ExchangeMenu(
                exchanges: exchanges,
                selected: _exchangeId,
                onSelected: (id) => setState(() => _exchangeId = id),
              ),
            ExchangeSegment<ViolationFilter>(
              fullWidth: false,
              fontSize: 13,
              height: 48,
              items: [
                for (final filter in ViolationFilter.values)
                  SegmentItem(filter, '${filter.label} ${_countOf(filter)}'),
              ],
              value: _filter,
              onChanged: (filter) => setState(() => _filter = filter),
            ),
          ],
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  int _countOf(ViolationFilter filter) => filterViolations(
    widget.violations,
    filter,
    exchangeId: _exchangeId,
  ).length;
}

class _ExchangeMenu extends StatelessWidget {
  const _ExchangeMenu({
    required this.exchanges,
    required this.selected,
    required this.onSelected,
  });

  final List<({int id, String name})> exchanges;
  final int? selected;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final style = Theme.of(context).textTheme.labelLarge?.copyWith(
      fontSize: 13.5,
      fontWeight: FontWeight.w700,
    );
    final options = [(id: _allExchanges, name: '모든 지갑'), ...exchanges];
    final current = options.firstWhere(
      (option) => option.id == (selected ?? _allExchanges),
    );

    return PopupMenuButton<int>(
      tooltip: '지갑',
      initialValue: current.id,
      position: PopupMenuPosition.under,
      offset: const Offset(0, 4),
      elevation: 8,
      color: colors.popover,
      surfaceTintColor: Colors.transparent,
      constraints: const BoxConstraints(minWidth: 124),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TryptoRadius.lg),
        side: BorderSide(color: colors.border),
      ),
      onSelected: (id) => onSelected(id == _allExchanges ? null : id),
      itemBuilder: (context) => [
        for (final option in options)
          PopupMenuItem(
            value: option.id,
            height: 44,
            child: Text(
              option.name,
              style: style?.copyWith(
                color: option.id == current.id ? colors.link : null,
              ),
            ),
          ),
      ],
      child: Container(
        height: 48,
        padding: const EdgeInsets.fromLTRB(14, 0, 11, 0),
        decoration: BoxDecoration(
          color: colors.card,
          border: Border.all(color: colors.input),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 62),
              child: Text(current.name, style: style),
            ),
            const SizedBox(width: 6),
            Icon(
              LucideIcons.chevronDown,
              size: 16,
              color: colors.mutedForeground,
            ),
          ],
        ),
      ),
    );
  }
}

class _NoMatch extends StatelessWidget {
  const _NoMatch();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Divider(height: 1),
      const SizedBox(height: 38),
      Text(
        '해당 조건의 위반 거래가 없습니다.',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w500,
          color: context.tryptoColors.mutedForeground,
        ),
      ),
      const SizedBox(height: 34),
    ],
  );
}

class _ViolationRow extends StatelessWidget {
  const _ViolationRow(this.violation);

  final ViolationDetail violation;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final textTheme = Theme.of(context).textTheme;
    final strong = textTheme.labelLarge?.copyWith(
      fontSize: 15,
      height: 1.35,
      fontWeight: FontWeight.w700,
    );
    final small = textTheme.bodyMedium?.copyWith(
      fontSize: 12.5,
      height: 1.5,
      fontWeight: FontWeight.w500,
      color: colors.mutedForeground,
    );
    final rules = violation.violatedRules;
    // 그래프와 같은 날로 읽히도록 기기가 아니라 서버 시간대로 적는다.
    final date = _monthDay.format(
      ServerTime.kstWallClock(violation.occurredAt),
    );

    return InkWell(
      onTap: () => _showViolation(context, violation),
      child: Container(
        constraints: const BoxConstraints(minHeight: 63),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.divider)),
        ),
        child: Row(
          children: [
            CoinIcon(symbol: violation.coinSymbol, size: 28),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    violation.coinSymbol,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: strong,
                  ),
                  Wrap(
                    spacing: 4,
                    children: [
                      for (final text in [date, exchangeNameOf(violation)])
                        Text(
                          text,
                          style: small?.copyWith(
                            color: colors.subtleForeground,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 11),
            // 금액이 아주 길면 코인 이름이 사라지지 않게 글자를 줄인다.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.47,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatLoss(violation.totalLossAmount, violation.currency),
                      style: strong?.copyWith(
                        color: _lossColor(context, violation),
                      ),
                    ),
                    // 둘 이상 어겼으면 각각 얼마를 잃었는지 함께 적는다.
                    for (final rule in rules)
                      Text(
                        rules.length == 1
                            ? _nameOf(rule)
                            : '${_nameOf(rule)} '
                                  '${formatLoss(rule.lossAmount, violation.currency)}',
                        style: small,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _nameOf(ViolatedRule rule) =>
    ruleLabels[rule.ruleType] ?? ruleLabels[RuleType.unknown]!;

Future<void> _showViolation(BuildContext context, ViolationDetail violation) =>
    showModalBottomSheet<void>(
      context: context,
      // 아래 메뉴까지 덮는다.
      useRootNavigator: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
          child: _ViolationDetails(violation),
        ),
      ),
    );

class _ViolationDetails extends StatelessWidget {
  const _ViolationDetails(this.violation);

  final ViolationDetail violation;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final textTheme = Theme.of(context).textTheme;
    final currency = violation.currency;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            CoinIcon(symbol: violation.coinSymbol, size: 40),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    violation.coinSymbol,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleLarge?.copyWith(
                      fontSize: 17,
                      height: 1.3,
                    ),
                  ),
                  Text(
                    '${_time.format(ServerTime.kstWallClock(violation.occurredAt))} '
                    '${exchangeNameOf(violation)}',
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: colors.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 11),
            Text(
              formatLoss(violation.totalLossAmount, currency),
              style: textTheme.labelLarge?.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: _lossColor(context, violation),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 14),
        AmountRows(
          gap: 9,
          rows: [
            for (final rule in violation.violatedRules)
              (_nameOf(rule), formatLoss(rule.lossAmount, currency)),
            // 그래프는 원화로 합쳐 그리므로 원화로 얼마인지도 적는다.
            if (currency != roundCurrency)
              (
                '원화로 바꾼 금액',
                formatLoss(violation.totalLossAmountKrw, roundCurrency),
              ),
          ],
        ),
      ],
    );
  }
}
