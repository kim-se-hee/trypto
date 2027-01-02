import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/format/formatters.dart';
import '../../core/theme/trypto_colors.dart';
import '../../models/regret.dart';

/// 원칙을 어겨서 얼마를 잃었는지 한마디로 알려 준다. 어긴 쪽이 이득이었던 경우도 있다.
class RegretHeroCard extends StatelessWidget {
  const RegretHeroCard({super.key, required this.report});

  final RegretReport report;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    // 좁은 화면에서도 한 줄이 넘치지 않게 줄인다.
    final size = math.min(28.0, MediaQuery.sizeOf(context).width * 0.072);
    final style = Theme.of(context).textTheme.headlineMedium?.copyWith(
      fontSize: size,
      height: 1.36,
      letterSpacing: size * -0.025,
    );

    final loss = roundToDisplay(report.totalViolationLoss, roundCurrency);
    final (before, after) = switch (loss) {
      _ when report.totalViolations == 0 => ('원칙을 어긴 거래가', '없습니다.'),
      > 0 => ('원칙만 지켰다면', '더 벌었습니다.'),
      < 0 => ('원칙을 어긴 게 오히려', '이득이었습니다.'),
      _ => ('원칙을 어겼지만', '잃은 돈은 없습니다.'),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 21),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(before, style: style),
            if (report.totalViolations > 0 && loss != 0)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: size * 0.1,
                      height: size * 0.36,
                      child: ColoredBox(color: colors.marker),
                    ),
                    Text(
                      formatCurrency(loss.abs(), roundCurrency),
                      style: style?.copyWith(color: colors.link),
                    ),
                  ],
                ),
              ),
            Text(after, style: style),
          ],
        ),
      ),
    );
  }
}
