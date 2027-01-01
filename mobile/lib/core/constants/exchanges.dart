import 'order_policy.dart';
import 'price_step.dart';

/// 거래소 상수의 단일 출처(사양서 R7).
///
/// 거래소 목록 조회 API 가 없다. `id` 는 서버 `seed-data.sql` 의 삽입 순서로 정해진 값이며
/// REST 경로(`/api/exchanges/{id}/coins`), STOMP 토픽(`/topic/tickers.{id}`),
/// 지갑 매핑(`wallet.exchangeId`), 긴급 자금 요청이 전부 이 값을 그대로 쓴다.
class Exchange {
  const Exchange({
    required this.id,
    required this.key,
    required this.name,
    required this.baseCurrency,
    required this.feeRate,
    required this.priceSteps,
    required this.candleCode,
    this.candleTzOffsetMinutes = 0,
  });

  final int id;

  /// 라우트 쿼리 `?exchange=upbit` 에 실리는 값.
  final String key;

  final String name;
  final String baseCurrency;

  /// 서버 `exchange_market.fee_rate`. 표시용 예상 수수료는 `주문총액 × feeRate` 다.
  final double feeRate;

  /// 지정가 `-`/`+` 버튼의 가격 단위 표. 바이낸스는 코인마다 단위가 달라 비워 두고, 코인 목록의
  /// `tickSize` 를 쓴다.
  final List<PriceStep> priceSteps;

  /// 코인만의 단위([tickSize])가 있으면 그것을, 없으면 거래소의 가격 단위 표를 쓴다.
  List<PriceStep> priceStepsFor(double? tickSize) =>
      tickSize == null ? priceSteps : [PriceStep(0, tickSize)];

  /// 캔들 API 만 id 가 아니라 대문자 코드를 받는다.
  final String candleCode;

  /// 캔들 봉 경계를 자르는 거래소 기준 시간대의 오프셋(분). 서버 `CandleQueryAdapter.candleZone`
  /// 과 같다 — 빗썸만 KST(+540)이고 업비트·바이낸스는 UTC(0)다. 단말 로컬 시각으로 자르면
  /// 서버 진행봉과 실시간 봉이 다른 자리에 떨어져 봉이 둘로 갈라진다.
  final int candleTzOffsetMinutes;

  double get minOrderAmount => OrderPolicy.minAmount(baseCurrency);

  double? get maxOrderAmount => OrderPolicy.maxAmount(baseCurrency);
}

class ExchangeIds {
  const ExchangeIds._();

  static const int upbit = 1;
  static const int bithumb = 2;
  static const int binance = 3;

  static const List<Exchange> all = [
    Exchange(
      id: upbit,
      key: 'upbit',
      name: '업비트',
      baseCurrency: 'KRW',
      feeRate: 0.0005,
      priceSteps: PriceSteps.upbit,
      candleCode: 'UPBIT',
      candleTzOffsetMinutes: 0,
    ),
    Exchange(
      id: bithumb,
      key: 'bithumb',
      name: '빗썸',
      baseCurrency: 'KRW',
      feeRate: 0.0025,
      priceSteps: PriceSteps.bithumb,
      candleCode: 'BITHUMB',
      candleTzOffsetMinutes: 9 * 60,
    ),
    Exchange(
      id: binance,
      key: 'binance',
      name: '바이낸스',
      baseCurrency: 'USDT',
      feeRate: 0.001,
      priceSteps: [],
      candleCode: 'BINANCE',
      candleTzOffsetMinutes: 0,
    ),
  ];

  /// 서버가 준 `exchangeId` 는 이 표에 없을 수 있다(거래소가 추가되는 경우).
  /// 표시 계층이 직접 처리하도록 null 을 돌려준다.
  static Exchange? byId(int id) {
    for (final exchange in all) {
      if (exchange.id == id) return exchange;
    }
    return null;
  }

  /// 라우트 쿼리에서 오는 값이라 무엇이든 들어올 수 있다. 알 수 없으면 첫 거래소로 떨어진다.
  static Exchange byKey(String? key) {
    for (final exchange in all) {
      if (exchange.key == key) return exchange;
    }
    return all.first;
  }

  /// 캔들 API 코드로 봉 경계 오프셋(분)을 찾는다. 표에 없는 거래소는 UTC 로 본다(웹
  /// `candleTzOffsetMinutes` 와 같다).
  static int candleTzOffsetMinutes(String candleCode) =>
      byCandleCode(candleCode)?.candleTzOffsetMinutes ?? 0;

  static Exchange? byCandleCode(String candleCode) {
    for (final exchange in all) {
      if (exchange.candleCode == candleCode) return exchange;
    }
    return null;
  }
}
