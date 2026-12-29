import 'package:decimal/decimal.dart';

import '../json/decimal_x.dart';

/// 가격이 [from] 이상일 때 `-`/`+` 버튼이 한 번에 움직이는 폭. 거래소의 주문 가격 단위와 같다.
class PriceStep {
  const PriceStep(this.from, this.step);

  final double from;
  final double step;
}

/// 거래소별 가격 단위 표. 웹 `price-step.ts` 와 같은 값이어야 한다.
class PriceSteps {
  const PriceSteps._();

  /// 100원 이상은 업비트와 빗썸이 같고, 그 아래부터 서로 다르다.
  static const List<PriceStep> _krw = [
    PriceStep(1000000, 1000),
    PriceStep(500000, 500),
    PriceStep(100000, 100),
    PriceStep(50000, 50),
    PriceStep(10000, 10),
    PriceStep(5000, 5),
    PriceStep(100, 1),
  ];

  static const List<PriceStep> upbit = [
    ..._krw,
    PriceStep(10, 0.1),
    PriceStep(1, 0.01),
    PriceStep(0.1, 0.001),
    PriceStep(0.01, 0.0001),
    PriceStep(0.001, 0.00001),
    PriceStep(0.0001, 0.000001),
    PriceStep(0, 0.0000001),
  ];

  static const List<PriceStep> bithumb = [
    ..._krw,
    PriceStep(10, 0.01),
    PriceStep(1, 0.001),
    PriceStep(0, 0.0001),
  ];

  /// 바이낸스의 가격 단위는 코인마다 달라 표로 둘 수 없다. 서버에서 받기 전까지는 1,000 으로 둔다.
  static const List<PriceStep> binance = [PriceStep(0, 1000)];

  /// 가격을 거래소 단위로 한 칸 올리거나(`direction` 1) 내린다(-1). 단위에 안 맞는 가격은 그
  /// 방향으로 가장 가까운 단위 가격에 맞춘다. 더 내리면 0 이 되는 가장 낮은 가격에서는 그대로 둔다.
  static Decimal move(Decimal price, int direction, List<PriceStep> steps) {
    final up = direction > 0;
    for (final band in steps) {
      // 구간이 시작되는 가격에서 내릴 때는 아래 구간의 단위를 쓴다. 1,000,000원의 한 칸 아래는
      // 999,500원이다.
      final from = band.from.dec;
      if (up ? price < from : price <= from) continue;

      final step = band.step.dec;
      final ticks = price / step;
      final next = up ? ticks.floor() + BigInt.one : ticks.ceil() - BigInt.one;
      return next > BigInt.zero ? Decimal.fromBigInt(next) * step : price;
    }
    return price;
  }
}
