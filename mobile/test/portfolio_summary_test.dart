import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:trypto/core/widgets/coin_tone.dart';
import 'package:trypto/features/portfolio/donut.dart';
import 'package:trypto/features/portfolio/portfolio_summary.dart';
import 'package:trypto/models/portfolio.dart';

HoldingSnapshot _holding(
  String symbol, {
  required double quantity,
  required double avgBuyPrice,
  required double currentPrice,
}) => HoldingSnapshot(
  coinId: symbol.hashCode,
  coinSymbol: symbol,
  coinName: symbol,
  quantity: quantity,
  avgBuyPrice: avgBuyPrice,
  currentPrice: currentPrice,
);

MyHoldings _my(List<HoldingSnapshot> holdings, {double cash = 0}) => MyHoldings(
  exchangeId: 1,
  baseCurrencyBalance: cash,
  baseCurrencySymbol: 'KRW',
  holdings: holdings,
);

void main() {
  group('PortfolioSummary', () {
    test('서버가 주지 않는 합계를 holdings 로 계산한다', () {
      final summary = PortfolioSummary.of(
        _my([
          _holding('BTC', quantity: 0.5, avgBuyPrice: 100, currentPrice: 200),
          _holding('ETH', quantity: 2, avgBuyPrice: 50, currentPrice: 25),
        ], cash: 1000),
      );

      expect(summary.totalBuy.toDouble(), 150); // 0.5×100 + 2×50
      expect(summary.totalEval.toDouble(), 150); // 0.5×200 + 2×25
      expect(summary.totalAsset.toDouble(), 1150);
      expect(summary.profitLoss.toDouble(), 0);
      expect(summary.profitRate, 0);
    });

    test('수익률은 비율이다', () {
      final summary = PortfolioSummary.of(
        _my([
          _holding('BTC', quantity: 1, avgBuyPrice: 1000, currentPrice: 1250),
        ]),
      );

      expect(summary.profitLoss.toDouble(), 250);
      expect(summary.profitRate, closeTo(0.25, 1e-9));
      expect(summary.holdings.single.profitRate, closeTo(0.25, 1e-9));
    });

    test('실시간 시세가 온 코인만 그 가격으로 계산한다', () {
      final summary = PortfolioSummary.of(
        _my([
          _holding('BTC', quantity: 2, avgBuyPrice: 100, currentPrice: 100),
          _holding('ETH', quantity: 1, avgBuyPrice: 50, currentPrice: 40),
        ], cash: 10),
        livePrices: {'BTC': 150, 'DOGE': 1},
      );

      expect(summary.totalEval.toDouble(), 340); // 2×150 + 1×40
      expect(summary.totalBuy.toDouble(), 250);
      expect(summary.totalAsset.toDouble(), 350);
    });

    test('매수금액이 0이면 수익률은 0이다 (0으로 나누지 않는다)', () {
      final summary = PortfolioSummary.of(_my([], cash: 500));

      expect(summary.totalBuy.toDouble(), 0);
      expect(summary.profitRate, 0);
      expect(summary.totalAsset.toDouble(), 500);
    });

    test('8자리 수량 × 원 단위 가격을 Decimal 로 누산한다', () {
      final summary = PortfolioSummary.of(
        _my([
          for (var i = 0; i < 3; i++)
            _holding(
              'C$i',
              quantity: 0.1,
              avgBuyPrice: 0.1,
              currentPrice: 0.1,
            ),
        ]),
      );

      // double 로 누산하면 0.030000000000000002 가 된다.
      expect(summary.totalEval.toString(), '0.03');
    });
  });

  group('sortHoldings', () {
    final holdings = [
      HoldingView(
        _holding('AAA', quantity: 1, avgBuyPrice: 10, currentPrice: 30),
      ),
      HoldingView(
        _holding('BBB', quantity: 1, avgBuyPrice: 10, currentPrice: 5),
      ),
      HoldingView(
        _holding('CCC', quantity: 1, avgBuyPrice: 10, currentPrice: 20),
      ),
    ];

    test('기본은 평가금액 내림차순이다', () {
      final sorted = sortHoldings(holdings, HoldingSortKey.evalAmount);

      expect([for (final h in sorted) h.symbol], ['AAA', 'CCC', 'BBB']);
    });

    test('수익률 오름차순', () {
      final sorted = sortHoldings(
        holdings,
        HoldingSortKey.profitRate,
        descending: false,
      );

      expect([for (final h in sorted) h.symbol], ['BBB', 'CCC', 'AAA']);
    });

    test('원본 목록을 뒤집지 않는다', () {
      sortHoldings(holdings, HoldingSortKey.evalAmount);

      expect([for (final h in holdings) h.symbol], ['AAA', 'BBB', 'CCC']);
    });
  });

  group('buildDonutSlices', () {
    test('총자산이 0이면 조각이 없다', () {
      expect(buildDonutSlices(PortfolioSummary.of(_my([]))), isEmpty);
    });

    test('현금만 있으면 현금 한 조각이 100% 다', () {
      final slices = buildDonutSlices(
        PortfolioSummary.of(_my([], cash: 1000)),
      );

      expect(slices, hasLength(1));
      expect(slices.single.label, 'KRW');
      expect(slices.single.ratio, 1);
    });

    test('현금이 맨 앞, 코인은 평가금액 내림차순이다', () {
      final slices = buildDonutSlices(
        PortfolioSummary.of(
          _my([
            _holding('ETH', quantity: 1, avgBuyPrice: 1, currentPrice: 200),
            _holding('BTC', quantity: 1, avgBuyPrice: 1, currentPrice: 700),
          ], cash: 100),
        ),
      );

      expect([for (final s in slices) s.label], ['KRW', 'BTC', 'ETH']);
      expect(slices[1].ratio, closeTo(0.7, 1e-9));
      expect(slices[0].tone, isNull);
      expect(slices[1].tone, CoinTone.yellow); // BTC 의 색
    });

    test('현금이 0이면 현금 조각을 생략한다', () {
      final slices = buildDonutSlices(
        PortfolioSummary.of(
          _my([
            _holding('BTC', quantity: 1, avgBuyPrice: 1, currentPrice: 100),
          ]),
        ),
      );

      expect([for (final s in slices) s.label], ['BTC']);
    });

    test('평가금액이 0인 코인은 조각이 되지 않는다', () {
      final slices = buildDonutSlices(
        PortfolioSummary.of(
          _my([
            _holding('BTC', quantity: 1, avgBuyPrice: 1, currentPrice: 100),
            _holding('DUST', quantity: 0, avgBuyPrice: 1, currentPrice: 100),
          ]),
        ),
      );

      expect([for (final s in slices) s.label], ['BTC']);
    });

    test('코인이 7개 이상이면 상위 5개 + 기타로 접는다', () {
      final slices = buildDonutSlices(
        PortfolioSummary.of(
          _my([
            for (var i = 1; i <= 8; i++)
              _holding(
                'C$i',
                quantity: 1,
                avgBuyPrice: 1,
                currentPrice: i * 10,
              ),
          ]),
        ),
      );

      expect([for (final s in slices) s.label], [
        'C8',
        'C7',
        'C6',
        'C5',
        'C4',
        '기타',
      ]);
      // 나머지 C3·C2·C1 의 합
      expect(slices.last.value, 60);
      expect(
        slices.fold<double>(0, (sum, s) => sum + s.ratio),
        closeTo(1, 1e-9),
      );
    });

    test('코인이 정확히 6개면 접지 않는다', () {
      final slices = buildDonutSlices(
        PortfolioSummary.of(
          _my([
            for (var i = 1; i <= 6; i++)
              _holding(
                'C$i',
                quantity: 1,
                avgBuyPrice: 1,
                currentPrice: i * 10,
              ),
          ]),
        ),
      );

      expect(slices, hasLength(6));
      expect(slices.map((s) => s.label), isNot(contains('기타')));
    });
  });

  group('assignCoinTones', () {
    test('색이 겹치면 널리 알려진 코인이 제 색을 갖고 나머지는 남는 색을 받는다', () {
      // HOME 의 색은 노랑이라 BTC 와 겹친다.
      expect(coinToneOf('HOME'), CoinTone.yellow);

      final tones = assignCoinTones(['HOME', 'BTC', 'XRP', 'ETH', 'SOL']);

      expect(tones['BTC'], CoinTone.yellow);
      expect(tones['HOME'], CoinTone.blue);
      expect(tones.values.toSet(), hasLength(5));
    });

    test('순서가 바뀌어도 같은 색을 준다', () {
      expect(
        assignCoinTones(['AAA', 'EEE', 'BTC']),
        assignCoinTones(['BTC', 'EEE', 'AAA']),
      );
    });

    test('코인이 색보다 많으면 못 받은 코인은 빠진다', () {
      expect(assignCoinTones([for (var i = 0; i < 6; i++) 'C$i']), hasLength(5));
    });
  });

  group('donutSlicePath', () {
    const center = Offset(124, 123);

    test('첫 조각은 12시에서 시계 방향으로 놓인다', () {
      final path = donutSlicePath(0, 0.25);

      expect(path.contains(center + const Offset(70, -70)), isTrue);
      expect(path.contains(center + const Offset(-70, -70)), isFalse);
      expect(path.contains(center + const Offset(70, 70)), isFalse);
      expect(path.contains(center), isFalse);
    });

    test('반 바퀴가 넘는 조각과 통째로 한 조각인 고리도 가운데가 비어 있다', () {
      for (final path in [donutSlicePath(0.1, 0.8), donutSlicePath(0, 1)]) {
        expect(path.contains(center + const Offset(0, 100)), isTrue);
        expect(path.contains(center), isFalse);
      }
    });

    test('아주 얇은 조각도 고리 안에 그려진다', () {
      for (final ratio in [0.00001, 0.001, 0.01, 0.03]) {
        final bounds = donutSlicePath(0.3, ratio).getBounds();

        expect(bounds.isFinite, isTrue);
        expect(
          const Rect.fromLTRB(4, 3, 244, 243).expandToInclude(bounds),
          const Rect.fromLTRB(4, 3, 244, 243),
        );
      }
    });
  });
}
