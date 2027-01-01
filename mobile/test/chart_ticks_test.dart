import 'package:flutter_test/flutter_test.dart';
import 'package:trypto/features/market/chart_ticks.dart';
import 'package:trypto/models/enums.dart';

void main() {
  group('가격 눈금', () {
    test('딱 떨어지는 값에만 선다', () {
      expect(priceTicks(57000000, 71000000, 4), [60000000, 65000000, 70000000]);
      expect(priceTicks(98, 207, 5), [100, 150, 200]);
    });

    test('1원 미만에서도 실수 오차가 섞이지 않는다', () {
      expect(priceTicks(0.1, 0.42, 4), [0.1, 0.2, 0.3, 0.4]);
      expect(priceTicks(0.0000121, 0.0000129, 5), [
        0.0000122,
        0.0000124,
        0.0000126,
        0.0000128,
      ]);
    });

    test('폭이 없으면 눈금도 없다', () {
      expect(priceTicks(100, 100, 4), isEmpty);
      expect(priceTicks(100, 200, 0), isEmpty);
    });
  });

  group('시간 눈금', () {
    test('일봉은 달이 바뀌는 자리에 선다', () {
      final days = [
        for (var i = 0; i < 60; i++) DateTime(2026, 10, 20).add(Duration(days: i)),
      ];
      final ticks = timeTicks(days, CandleInterval.day1, 5);

      expect([for (final tick in ticks) tick.label], ['11월', '12월']);
      expect(ticks.first.index, 12);
    });

    test('보이는 구간에 달 경계가 없으면 날짜로 적는다', () {
      final days = [for (var i = 0; i < 12; i++) DateTime(2026, 10, 5 + i)];
      final ticks = timeTicks(days, CandleInterval.day1, 4);

      expect([for (final tick in ticks) tick.label], ['6일', '10일', '14일']);
    });

    test('1분봉은 15분마다 선다', () {
      final minutes = [
        for (var i = 0; i < 45; i++) DateTime(2026, 10, 5, 9, 50 + i),
      ];
      final ticks = timeTicks(minutes, CandleInterval.minute1, 8);

      expect([for (final tick in ticks) tick.label], ['10:00', '10:15', '10:30']);
    });
  });
}
