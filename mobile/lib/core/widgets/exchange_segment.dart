import 'package:flutter/material.dart';

import '../theme/edge_border.dart';
import '../theme/trypto_colors.dart';

class SegmentItem<T> {
  const SegmentItem(this.value, this.label, {this.tone});

  final T value;
  final String label;

  /// 골랐을 때의 색. 매수와 매도처럼 칸마다 다를 때만 준다.
  final SegmentTone? tone;
}

enum SegmentTone {
  /// 바탕보다 한 단계 밝은 칸. 기간 같은 보기 전환.
  plain,

  /// 보라. 거래소 전환.
  brand,

  /// 청록. 매수.
  primary,

  /// 빨강. 매도.
  destructive,
}

/// 여러 개 중 하나를 고르는 알약 모양 전환.
class ExchangeSegment<T> extends StatelessWidget {
  const ExchangeSegment({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.tone = SegmentTone.plain,
    this.height = 46,
    this.fontSize = 15,
    this.track,
    this.fullWidth = true,
  });

  final List<SegmentItem<T>> items;
  final T value;
  final ValueChanged<T> onChanged;
  final SegmentTone tone;
  final double height;
  final double fontSize;

  /// 뒤에 깔리는 바탕색. 카드 밖에 놓을 때만 준다.
  final Color? track;

  /// 거짓이면 글자 길이만큼만 차지한다.
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final labelStyle = Theme.of(context).textTheme.labelLarge;
    final selectedTone =
        items.where((item) => item.value == value).firstOrNull?.tone ?? tone;
    final (background, foreground, edge) = switch (selectedTone) {
      SegmentTone.plain => (colors.segment, colors.link, colors.segmentEdge),
      SegmentTone.brand => (colors.brand, colors.onBrand, colors.brandEdge),
      SegmentTone.primary => (
        colors.primary,
        colors.onPrimary,
        colors.primaryEdge,
      ),
      SegmentTone.destructive => (
        colors.destructive,
        colors.onDestructive,
        colors.destructiveEdge,
      ),
    };

    Widget cell(SegmentItem<T> item) => Semantics(
      button: true,
      selected: item.value == value,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(item.value),
        child: Container(
          alignment: Alignment.center,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          padding: fullWidth
              ? null
              : const EdgeInsets.symmetric(horizontal: 11),
          decoration: item.value == value
              ? ShapeDecoration(
                  color: background,
                  shape: EdgeBorder(radius: 17, edgeColor: edge, edgeWidth: 2),
                )
              : null,
          child: Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: labelStyle?.copyWith(
              fontSize: fontSize,
              fontWeight: item.value == value
                  ? FontWeight.w700
                  : FontWeight.w600,
              color: item.value == value ? foreground : colors.mutedForeground,
            ),
          ),
        ),
      ),
    );

    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: track ?? colors.muted,
        border: Border.all(color: colors.input),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
        children: [
          for (final item in items)
            fullWidth ? Expanded(child: cell(item)) : cell(item),
        ],
      ),
    );
  }
}
