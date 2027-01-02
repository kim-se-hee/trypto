import 'package:flutter/material.dart';

import '../format/formatters.dart';
import '../theme/trypto_colors.dart';

/// 금액 숨기기를 켰을 때 금액 자리에 적는 글자.
const String hiddenAmount = '••••••••';

/// 요약 카드의 큰 금액. 원 단위는 작은 글자로 이어 붙인다.
class TotalAmount extends StatelessWidget {
  const TotalAmount({
    super.key,
    required this.value,
    required this.baseCurrency,
  });

  /// null 이면 금액을 가린다.
  final double? value;
  final String baseCurrency;

  @override
  Widget build(BuildContext context) {
    final value = this.value;

    // 금액이 길면 줄을 바꾸지 않고 글자를 줄인다.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        TextSpan(
          text: value == null
              ? hiddenAmount
              : formatCurrencyCompact(value, baseCurrency),
          children: [
            if (value != null && baseCurrency == 'KRW')
              const TextSpan(
                text: ' 원',
                style: TextStyle(fontSize: 18, letterSpacing: -1),
              ),
          ],
        ),
        style: Theme.of(
          context,
        ).textTheme.displaySmall?.copyWith(fontSize: 36, letterSpacing: -0.72),
      ),
    );
  }
}

/// 요약 카드 아래에 세로로 늘어놓는 금액들. 이름이 왼쪽, 금액이 오른쪽이다.
class AmountRows extends StatelessWidget {
  const AmountRows({super.key, required this.rows, this.gap = 7});

  final List<(String label, String amount)> rows;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      spacing: gap,
      children: [
        for (final (label, amount) in rows)
          Row(
            children: [
              Text(
                label,
                style: textTheme.bodyMedium?.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: context.tryptoColors.mutedForeground,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  amount,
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
    );
  }
}
