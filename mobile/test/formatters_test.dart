import 'package:flutter_test/flutter_test.dart';
import 'package:trypto/core/format/formatters.dart';

/// 사양서 §8.5 의 입출력 표를 그대로 케이스로 옮긴 것이다.
/// 웹과 한 글자라도 달라지면 여기서 걸린다.
void main() {
  group('formatKRW (§8.5.1)', () {
    const cases = <(double, String)>[
      (0, '0원'),
      (1234, '1,234원'),
      (9999, '9,999원'),
      (10000, '1만원'),
      (15000, '2만원'), // 1.5 를 반올림하므로 2
      (12345678, '1,235만원'),
      (99999999, '1억원'), // 만 자리가 10,000 으로 반올림되어 1억으로 올라간다
      (100000000, '1억원'),
      (123456789, '1억 2,346만원'),
      (199999900, '2억원'), // '1억 10,000만원' 이 나오면 안 된다
      (999999999, '10억원'),
      (1000000000, '10억원'),
      (-50000, '-5만원'),
    ];
    for (final (input, expected) in cases) {
      test('$input → $expected', () => expect(formatKRW(input), expected));
    }
  });

  group('formatKRWCompact (§8.5.2)', () {
    const cases = <(double, String)>[
      (0, '0'),
      (1234, '1,234'),
      (1234.5678, '1,234.568'), // 소수 3자리까지
      (-1234, '-1,234'),
      (10000, '1만'),
      (100000000, '1억'),
      (123456789, '1억 2,346만'),
    ];
    for (final (input, expected) in cases) {
      test(
        '$input → $expected',
        () => expect(formatKRWCompact(input), expected),
      );
    }
  });

  group('formatCurrency (§8.5.3)', () {
    const cases = <(double, String, String)>[
      (1234.5, 'USDT', r'$1,234.50'),
      (0, 'USDT', r'$0.00'),
      (-12.345, 'USDT', r'$-12.35'), // 달러 기호 뒤에 마이너스가 온다
      (123456789, 'KRW', '123,456,789원'), // 축약하지 않고 원 단위 전액
      (123456789, 'SOL', '123,456,789원'), // SOL 도 원화 분기로 떨어진다
    ];
    for (final (value, currency, expected) in cases) {
      test(
        '($value, $currency) → $expected',
        () => expect(formatCurrency(value, currency), expected),
      );
    }
  });

  group('formatCurrencyCompact (§8.5.4)', () {
    const cases = <(double, String, String)>[
      (1234.5, 'USDT', r'$1,234.50'),
      (123456789, 'KRW', '123,456,789'), // 축약하지 않고 원 단위 전액
      (1234, 'KRW', '1,234'),
    ];
    for (final (value, currency, expected) in cases) {
      test(
        '($value, $currency) → $expected',
        () => expect(formatCurrencyCompact(value, currency), expected),
      );
    }
  });

  group('formatCurrencyShort', () {
    const cases = <(double, String, String)>[
      (99999999, 'KRW', '1억'),
      (123456789, 'KRW', '1억2,346만'), // 억과 만 사이에 공백이 없다
      (8500.5, 'KRW', '8,501'), // 1만 미만은 반올림한 정수만
      (-1234567, 'KRW', '-123만'),
      (1234567, 'USDT', r'$1.2M'),
      (12345, 'USDT', r'$12.3K'),
      (-1234567, 'USDT', r'-$1.2M'), // 부호가 달러 기호 앞에 온다
      (12.345, 'USDT', r'$12.35'),
    ];
    for (final (value, currency, expected) in cases) {
      test(
        '($value, $currency) → $expected',
        () => expect(formatCurrencyShort(value, currency), expected),
      );
    }
  });

  group('formatFiatEstimate (§8.5.5)', () {
    const cases = <(double, String, String)>[
      (1234.5, 'USDT', r'≈ $1,234.50'),
      (52340000, 'KRW', '≈ 52,340,000원'),
    ];
    for (final (value, currency, expected) in cases) {
      test(
        '($value, $currency) → $expected',
        () => expect(formatFiatEstimate(value, currency), expected),
      );
    }
  });

  group('formatQuantity (§8.5.6)', () {
    const cases = <(double, String)>[
      (1234567.89, '1,234,567'),
      (1234.5, '1,234.50'),
      (1.5, '1.5000'),
      (12.345678, '12.3456'),
      (0.5, '0.5000'),
      (16.00925306, '16.0092'),
      (0.000012345678, '0.00001234'),
      (0, '0.0000'),
      (-5, '-5.0000'), // 음수는 마지막 분기로 떨어진다
    ];
    for (final (input, expected) in cases) {
      test('$input → $expected', () => expect(formatQuantity(input), expected));
    }
  });

  test('formatQuantityTrimmed 는 끝에 붙는 0 을 뺀다', () {
    expect(formatQuantityTrimmed(14.5), '14.5');
    expect(formatQuantityTrimmed(0.0612), '0.0612');
    expect(formatQuantityTrimmed(1850), '1,850');
    expect(formatQuantityTrimmed(0.00000001), '0.00000001');
  });

  test('formatQuantityShort 는 큰 수일수록 소수를 줄이고 내림한다', () {
    expect(formatQuantityShort(12345678.9), '12,345,678');
    expect(formatQuantityShort(1850.259), '1,850.25');
    expect(formatQuantityShort(14.5), '14.5');
    expect(formatQuantityShort(1.99999), '1.9999');
    expect(formatQuantityShort(0.12345678), '0.12345678');
  });

  group('formatPrice (§8.5.7)', () {
    const cases = <(double, String, String)>[
      (84500000, 'KRW', '84,500,000'),
      (1234.5678, 'KRW', '1,234.568'),
      (16, 'KRW', '16.0'), // 싼 코인일수록 소수를 더 길게 적는다
      (5.9, 'KRW', '5.90'),
      (0.5, 'KRW', '0.500'),
      (0.00012345, 'KRW', '0.00012345'),
      (0, 'KRW', '0'),
      (1234.5, 'USDT', '1,234.50'),
      (1.5, 'USDT', '1.50'),
      (1.23456, 'USDT', '1.2346'),
      (0.5, 'USDT', '0.5000'),
      (0.05432, 'USDT', '0.05432'),
      (0.000012345678, 'USDT', '0.00001235'),
      (2.5, 'SOL', '2.5000'),
      (0.5, 'SOL', '0.5000'),
      (0.00001, 'SOL', '1.00e-5'),
    ];
    for (final (value, currency, expected) in cases) {
      test(
        '($value, $currency) → $expected',
        () => expect(formatPrice(value, currency), expected),
      );
    }

    test('통화 기호를 붙이지 않는다', () {
      expect(formatPrice(84500000, 'KRW'), isNot(contains('₩')));
    });
  });

  group('formatVolume (§8.5.8)', () {
    const cases = <(double, String, String)>[
      (129456789012, 'KRW', '1,294억'), // 올리지 않고 버린다
      (32009999, 'KRW', '3,200만'),
      (9999.9, 'KRW', '9,999'),
      (1312345678, 'USDT', r'$1.3B'),
      (1234567.891, 'USDT', r'$1.2M'),
      (12345, 'USDT', r'$12.3K'),
      (999.9, 'USDT', r'$999'),
    ];
    for (final (value, currency, expected) in cases) {
      test(
        '($value, $currency) → $expected',
        () => expect(formatVolume(value, currency), expected),
      );
    }
  });

  group('formatChangeRate (§8.5.9)', () {
    const cases = <(double, String)>[
      (0.0234, '+2.34%'),
      (-0.0125, '−1.25%'),
      (0, '0.00%'), // + 가 붙지 않는다
      (-0.00001, '0.00%'), // 반올림해서 0 이 되면 부호를 떼 준다
      (1.5, '+150.00%'),
    ];
    for (final (input, expected) in cases) {
      test(
        '$input → $expected',
        () => expect(formatChangeRate(input), expected),
      );
    }

    test('천단위 구분자가 없다', () {
      expect(formatChangeRate(12.3456), '+1234.56%');
    });
  });

  // 입력이 퍼센트 값 그대로다.
  group('formatProfitPercent', () {
    const cases = <(double, String)>[
      (8.42, '+8.42%'),
      (-1.84, '−1.84%'),
      (0, '0.00%'),
      (-0.001, '0.00%'),
    ];
    for (final (input, expected) in cases) {
      test(
        '$input → $expected',
        () => expect(formatProfitPercent(input), expected),
      );
    }
  });

  group('formatProfit', () {
    const cases = <(double, String, String, String)>[
      (363053, 'KRW', '+363,053원', '+363,053'),
      (-25375.4, 'KRW', '−25,375원', '−25,375'),
      (0.3, 'KRW', '0원', '0'), // 0원으로 적히면 부호를 떼 준다
      (-5.2, 'USDT', r'−$5.20', r'−$5.20'),
      (-0.004, 'USDT', r'$0.00', r'$0.00'),
    ];
    for (final (input, base, full, compact) in cases) {
      test('$input $base → $full', () {
        expect(formatProfit(input, base), full);
        expect(formatProfitCompact(input, base), compact);
      });
    }
  });

  group('formatPriceChange', () {
    const cases = <(double, String, String)>[
      (793000, 'KRW', '+793,000'),
      (-12000, 'KRW', '−12,000'),
      (-0.1, 'KRW', '−0.1'),
      (0, 'KRW', '0'),
      (1234.5, 'USDT', '+1,234.50'),
    ];
    for (final (value, currency, expected) in cases) {
      test(
        '($value, $currency) → $expected',
        () => expect(formatPriceChange(value, currency), expected),
      );
    }
  });

  group('smallAmountThreshold (§8.5.11)', () {
    test('KRW → 1000', () => expect(smallAmountThreshold('KRW'), 1000));
    test('USDT → 1', () => expect(smallAmountThreshold('USDT'), 1));
    test('키가 없으면 1', () => expect(smallAmountThreshold('SOL'), 1));
  });
}
