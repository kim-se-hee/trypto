import 'dart:math' as math;

import 'package:decimal/decimal.dart';
import 'package:flutter/painting.dart';

import '../../core/widgets/coin_tone.dart';
import 'portfolio_summary.dart';

/// 여섯 개까지는 코인을 그대로 늘어놓고, 그보다 많으면 큰 다섯 개만 남기고 접는다.
const int _maxCoins = 6;

enum SliceKind { cash, coin, rest }

/// 도넛 차트의 조각. 웹 `donut.ts` 와 같은 규칙이다.
class DonutSlice {
  const DonutSlice({
    required this.kind,
    required this.label,
    required this.name,
    required this.value,
    required this.ratio,
    this.tone,
  });

  final SliceKind kind;

  /// 범례에 적는 짧은 이름.
  final String label;

  /// 고르면 가운데에 적는 이름.
  final String name;
  final double value;

  /// 0~1. 총 보유자산 대비 비중이다.
  final double ratio;

  /// 코인의 색. 색이 모자라 못 받은 코인과 코인이 아닌 조각은 null 이다.
  final CoinTone? tone;
}

/// 기축통화가 맨 앞이고 코인은 평가금액이 큰 순서다. 가진 것이 없으면 조각도 없다.
List<DonutSlice> buildDonutSlices(PortfolioSummary summary) {
  final total = summary.totalAsset.toDouble();
  if (total <= 0) return const [];

  final coins = [
    for (final holding in summary.holdings)
      if (holding.evalAmount > Decimal.zero) holding,
  ]..sort((a, b) => b.evalAmount.compareTo(a.evalAmount));
  final shown = coins.length > _maxCoins
      ? coins.sublist(0, _maxCoins - 1)
      : coins;
  final tones = assignCoinTones([for (final coin in shown) coin.symbol]);

  final cash = summary.cash.toDouble();
  final rest = coins
      .skip(shown.length)
      .fold(Decimal.zero, (sum, coin) => sum + coin.evalAmount)
      .toDouble();

  return [
    if (cash > 0)
      DonutSlice(
        kind: SliceKind.cash,
        label: summary.baseCurrency,
        name: '보유 ${summary.baseCurrency}',
        value: cash,
        ratio: cash / total,
      ),
    for (final coin in shown)
      DonutSlice(
        kind: SliceKind.coin,
        label: coin.symbol,
        name: coin.name,
        value: coin.evalAmount.toDouble(),
        ratio: coin.evalAmount.toDouble() / total,
        tone: tones[coin.symbol],
      ),
    if (rest > 0)
      DonutSlice(
        kind: SliceKind.rest,
        label: '기타',
        name: '기타',
        value: rest,
        ratio: rest / total,
      ),
  ];
}

/// 도넛 차트의 크기. 아래 7 은 두께다.
const Size kDonutSize = Size(248, 249);

const Offset _center = Offset(124, 123);
const double _outer = 119;
const double _inner = 80;
const double _corner = 8;

/// 조각 한쪽 끝에 비워 두는 각도(라디안).
const double _gap = 0.0171;

const double _full = math.pi * 2;

/// 12시를 0 으로 두고 시계 방향으로 잰 각도의 점.
Offset _point(double radius, double angle) =>
    _center + Offset(radius * math.sin(angle), -radius * math.cos(angle));

/// 모서리가 둥근 고리 조각. [start] 와 [ratio] 는 한 바퀴를 1 로 본 값이다.
Path donutSlicePath(double start, double ratio) {
  if (ratio >= 0.9999) {
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: _center, radius: _outer))
      ..addOval(Rect.fromCircle(center: _center, radius: _inner));
  }

  // 아주 얇은 조각은 빈틈과 둥근 모서리가 조각보다 커지지 않게 함께 줄인다.
  final gap = math.min(_gap, ratio * _full / 4);
  final from = start * _full + gap;
  final to = (start + ratio) * _full - gap;
  final half = math.sin(math.min((to - from) / 2, math.pi / 2));
  final outerCorner = math.min(_corner, _outer * half / (1 + half));
  final innerCorner = half < 1
      ? math.min(_corner, _inner * half / (1 - half))
      : _corner;

  final outerTurn = math.asin(outerCorner / (_outer - outerCorner));
  final innerTurn = math.asin(innerCorner / (_inner + innerCorner));
  double edge(double radius, double corner) =>
      math.sqrt(radius * radius - corner * corner);
  final outerEdge = edge(_outer - outerCorner, outerCorner);
  final innerEdge = edge(_inner + innerCorner, innerCorner);

  final start0 = _point(outerEdge, from);
  final innerEnd = _point(innerEdge, to);
  return Path()
    ..moveTo(start0.dx, start0.dy)
    ..arcToPoint(
      _point(_outer, from + outerTurn),
      radius: Radius.circular(outerCorner),
    )
    ..arcToPoint(
      _point(_outer, to - outerTurn),
      radius: const Radius.circular(_outer),
      largeArc: to - from - outerTurn * 2 > math.pi,
    )
    ..arcToPoint(_point(outerEdge, to), radius: Radius.circular(outerCorner))
    ..lineTo(innerEnd.dx, innerEnd.dy)
    ..arcToPoint(
      _point(_inner, to - innerTurn),
      radius: Radius.circular(innerCorner),
    )
    ..arcToPoint(
      _point(_inner, from + innerTurn),
      radius: const Radius.circular(_inner),
      largeArc: to - from - innerTurn * 2 > math.pi,
      clockwise: false,
    )
    ..arcToPoint(_point(innerEdge, from), radius: Radius.circular(innerCorner))
    ..close();
}
