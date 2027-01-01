import 'package:decimal/decimal.dart';

import '../../core/json/decimal_x.dart';
import '../../models/portfolio.dart';

/// 보유 종목 하나의 파생값(사양서 §5.1.5). 서버는 평가금액도 손익도 주지 않는다.
class HoldingView {
  HoldingView(this.holding, {double? livePrice})
    : evalAmount =
          (livePrice ?? holding.currentPrice).dec * holding.quantity.dec,
      buyAmount = holding.avgBuyPrice.dec * holding.quantity.dec;

  final HoldingSnapshot holding;
  final Decimal evalAmount;
  final Decimal buyAmount;

  String get symbol => holding.coinSymbol;

  String get name => holding.coinName;

  double get quantity => holding.quantity;

  Decimal get profitLoss => evalAmount - buyAmount;

  /// 비율이다(0.1234 = 12.34%).
  double get profitRate => _rate(profitLoss, buyAmount);
}

/// 자산 요약(사양서 §5.1.3). 계산은 전부 `Decimal` 로 한다 — 8자리 수량 × 원 단위 가격을
/// double 로 누산하면 합계에서 오차가 눈에 보인다(계획서 §4.5.1).
class PortfolioSummary {
  PortfolioSummary._({
    required this.baseCurrency,
    required this.cash,
    required this.totalBuy,
    required this.totalEval,
    required this.holdings,
  });

  /// [livePrices] 에 있는 코인은 응답의 현재가 대신 그 값으로 계산한다.
  factory PortfolioSummary.of(
    MyHoldings source, {
    Map<String, double> livePrices = const {},
  }) {
    final views = [
      for (final holding in source.holdings)
        HoldingView(holding, livePrice: livePrices[holding.coinSymbol]),
    ];
    var totalBuy = Decimal.zero;
    var totalEval = Decimal.zero;
    for (final view in views) {
      totalBuy += view.buyAmount;
      totalEval += view.evalAmount;
    }
    return PortfolioSummary._(
      baseCurrency: source.baseCurrencySymbol,
      cash: source.baseCurrencyBalance.dec,
      totalBuy: totalBuy,
      totalEval: totalEval,
      holdings: views,
    );
  }

  final String baseCurrency;

  /// 기축통화 총 잔고. 미체결 주문에 묶인 금액도 들어 있다.
  final Decimal cash;

  final Decimal totalBuy;
  final Decimal totalEval;
  final List<HoldingView> holdings;

  Decimal get totalAsset => cash + totalEval;

  Decimal get profitLoss => totalEval - totalBuy;

  double get profitRate => _rate(profitLoss, totalBuy);
}

double _rate(Decimal profitLoss, Decimal base) {
  if (base <= Decimal.zero) return 0;
  return (profitLoss / base).toDouble();
}

enum HoldingSortKey {
  evalAmount('평가금액'),
  profitRate('수익률');

  const HoldingSortKey(this.label);

  final String label;
}

List<HoldingView> sortHoldings(
  List<HoldingView> holdings,
  HoldingSortKey key, {
  bool descending = true,
}) {
  final sign = descending ? -1 : 1;
  return [...holdings]..sort(
    (a, b) =>
        sign *
        switch (key) {
          HoldingSortKey.evalAmount => a.evalAmount.compareTo(b.evalAmount),
          HoldingSortKey.profitRate => a.profitRate.compareTo(b.profitRate),
        },
  );
}
