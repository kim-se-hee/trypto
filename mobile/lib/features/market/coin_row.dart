import 'package:flutter/material.dart';

import '../../core/format/formatters.dart';
import '../../core/realtime/ticker_store.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/coin_icon.dart';
import '../../core/widgets/numeric_text.dart';
import '../../core/widgets/profit_badge.dart';

/// `ListView.builder(itemExtent:)` 의 고정 행 높이. 자식을 측정하지 않으므로 스크롤 중 위치
/// 계산이 O(1) 이다(계획서 §4.2.5).
const double kCoinRowHeight = 57;

/// 행 안쪽 좌우 여백. 표 제목 줄도 같은 값을 써야 글자 끝이 맞는다.
const EdgeInsets kCoinRowPadding = EdgeInsets.symmetric(horizontal: 10);

/// 이름 · 현재가 · 전일대비 · 거래대금 칸의 너비 비율.
abstract final class CoinColumns {
  static const name = 33;
  static const price = 27;
  static const change = 23;
  static const volume = 17;
}

/// 행 3분할(계획서 §4.2.5-3).
///
/// ① 아이콘·이름은 [ValueListenableBuilder] **바깥**이다 — 목록 수명 동안 한 번만 빌드된다.
/// ② 숫자 3개는 [RowNotifier] 를 구독한다.
/// ③ 플래시 테두리는 [FlashNotifier] 를 구독한다. 테두리 깜빡임이 숫자의 레이아웃을 다시
///    돌리지 않는다.
///
/// 행에 `key` 를 주지 않는다(호출부). sliver 자식은 index 슬롯으로 매칭되므로, 키가 있으면
/// 재정렬 시 `canUpdate == false` 가 되어 Element·State·RenderObject 가 전부 재생성된다.
class CoinRow extends StatelessWidget {
  const CoinRow({
    super.key,
    required this.symbol,
    required this.name,
    required this.row,
    required this.flash,
    required this.baseCurrency,
    this.onTap,
  });

  final String symbol;
  final String name;
  final RowNotifier row;
  final FlashNotifier flash;
  final String baseCurrency;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: kCoinRowHeight,
        padding: kCoinRowPadding,
        child: Row(
          children: [
            Expanded(
              flex: CoinColumns.name,
              child: Row(
                children: [
                  // 아주 좁은 폰에서는 이름이 잘리지 않게 아이콘을 뺀다.
                  if (MediaQuery.sizeOf(context).width >= 340) ...[
                    CoinIcon(symbol: symbol, size: 34),
                    const SizedBox(width: 9),
                  ],
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          symbol,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: context.tryptoColors.subtleForeground,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // 남은 칸을 꽉 채우므로 폭이 늘 같다. 가격 글자의 길이가 바뀌어도 이 경계에서
            // 리레이아웃이 멈춘다(계획서 §4.2.5-4).
            Expanded(
              flex: CoinColumns.price + CoinColumns.change + CoinColumns.volume,
              child: RepaintBoundary(
                child: ValueListenableBuilder<CoinRowState>(
                  valueListenable: row,
                  builder: (context, state, child) => CoinNumbers(
                    price: state.price,
                    changeRate: state.changeRate,
                    volume: state.volume,
                    baseCurrency: baseCurrency,
                    flash: flash,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 시세가 바뀐 **현재가 숫자에만** 잠깐 얇은 테두리를 두른다(업비트 방식). 테두리는 숫자 밖에
/// 겹쳐 그리므로 깜빡여도 레이아웃이 흔들리지 않는다. 페이드하지 않는다(사양서 §3.3.3).
class _PriceFlash extends StatelessWidget {
  const _PriceFlash({required this.flash, required this.child});

  final FlashNotifier flash;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          left: -4,
          right: -4,
          top: -5,
          bottom: -5,
          child: ValueListenableBuilder<FlashDir?>(
            valueListenable: flash,
            builder: (context, dir, child) {
              final color = switch (dir) {
                null => null,
                FlashDir.up => colors.positive,
                FlashDir.down => colors.negative,
                FlashDir.same => colors.flashNeutral,
              };
              if (color == null) return const SizedBox.shrink();
              return DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: color),
                  borderRadius: BorderRadius.circular(8),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 숫자 3개만 그린다. 티커가 바꾸는 것은 이 묶음뿐이다.
class CoinNumbers extends StatelessWidget {
  const CoinNumbers({
    super.key,
    required this.price,
    required this.changeRate,
    required this.volume,
    required this.baseCurrency,
    required this.flash,
  });

  final double price;
  final double changeRate;
  final double volume;
  final String baseCurrency;
  final FlashNotifier flash;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    // 시세를 아직 받지 못한 코인이 있다(사양서 §4.2.1).
    final unpriced = price <= 0;
    final blank = NumericText('-', color: colors.mutedForeground);

    Widget cell(int flex, Widget child) => Expanded(
      flex: flex,
      child: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(left: 4),
        // 좁은 폰에서는 억 단위 가격이 칸보다 길다. 잘라내지 않고 조금 줄여 담는다.
        child: FittedBox(fit: BoxFit.scaleDown, child: child),
      ),
    );

    return Row(
      children: [
        cell(
          CoinColumns.price,
          unpriced
              ? blank
              : _PriceFlash(
                  flash: flash,
                  child: NumericText(
                    formatPrice(price, baseCurrency),
                    weight: FontWeight.w700,
                    color: colors.foreground,
                  ),
                ),
        ),
        cell(
          CoinColumns.change,
          unpriced
              ? blank
              : ProfitBadge(
                  value: changeRate,
                  text: formatChangeRate(changeRate),
                ),
        ),
        cell(
          CoinColumns.volume,
          volume <= 0
              ? blank
              : NumericText(
                  formatVolume(volume, baseCurrency),
                  size: 12.5,
                  weight: FontWeight.w500,
                  color: colors.mutedForeground,
                ),
        ),
      ],
    );
  }
}
