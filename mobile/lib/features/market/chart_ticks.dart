import 'dart:math' as math;

import '../../models/enums.dart';

/// 60,000,000 · 70,000,000 처럼 딱 떨어지는 가격에만 눈금을 세운다. 웹 `chart-ticks.ts` 와 같다.
List<double> priceTicks(double min, double max, int maxCount) {
  final range = max - min;
  if (range <= 0 || maxCount < 1) return const [];

  final rough = range / maxCount;
  final unit = math.pow(10, (math.log(rough) / math.ln10).floor()).toDouble();
  final ratio = const [1, 2, 5]
      .where((ratio) => ratio * unit >= rough)
      .firstOrNull;
  final step = (ratio ?? 10) * unit;

  // step 을 거듭 더하면 0.1 + 0.2 처럼 실수 오차가 쌓인다. 곱한 뒤 유효숫자를 맞춘다.
  return [
    for (var i = (min / step).ceil(); i <= (max / step).floor(); i++)
      double.parse((i * step).toStringAsPrecision(12)),
  ];
}

class TimeTick {
  const TimeTick(this.index, this.label);

  final int index;
  final String label;
}

/// [bucket] 이 직전 봉과 달라지는 자리에 눈금을 세운다.
class _TickLevel {
  const _TickLevel(this.bucket, this.label);

  final int Function(DateTime time) bucket;
  final String Function(DateTime time) label;
}

String _two(int value) => value.toString().padLeft(2, '0');

_TickLevel _minutes(int size) => _TickLevel(
  (time) => time.millisecondsSinceEpoch ~/ (size * 60000),
  (time) => '${_two(time.hour)}:${_two(time.minute)}',
);

final _day = _TickLevel(
  (time) => time.year * 400 + time.month * 32 + time.day,
  (time) => '${time.day}일',
);
final _month = _TickLevel(
  (time) => time.year * 12 + time.month,
  (time) => '${time.month}월',
);
final _year = _TickLevel((time) => time.year, (time) => '${time.year}년');

/// 앞쪽이 굵은 단위다. 보이는 구간에 굵은 경계가 하나도 없을 만큼 확대했을 때만 다음 단위를 쓴다.
List<_TickLevel> _levelsOf(CandleInterval interval) => switch (interval) {
  CandleInterval.minute1 => [_minutes(15), _minutes(5), _minutes(1)],
  CandleInterval.hour1 => [_day, _minutes(180), _minutes(60)],
  CandleInterval.hour4 => [_day],
  CandleInterval.day1 || CandleInterval.week1 => [_month, _day],
  CandleInterval.month1 => [_year, _month],
};

/// 시간 눈금. 글자가 겹치지 않도록 눈금 사이를 봉 [minGap] 개 이상 띄운다.
List<TimeTick> timeTicks(
  List<DateTime> times,
  CandleInterval interval,
  int minGap,
) {
  // 봉 시각은 UTC 로 들고 다닌다. 로컬 변환은 표시하는 자리에서만 한다.
  final local = [for (final time in times) time.toLocal()];

  for (final level in _levelsOf(interval)) {
    final ticks = <TimeTick>[];
    for (var i = 1; i < local.length; i++) {
      if (level.bucket(local[i]) == level.bucket(local[i - 1])) continue;
      if (ticks.isNotEmpty && i - ticks.last.index < minGap) continue;
      ticks.add(TimeTick(i, level.label(local[i])));
    }
    if (ticks.isNotEmpty) return ticks;
  }
  return const [];
}
