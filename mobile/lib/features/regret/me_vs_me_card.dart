import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/format/formatters.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/edge_switch.dart';
import '../../models/enums.dart';
import '../../models/regret.dart';
import '../round/round_rules.dart';

final NumberFormat _threshold = NumberFormat('#,##0.##', 'en_US');

/// 그 원칙을 어떻게 몇 번 어겼는지. 웹 `RULE_VIOLATIONS` 와 같은 문구다.
String describeViolation(RuleImpact impact) {
  final limit = _threshold.format(impact.thresholdValue ?? 0);
  final count = '${impact.violationCount}번';
  return switch (impact.ruleType) {
    RuleType.lossCut => '손실 $limit%에 팔지 않은 코인 $count',
    RuleType.profitTake => '수익 $limit%에 팔지 않은 코인 $count',
    RuleType.chaseBuyBan => '하루 $limit% 이상 오른 코인 매수 $count',
    RuleType.averagingDownLimit => '코인마다 $limit회를 넘긴 물타기 $count',
    RuleType.overtradingLimit => '하루 $limit회를 넘긴 주문 $count',
    RuleType.unknown || null => '어긴 거래 $count',
  };
}

/// 원칙마다 어겨서 잃은 돈을 적고, 그래프에 넣을지 뺄지 고르게 한다.
class MeVsMeCard extends StatelessWidget {
  const MeVsMeCard({
    super.key,
    required this.impacts,
    required this.disabledRules,
    required this.onToggleRule,
    required this.btcHoldRate,
    required this.isBtcHoldEnabled,
    required this.onToggleBtcHold,
  });

  final List<RuleImpact> impacts;
  final Set<RuleType> disabledRules;
  final ValueChanged<RuleType> onToggleRule;

  /// 계산할 기록이 모자라면 null.
  final double? btcHoldRate;
  final bool isBtcHoldEnabled;
  final VoidCallback onToggleBtcHold;

  List<String> get _description {
    if (impacts.isEmpty) return const ['설정한 투자 원칙이 없습니다.'];
    final hasGain = impacts.any(
      (impact) =>
          roundToDisplay(impact.totalLossAmount ?? 0, roundCurrency) < 0,
    );
    return ['원칙을 어겨서 ${hasGain ? '잃거나 번' : '잃은'} 돈입니다.', '끄고 켜면 위 그래프가 바뀝니다.'];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final textTheme = Theme.of(context).textTheme;
    final rate = btcHoldRate;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '나 vs 나',
              style: textTheme.titleLarge?.copyWith(fontSize: 20, height: 1.3),
            ),
            const SizedBox(height: 3),
            // 한 줄에 다 들어가지 않으면 낱말 중간이 아니라 문장 사이에서 줄을 바꾼다.
            Wrap(
              spacing: 4,
              children: [
                for (final sentence in _description)
                  Text(
                    sentence,
                    style: textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: colors.mutedForeground,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            for (final impact in impacts)
              _ToggleRow(
                name: ruleLabels[impact.ruleType ?? RuleType.unknown]!,
                description: describeViolation(impact),
                amount: formatProfit(
                  -(impact.totalLossAmount ?? 0),
                  roundCurrency,
                ),
                amountColor: context.profitColor(
                  roundToDisplay(-(impact.totalLossAmount ?? 0), roundCurrency),
                ),
                isOn: !disabledRules.contains(
                  impact.ruleType ?? RuleType.unknown,
                ),
                onToggle: () =>
                    onToggleRule(impact.ruleType ?? RuleType.unknown),
              ),
            _ToggleRow(
              name: 'BTC만 홀드한 나',
              description: 'BTC만 사서 한 번도 안 팔았을 때 수익률',
              amount: rate == null ? '' : formatProfitPercent(rate),
              amountColor: context.profitColor(roundPercent(rate ?? 0)),
              isOn: isBtcHoldEnabled,
              onToggle: onToggleBtcHold,
              isBenchmark: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.name,
    required this.description,
    required this.amount,
    required this.amountColor,
    required this.isOn,
    required this.onToggle,
    this.isBenchmark = false,
  });

  final String name;
  final String description;

  /// 오른쪽에 적는 금액이나 수익률.
  final String amount;
  final Color amountColor;
  final bool isOn;
  final VoidCallback onToggle;

  /// 내 원칙이 아니라 견주어 보는 기준. 위에 굵은 줄을 긋고 스위치 색을 달리한다.
  final bool isBenchmark;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final textTheme = Theme.of(context).textTheme;

    return MergeSemantics(
      child: Semantics(
        toggled: isOn,
        child: InkWell(
          onTap: onToggle,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              border: Border(
                top: isBenchmark
                    ? BorderSide(color: colors.input, width: 2)
                    : BorderSide(color: colors.divider),
              ),
            ),
            child: Row(
              children: [
                EdgeSwitch(value: isOn, isMuted: isBenchmark),
                const SizedBox(width: 12),
                Expanded(
                  child: AnimatedOpacity(
                    duration: TryptoMotion.colorTransition,
                    opacity: isOn ? 1 : 0.5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              name,
                              style: textTheme.labelLarge?.copyWith(
                                fontSize: 15.5,
                                height: 1.35,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  amount,
                                  style: textTheme.titleLarge?.copyWith(
                                    height: 1.35,
                                    letterSpacing: -0.19,
                                    color: amountColor,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          description,
                          style: textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                            color: colors.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
