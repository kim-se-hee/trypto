import 'package:flutter_test/flutter_test.dart';
import 'package:trypto/features/regret/regret_chart_scale.dart';

List<String> _labels(List<double> values) =>
    valueScale([values]).ticks.map((tick) => tick.label).toList();

void main() {
  group('valueScale', () {
    test('딱 떨어지는 금액에만 눈금을 세운다', () {
      expect(_labels([14800000, 20300000]), [
        '1,500만',
        '1,600만',
        '1,700만',
        '1,800만',
        '1,900만',
        '2,000만',
      ]);
    });

    test('모든 선이 위아래로 여유 있게 들어간다', () {
      final scale = valueScale([
        [100, 200],
        [50, 150],
      ]);
      expect(scale.min, 38);
      expect(scale.max, 212);
    });

    test('자산이 거의 그대로면 축의 폭을 자산의 1% 아래로 좁히지 않는다', () {
      final scale = valueScale([
        [9998700, 10000000],
      ]);
      expect(scale.max - scale.min, greaterThan(100000));
      expect(scale.ticks.map((tick) => tick.label), [
        '996만',
        '998만',
        '1,000만',
        '1,002만',
        '1,004만',
      ]);
    });

    test('자산이 0 이어도 축을 세운다', () {
      final scale = valueScale([
        [0, 0],
      ]);
      expect(scale.min, 0);
      expect(scale.max, 1);
    });
  });

  group('axisLabel', () {
    test('이웃한 눈금이 같은 글자가 되지 않게 소수를 적는다', () {
      expect(axisLabel(10001000, 1000), '1,000.1만');
      expect(axisLabel(102000000, 2000000), '1.02억');
      expect(axisLabel(100000000, 20000000), '1억');
      expect(axisLabel(900, 100), '900');
    });
  });

  group('lostBand', () {
    test('지켰을 때가 실제보다 많은 만큼만 두께가 생긴다', () {
      final band = lostBand([10, 10], [10, 12]);
      expect(band.map((point) => point.top - point.bottom), [0, 2]);
    });

    test('두 선이 만나는 자리에서 끊고, 이득이었던 구간은 비운다', () {
      final band = lostBand([10, 10, 10], [12, 8, 8]);
      expect(band, [
        (index: 0.0, top: 12.0, bottom: 10.0),
        (index: 0.5, top: 10.0, bottom: 10.0),
        (index: 1.0, top: 10.0, bottom: 10.0),
        (index: 2.0, top: 10.0, bottom: 10.0),
      ]);
    });
  });

  group('dateTicks', () {
    test('닷새까지는 날마다, 길어질수록 성기게 적는다', () {
      expect(dateTicks(2), [0, 1]);
      expect(dateTicks(5), [0, 1, 2, 3, 4]);
      expect(dateTicks(7), [0, 2, 4, 6]);
      expect(dateTicks(8), [0, 2, 4, 6]);
      expect(dateTicks(61), [0, 28, 56]);
      expect(dateTicks(420), [0, 120, 240, 360]);
    });

    test('마지막 날은 앞 날짜와 떨어졌을 때만 적는다', () {
      expect(dateTicks(28), [0, 14, 27]);
      expect(dateTicks(60), [0, 14, 28, 42, 56]);
    });
  });
}
