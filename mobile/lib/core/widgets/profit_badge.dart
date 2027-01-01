import 'package:flutter/material.dart';

import '../theme/trypto_colors.dart';
import 'numeric_text.dart';

/// 알약 모양 배지. 아이콘 12 · 간격 4.
class TryptoBadge extends StatelessWidget {
  const TryptoBadge({
    super.key,
    required this.label,
    required this.foreground,
    this.background,
    this.icon,
    this.numeric = false,
    this.fontSize = 12,
  });

  final String label;
  final Color foreground;
  final Color? background;
  final IconData? icon;

  /// 수치 배지(등락률·수익률)는 굵게 그린다.
  final bool numeric;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final text = numeric
        ? NumericText(
            label,
            size: fontSize,
            weight: FontWeight.w700,
            color: foreground,
          )
        : Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: foreground),
          );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 4),
          ],
          // Row 는 비-flex 자식에게 무한 폭을 준다. 감싸지 않으면 긴 라벨(+300.00%)이 배지를
          // 가둔 고정 폭 셀 밖으로 그대로 밀고 나간다.
          Flexible(child: text),
        ],
      ),
    );
  }
}

/// 등락률·수익률 배지. 양수는 초록, 음수는 빨강, 0 은 색을 입히지 않은 회색이다.
class ProfitBadge extends StatelessWidget {
  const ProfitBadge({
    super.key,
    required this.value,
    required this.text,
    this.showTrendIcon = false,
    this.fontSize = 12.5,
  });

  /// 색과 부호 판정에만 쓴다. 표시 문자열은 [text] 가 이미 포맷된 값이다.
  final num value;
  final String text;
  final bool showTrendIcon;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    final (Color fg, Color bg) = switch (value) {
      > 0 => (colors.positive, colors.positiveSoft),
      < 0 => (colors.negative, colors.negativeSoft),
      _ => (colors.mutedForeground, colors.muted),
    };

    return TryptoBadge(
      label: text,
      foreground: fg,
      background: bg,
      numeric: true,
      fontSize: fontSize,
      icon: showTrendIcon && value != 0
          ? (value > 0 ? Icons.arrow_drop_up : Icons.arrow_drop_down)
          : null,
    );
  }
}

/// 대기·경고 배지. 주문 `PENDING`, 송금 `PENDING` 에 쓴다.
class WarningBadge extends StatelessWidget {
  const WarningBadge({super.key, required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    return TryptoBadge(
      label: label,
      foreground: colors.warning,
      background: colors.warningSoft,
      icon: icon,
    );
  }
}
