import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trypto/core/constants/price_step.dart';

/// 업비트·빗썸 주문 창의 `-`/`+` 버튼과 같은 가격으로 움직이는지 본다.
void main() {
  Decimal dec(String value) => Decimal.parse(value);

  /// (가격, 한 칸 아래, 한 칸 위). 구간이 시작되는 가격은 아래와 위의 폭이 다르다.
  void expectMoves(List<PriceStep> steps, List<(String, String, String)> cases) {
    for (final (price, down, up) in cases) {
      expect(
        PriceSteps.move(dec(price), -1, steps),
        dec(down),
        reason: '$price 에서 한 칸 아래',
      );
      expect(
        PriceSteps.move(dec(price), 1, steps),
        dec(up),
        reason: '$price 에서 한 칸 위',
      );
    }
  }

  const shared = [
    ('95000000', '94999000', '95001000'),
    ('1000000', '999500', '1001000'),
    ('500000', '499900', '500500'),
    ('100000', '99950', '100100'),
    ('50000', '49990', '50050'),
    ('10000', '9995', '10010'),
    ('5000', '4999', '5005'),
    ('1322', '1321', '1323'),
  ];

  test('업비트의 구간별 단위를 따른다', () {
    expectMoves(PriceSteps.upbit, [
      ...shared,
      ('100', '99.9', '101'),
      ('10', '9.99', '10.1'),
      ('1', '0.999', '1.01'),
      ('0.1', '0.0999', '0.101'),
      ('0.01', '0.00999', '0.0101'),
      ('0.001', '0.000999', '0.00101'),
      ('0.0001', '0.0000999', '0.000101'),
      ('0.0000101', '0.00001', '0.0000102'),
    ]);
  });

  test('빗썸의 구간별 단위를 따른다', () {
    expectMoves(PriceSteps.bithumb, [
      ...shared,
      ('100', '99.99', '101'),
      ('10', '9.999', '10.01'),
      ('1', '0.9999', '1.001'),
      ('0.0123', '0.0122', '0.0124'),
    ]);
  });

  test('단위에 안 맞는 가격은 누른 방향의 가장 가까운 단위 가격으로 맞춘다', () {
    expectMoves(PriceSteps.upbit, [
      ('95000300', '95000000', '95001000'),
      ('1000300', '1000000', '1001000'),
      ('999800', '999500', '1000000'),
      ('150.7', '150', '151'),
    ]);
  });

  test('가장 낮은 가격에서는 더 내려가지 않는다', () {
    expect(PriceSteps.move(dec('0.0001'), -1, PriceSteps.bithumb), dec('0.0001'));
    expect(PriceSteps.move(dec('0.0000001'), -1, PriceSteps.upbit), dec('0.0000001'));
  });

  group('오르내린 금액', () {
    const steps = [PriceStep(1000000, 1000), PriceStep(0, 1)];

    test('잘린 등락률로 되짚은 전일 종가를 가격 단위로 맞춘다', () {
      // 전일 종가 64,480,000 → 0.01229838…
      expect(PriceSteps.change(65273000, 0.01229838, steps), 793000);
      expect(PriceSteps.change(3120000, -0.02347417, steps), -75000);
    });

    test('시세가 없으면 0 이다', () {
      expect(PriceSteps.change(0, 0.01, steps), 0);
      expect(PriceSteps.change(100, -1, steps), 0);
    });
  });
}
